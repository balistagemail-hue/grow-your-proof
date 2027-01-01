import { after } from "next/server";
import { access } from "@/lib/access";
import { mailNewPassword } from "@/lib/app-password";
import { applePush } from "@/lib/apple-wallet";
import { googleDesign, googleUpdate } from "@/lib/google-wallet";
import { insights, zone } from "@/lib/insights";
import { FONTS, ICONS, PICTURE } from "@/lib/pictures";
import { fail, newId, publicCard, store, text, type Card } from "@/lib/store";

const HEX = /^#[0-9a-f]{6}$/i;

// Cards already saved in a wallet have to change too.
async function refreshWallets(card: Card) {
  const members = await store.listMembers(card.id);
  await googleDesign(card).catch((e) => console.error("Google design failed:", e.message));
  for (let i = 0; i < members.length; i += 10)
    await Promise.allSettled(members.slice(i, i + 10).map(async ({ token }) => {
      const m = await store.changeMember(token, (m) => { m.updatedAt = Date.now(); return { ...m }; });
      if (m) await Promise.allSettled([googleUpdate(card, m), applePush(m)]);
    }));
}

export async function GET(request: Request, { params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  const card = await store.getCard(id);
  if (!card) return fail("Card not found", 404);
  if (request.headers.get("x-admin-key") !== card.adminKey) return Response.json({ card: publicCard(card) });
  const { ok, plan, trialDaysLeft } = await access(card);
  if (!card.staffKey) {
    card.staffKey = newId(24);
    await store.putCard(card);
  }
  // First visit after paying: mail the password for the app.
  if (plan && !card.passwordHash)
    after(() => mailNewPassword(card).catch((e) => console.error("Password mail failed:", e.message)));
  const members = await store.listMembers(id);
  // Names only: the dashboard has no use for email addresses.
  const people = members.map((m) => ({
    name: m.name,
    stamps: m.stamps + m.redeemed * card.goal,
    lastVisit: m.lastVisit || m.lastScan || 0,
  }));
  const { returning, ...more } = insights(members, card.goal, zone(new URL(request.url).searchParams.get("tz")));
  const monthAgo = Date.now() - 30 * 24 * 60 * 60 * 1000;
  return Response.json({
    card: publicCard(card),
    staffKey: card.staffKey,
    staff: (card.staff || []).map(({ id, name, off }) => ({ id, name, on: !off })),
    regulars: people.filter((p) => p.stamps > 0)
      .sort((a, b) => b.stamps - a.stamps || b.lastVisit - a.lastVisit).slice(0, 10),
    quiet: people.filter((p) => p.lastVisit && p.lastVisit < monthAgo)
      .sort((a, b) => b.lastVisit - a.lastVisit).slice(0, 10),
    spend: card.spend || 0,
    plan, trialDaysLeft, paused: !ok,
    // For a giveaway: everyone who came in during the last 30 days.
    recent: people.filter((p) => p.lastVisit >= monthAgo).map((p) => p.name),
    ...more,
    hasLocation: card.lat !== undefined,
    stats: {
      customers: members.length,
      returning,
      stamps: members.reduce((n, m) => n + m.stamps + m.redeemed * card.goal, 0),
      rewards: members.reduce((n, m) => n + m.redeemed, 0),
    },
  });
}

// The business saves its design, where the shop is, or what a visit is worth.
export async function PATCH(request: Request, { params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  const card = await store.getCard(id);
  if (!card || card.adminKey !== request.headers.get("x-admin-key")) return fail("Card not found", 404);
  const b = await request.json().catch(() => null);
  // A new employee link switches the old one off.
  if (b?.newStaffKey === true) {
    const staffKey = newId(24);
    await store.putCard({ ...card, staffKey });
    return Response.json({ staffKey });
  }
  if (b?.design) {
    const d = b.design;
    const business = text(d.business, 40), reward = text(d.reward, 60), goal = Number(d.goal);
    if (!business || !reward) return fail("Business name and reward are required");
    if (!Number.isInteger(goal) || goal < 5 || goal > 12) return fail("Choose 5 to 12 stamps");
    if (![d.bg, d.fg, d.accent].every((c) => typeof c === "string" && HEX.test(c))) return fail("Invalid colour");
    const logo = d.logo || "";
    if (logo && !(typeof logo === "string" && logo.length < 150_000 && PICTURE.test(logo))) return fail("Use a PNG or JPEG logo");
    const stamp = d.stamp || "";
    if (stamp && !(typeof stamp === "string" && stamp.length < 150_000 && PICTURE.test(stamp))) return fail("Use a PNG or JPEG picture");
    const posterBg = d.posterBg || "", posterFg = d.posterFg || "";
    if (![posterBg, posterFg].every((c) => c === "" || (typeof c === "string" && HEX.test(c)))) return fail("Invalid colour");
    // Left out by an older app: keep what was chosen.
    const dot = d.dot === undefined ? card.dot : d.dot || undefined;
    if (dot !== undefined && !(typeof dot === "string" && HEX.test(dot))) return fail("Invalid colour");
    const logoBg: Card["logoBg"] = d.logoBg === undefined ? card.logoBg : d.logoBg === "none" ? "none" : undefined;
    const icon = ICONS.includes(d.icon) ? d.icon : card.icon;
    const font = FONTS.includes(d.font) ? d.font : "standard";
    const changed = { ...card, business, reward, goal, bg: d.bg, fg: d.fg, accent: d.accent, logo, icon, stamp, font, posterBg, posterFg, dot, logoBg, designedAt: Date.now() };
    await store.putCard(changed);
    after(() => refreshWallets(changed));
    return Response.json({ ok: true });
  }
  if (b?.spend !== undefined) {
    if (typeof b.spend !== "number" || !(b.spend >= 0 && b.spend <= 10000)) return fail("Invalid amount");
    await store.putCard({ ...card, spend: b.spend });
    return Response.json({ ok: true });
  }
  const lat = b?.lat, lng = b?.lng;
  if (typeof lat !== "number" || typeof lng !== "number" || !(Math.abs(lat) <= 90) || !(Math.abs(lng) <= 180))
    return fail("Invalid location");
  const moved = { ...card, lat, lng };
  await store.putCard(moved);
  after(() => refreshWallets(moved));
  return Response.json({ ok: true });
}
