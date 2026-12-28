import { access } from "@/lib/access";
import { fail, newId, store, text } from "@/lib/store";

export async function POST(request: Request, { params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  const b = await request.json().catch(() => null);
  const name = text(b?.name, 60);
  const email = text(b?.email, 120).toLowerCase();
  if (!name || !/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email)) return fail("Enter your name and a valid email");
  if (b?.consent !== true) return fail("Please accept the privacy terms");
  const card = await store.getCard(id);
  if (!card) return fail("Card not found", 404);
  if (!(await access(card)).ok) return fail("This stamp card is paused. Please ask at the counter.", 402);
  // Always a new card: returning an existing one by email would let anyone claim it.
  const token = newId(16);
  await store.addMember({
    token, cardId: id, name, email, stamps: 0, redeemed: 0,
    marketing: b.marketing === true, lastScan: 0, createdAt: Date.now(),
  });
  return Response.json({ token }, { status: 201 });
}
