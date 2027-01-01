// The owner's overview of all businesses. Off unless ADMIN_KEY is set.
import { visits } from "@/lib/insights";
import { after } from "next/server";
import { mailNewPassword } from "@/lib/app-password";
import { isOwner } from "@/lib/owner";
import { fail, type Lead, newId, publicCard, store, text } from "@/lib/store";

// The owner notes a business's subscription, type and website.
export async function POST(request: Request) {
  if (!isOwner(request)) return fail("Not found", 404);
  const b = await request.json().catch(() => null);
  if (typeof b?.removeLead === "string") {
    await store.deleteLead(b.removeLead);
    return Response.json({ ok: true });
  }
  if (b?.lead) return saveLead(b.lead);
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
  if (typeof b.posterPlaced === "boolean") next.posterPlaced = b.posterPlaced || undefined;
  if (website !== undefined) next.website = website || undefined;
  await store.putCard(next);
  // A subscription the owner switches on gets the app password too.
  if (b.plan && !next.passwordHash)
    after(() => mailNewPassword(next).catch((e) => console.error("Password mail failed:", e.message)));
  return Response.json({ ok: true, website });
}

// Adds a lead, or changes the one with the same id.
async function saveLead(input: Record<string, unknown>) {
  const old = typeof input.id === "string" ? (await store.listLeads()).find((l) => l.id === input.id) : undefined;
  const value = (key: keyof Lead, max: number) => (input[key] === undefined ? String(old?.[key] ?? "") : text(input[key], max));
  const stage = value("stage", 20) || "new";
  const plan = value("plan", 20);
  if (!["new", "contacted", "interested"].includes(stage)) return fail("Unknown stage");
  if (!["", "monthly", "yearly"].includes(plan)) return fail("Unknown plan");
  const lead: Lead = {
    id: old?.id ?? newId(), createdAt: old?.createdAt ?? Date.now(),
    name: value("name", 60), category: value("category", 40), contact: value("contact", 100), note: value("note", 300),
    stage: stage as Lead["stage"], plan: plan as Lead["plan"],
  };
  const follow = value("follow", 10);
  if (follow && !/^\d{4}-\d{2}-\d{2}$/.test(follow)) return fail("Unknown date");
  lead.follow = follow || undefined;
  if (!lead.name) return fail("Give the business a name");
  await store.putLead(lead);
  return Response.json({ ok: true, lead });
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
      id: c.id, key: c.adminKey, business: c.business, email: c.email || "", createdAt: c.createdAt,
      customers: members.length,
      returning: members.filter((m) => visits(m) >= 2).length,
      stamps: people.reduce((n, p) => n + p.stamps, 0),
      lastVisit, lost, trialDaysLeft, problems, people,
      plan: c.plan || (c.paidUntil && c.paidUntil > now ? c.paidPlan || "" : ""), category: c.category || "", website: c.website || "", posterPlaced: !!c.posterPlaced, card: publicCard(c),
    };
  }));
  const leads = (await store.listLeads()).sort((a, b) => b.createdAt - a.createdAt);
  return Response.json({ businesses: businesses.sort((a, b) => b.createdAt - a.createdAt), leads });
}
