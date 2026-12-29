// "Add to Apple Wallet" on the customer's card page.
import { buildPass, passResponse } from "@/lib/apple-wallet";
import { fail, store } from "@/lib/store";

export async function GET(_: Request, { params }: { params: Promise<{ token: string }> }) {
  const { token } = await params;
  const m = await store.getMember(token);
  const card = m && (await store.getCard(m.cardId));
  if (!m || !card) return fail("Card not found", 404);
  const pass = await buildPass(card, m);
  return pass ? passResponse(pass, m.updatedAt || m.createdAt) : fail("Apple Wallet is not available yet", 503);
}
