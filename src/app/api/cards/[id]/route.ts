import { fail, publicCard, store } from "@/lib/store";

export async function GET(request: Request, { params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  const card = await store.getCard(id);
  if (!card) return fail("Card not found", 404);
  if (request.headers.get("x-admin-key") !== card.adminKey) return Response.json({ card: publicCard(card) });
  const members = await store.listMembers(id);
  return Response.json({
    card: publicCard(card),
    stats: {
      customers: members.length,
      stamps: members.reduce((n, m) => n + m.stamps + m.redeemed * card.goal, 0),
      rewards: members.reduce((n, m) => n + m.redeemed, 0),
    },
  });
}
