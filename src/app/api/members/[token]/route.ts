import { appleConfig } from "@/lib/apple-wallet";
import { googleSaveUrl } from "@/lib/google-wallet";
import { fail, publicCard, store } from "@/lib/store";

type Ctx = { params: Promise<{ token: string }> };

export async function GET(_: Request, { params }: Ctx) {
  const { token } = await params;
  const m = await store.getMember(token);
  const card = m && (await store.getCard(m.cardId));
  if (!m || !card) return fail("Card not found", 404);
  return Response.json({
    card: publicCard(card),
    member: { name: m.name, stamps: m.stamps },
    googleWallet: googleSaveUrl(card, m),
    appleWallet: appleConfig() ? `/api/members/${encodeURIComponent(token)}/apple` : null,
  });
}

// The customer deletes their own data.
export async function DELETE(_: Request, { params }: Ctx) {
  const { token } = await params;
  await store.deleteMember(token);
  return new Response(null, { status: 204 });
}
