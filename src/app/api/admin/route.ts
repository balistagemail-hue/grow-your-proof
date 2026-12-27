// The owner's overview of all businesses. Off unless ADMIN_KEY is set.
import { timingSafeEqual } from "node:crypto";
import { fail, store } from "@/lib/store";

export async function GET(request: Request) {
  const secret = Buffer.from(process.env.ADMIN_KEY || "");
  const given = Buffer.from(request.headers.get("x-admin-key") || "");
  if (!secret.length || given.length !== secret.length || !timingSafeEqual(given, secret))
    return fail("Not found", 404);
  const day = 24 * 60 * 60 * 1000;
  const cards = await store.listCards();
  const businesses = await Promise.all(cards.map(async (c) => {
    const members = await store.listMembers(c.id);
    return {
      id: c.id, business: c.business, createdAt: c.createdAt,
      customers: members.length,
      returning: members.filter((m) => m.stamps + m.redeemed * c.goal >= 2).length,
      stamps: members.reduce((n, m) => n + m.stamps + m.redeemed * c.goal, 0),
      lastVisit: Math.max(0, ...members.map((m) => m.lastVisit || m.lastScan || 0)),
      trialDaysLeft: Math.max(0, Math.ceil((c.createdAt + 7 * day - Date.now()) / day)),
    };
  }));
  return Response.json({ businesses: businesses.sort((a, b) => b.createdAt - a.createdAt) });
}
