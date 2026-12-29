// An iPhone asks to be told when a pass changes, or stops asking.
import { fromPass } from "@/lib/apple-wallet";
import { fail, store, text } from "@/lib/store";

type Ctx = { params: Promise<{ device: string; serial: string }> };

export async function POST(request: Request, { params }: Ctx) {
  const { device, serial } = await params;
  if (!fromPass(request, serial)) return fail("Not allowed", 401);
  const push = text((await request.json().catch(() => null))?.pushToken, 200);
  if (!push || device.length > 100) return fail("Missing push token");
  const added = await store.changeMember(serial, (m) => {
    const known = !!m.applePush?.[device];
    // A card lives on a few phones at most.
    const others = Object.entries(m.applePush || {}).filter(([d]) => d !== device).slice(-4);
    m.applePush = { ...Object.fromEntries(others), [device]: push };
    return known ? 200 : 201;
  });
  return added ? new Response(null, { status: added }) : fail("Card not found", 404);
}

export async function DELETE(request: Request, { params }: Ctx) {
  const { device, serial } = await params;
  if (!fromPass(request, serial)) return fail("Not allowed", 401);
  await store.changeMember(serial, (m) => { delete m.applePush?.[device]; return true; });
  return new Response(null, { status: 200 });
}
