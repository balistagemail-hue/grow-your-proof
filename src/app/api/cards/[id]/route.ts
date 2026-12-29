import { access } from "@/lib/access";
import { googleUpdate } from "@/lib/google-wallet";
import { ICONS, PICTURE } from "@/lib/pictures";
import { fail, newId, publicCard, store } from "@/lib/store";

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
  const members = await store.listMembers(id);
  // Names only: the dashboard has no use for email addresses.
  const people = members.map((m) => ({
    name: m.name,
    stamps: m.stamps + m.redeemed * card.goal,
    lastVisit: m.lastVisit || m.lastScan || 0,
  }));
  const monthAgo = Date.now() - 30 * 24 * 60 * 60 * 1000;
  return Response.json({
    card: publicCard(card),
    staffKey: card.staffKey,
    regulars: people.filter((p) => p.stamps > 0)
      .sort((a, b) => b.stamps - a.stamps || b.lastVisit - a.lastVisit).slice(0, 10),
    quiet: people.filter((p) => p.lastVisit && p.lastVisit < monthAgo)
      .sort((a, b) => b.lastVisit - a.lastVisit).slice(0, 10),
    spend: card.spend || 0,
    plan, trialDaysLeft, paused: !ok,
    // For a giveaway: everyone who came in during the last 30 days.
    recent: people.filter((p) => p.lastVisit >= monthAgo).map((p) => p.name),
    hasLocation: card.lat !== undefined,
    stats: {
      customers: members.length,
      returning: people.filter((p) => p.stamps >= 2).length,
      stamps: members.reduce((n, m) => n + m.stamps + m.redeemed * card.goal, 0),
      rewards: members.reduce((n, m) => n + m.redeemed, 0),
    },
  });
}

// The business saves where the shop is, what a visit is worth, or another stamp picture.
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
  if (b?.icon !== undefined || b?.stamp !== undefined) {
    const stamp = b.stamp || "";
    if (stamp && !(typeof stamp === "string" && stamp.length < 150_000 && PICTURE.test(stamp))) return fail("Use a PNG or JPEG picture");
    if (!stamp && !ICONS.includes(b.icon)) return fail("Choose a stamp");
    await store.putCard({ ...card, stamp, icon: ICONS.includes(b.icon) ? b.icon : card.icon });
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
  // Cards already saved in a wallet need the new location too.
  const members = await store.listMembers(id);
  for (let i = 0; i < members.length; i += 10)
    await Promise.allSettled(members.slice(i, i + 10).map((m) => googleUpdate(moved, m)));
  return Response.json({ ok: true });
}
