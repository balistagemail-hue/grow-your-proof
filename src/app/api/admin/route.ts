// The owner's overview of all businesses. Off unless ADMIN_KEY is set.
import { timingSafeEqual } from "node:crypto";
import { fail, publicCard, store } from "@/lib/store";

function isOwner(request: Request) {
  const secret = Buffer.from(process.env.ADMIN_KEY || "");
  const given = Buffer.from(request.headers.get("x-admin-key") || "");
  return secret.length > 0 && given.length === secret.length && timingSafeEqual(given, secret);
}

// The owner notes a business's subscription, type and website.
export async function POST(request: Request) {
  if (!isOwner(request)) return fail("Not found", 404);
  const b = await request.json().catch(() => null);
  if (b?.plan !== undefined && !["", "monthly", "yearly"].includes(b.plan)) return fail("Unknown plan");
  let website: string | undefined;
  if (typeof b?.website === "string") {
    const text = b.website.trim();
    // Only web addresses, so the link in the overview is safe to click.
    const url = text ? URL.parse(/^https?:\/\//i.test(text) ? text : "https://" + text) : null;
    if (text && (!url || !url.hostname.includes(".") || text.length > 200)) return fail("That is not a website address");
    website = url?.href ?? "";
  }
  const card = typeof b.id === "string" ? await store.getCard(b.id) : null;
  if (!card) return fail("Card not found", 404);
  const next = { ...card };
  if (b.plan !== undefined) next.plan = b.plan || undefined;
  if (typeof b.category === "string") next.category = b.category.slice(0, 40) || undefined;
  if (website !== undefined) next.website = website || undefined;
  await store.putCard(next);
  return Response.json({ ok: true, website });
}

export async function GET(request: Request) {
  if (!isOwner(request)) return fail("Not found", 404);
  const day = 24 * 60 * 60 * 1000;
  const cards = await store.listCards();
  const businesses = await Promise.all(cards.map(async (c) => {
    const members = await store.listMembers(c.id);
    // Names, stamps and dates only: no email addresses.
    const people = members.map((m) => ({
      name: m.name,
      stamps: m.stamps + m.redeemed * c.goal,
      lastVisit: m.lastVisit || m.lastScan || 0,
    })).sort((a, b) => b.stamps - a.stamps);
    const now = Date.now();
    const lastVisit = Math.max(0, ...people.map((p) => p.lastVisit));
    const lost = people.filter((p) => p.lastVisit && p.lastVisit < now - 30 * day).length;
    const trialDaysLeft = Math.max(0, Math.ceil((c.createdAt + 7 * day - now) / day));
    const problems: string[] = [];
    if (c.walletErrorAt && c.walletErrorAt > now - 7 * day) problems.push("Google Wallet did not update (last 7 days)");
    if (!members.length) problems.push("No customers yet");
    else if (lastVisit < now - 7 * day) problems.push("No stamps in the last 7 days");
    if (lost) problems.push(lost + (lost === 1 ? " customer has" : " customers have") + " not been in for 30 days");
    return {
      id: c.id, business: c.business, createdAt: c.createdAt,
      customers: members.length,
      returning: people.filter((p) => p.stamps >= 2).length,
      stamps: people.reduce((n, p) => n + p.stamps, 0),
      lastVisit, lost, trialDaysLeft, problems, people,
      plan: c.plan || "", category: c.category || "", website: c.website || "", card: publicCard(c),
    };
  }));
  return Response.json({ businesses: businesses.sort((a, b) => b.createdAt - a.createdAt) });
}
