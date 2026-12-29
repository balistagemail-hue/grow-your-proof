// Google Wallet fetches the business's picture from here.
import { businessLogo } from "@/lib/card-logo";
import { fail, store } from "@/lib/store";

export async function GET(_: Request, { params }: { params: Promise<{ id: string }> }) {
  const card = await store.getCard((await params).id);
  if (!card) return fail("Card not found", 404);
  return new Response(new Uint8Array(await businessLogo(card, 660)), {
    headers: { "content-type": "image/png", "cache-control": "public, max-age=3600" },
  });
}
