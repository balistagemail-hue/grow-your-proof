import { fail, publicCard, store } from "@/lib/store";

export async function GET(request: Request, { params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  const card = await store.getCard(id);
  if (!card) return fail("Card not found", 404);
  if (request.headers.get("x-admin-key") !== card.adminKey) return Response.json({ card: publicCard(card) });
  const members = await store.listMembers(id);
  return Response.json({
    card: publicCard(card),
    hasLocation: card.lat !== undefined,
    stats: {
      customers: members.length,
      stamps: members.reduce((n, m) => n + m.stamps + m.redeemed * card.goal, 0),
      rewards: members.reduce((n, m) => n + m.redeemed, 0),
    },
  });
}

// The business saves where the shop is.
export async function PATCH(request: Request, { params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  const card = await store.getCard(id);
  if (!card || card.adminKey !== request.headers.get("x-admin-key")) return fail("Card not found", 404);
  const b = await request.json().catch(() => null);
  const lat = b?.lat, lng = b?.lng;
  if (typeof lat !== "number" || typeof lng !== "number" || !(Math.abs(lat) <= 90) || !(Math.abs(lng) <= 180))
    return fail("Invalid location");
  await store.putCard({ ...card, lat, lng });
  return Response.json({ ok: true });
}
