// An iPhone fetches the newest version of a pass it holds.
import { buildPass, fromPass, passResponse } from "@/lib/apple-wallet";
import { fail, store } from "@/lib/store";

export async function GET(request: Request, { params }: { params: Promise<{ serial: string }> }) {
  const { serial } = await params;
  if (!fromPass(request, serial)) return fail("Not allowed", 401);
  const m = await store.getMember(serial);
  const card = m && (await store.getCard(m.cardId));
  const pass = m && card && (await buildPass(card, m));
  return pass ? passResponse(pass, m.updatedAt || m.createdAt) : fail("Card not found", 404);
}
