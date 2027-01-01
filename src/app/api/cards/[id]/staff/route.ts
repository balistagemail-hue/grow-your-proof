import { access } from "@/lib/access";
import { mailReady, sendMail } from "@/lib/mail";
import { newStaffCode, staffCodeHash } from "@/lib/staff-code";
import { fail, newId, store, text } from "@/lib/store";

type Params = { params: Promise<{ id: string }> };

async function ownCard(request: Request, { params }: Params) {
  const { id } = await params;
  const card = await store.getCard(id);
  return card && card.adminKey === request.headers.get("x-admin-key") ? card : null;
}

// The manager adds an employee, who gets a personal code for the app.
export async function POST(request: Request, context: Params) {
  const card = await ownCard(request, context);
  if (!card) return fail("Card not found", 404);
  if (!(await access(card)).ok) return fail("This card is paused", 402);
  const b = await request.json().catch(() => null);
  const name = text(b?.name, 40), email = text(b?.email, 120).toLowerCase();
  if (!name) return fail("Enter the employee's name");
  if (email && !/^[^@\s<>]+@[^@\s<>]+\.[^@\s<>]+$/.test(email)) return fail("Enter a valid email address");
  const staff = card.staff || [];
  if (staff.length >= 30) return fail("You can have 30 employees at most");
  const code = newStaffCode();
  await store.putCard({ ...card, staff: [...staff, { id: newId(), name, key: newId(24), codeHash: staffCodeHash(code) }] });
  let mailed = false;
  if (email && mailReady()) {
    // The business name goes in the text only, never in a mail header.
    mailed = await sendMail(email, "Your employee code for Grow Your Proof",
      `Hi ${name},\n\nYou can now scan stamp cards for ${card.business}.\n\n` +
      `Open the Grow Your Proof app and choose Employee, or go to https://www.growyourproof.com/app/scan.html\n\nType this code once:\n\n${code}\n\n` +
      "The code is yours alone. Do not share it.\n\nGrow Your Proof")
      .then(() => true, (e) => { console.error("Employee mail failed:", e.message); return false; });
  }
  return Response.json({ code, mailed });
}

// The manager switches someone's access off and on again. The code stays the same.
export async function PATCH(request: Request, context: Params) {
  const card = await ownCard(request, context);
  if (!card) return fail("Card not found", 404);
  const b = await request.json().catch(() => null);
  if (typeof b?.on !== "boolean" || !card.staff?.some((s) => s.id === b.employee)) return fail("Employee not found", 404);
  await store.putCard({ ...card, staff: card.staff.map((s) => (s.id === b.employee ? { ...s, off: !b.on } : s)) });
  return Response.json({ ok: true });
}

// Removing an employee switches their code and their phone off.
export async function DELETE(request: Request, context: Params) {
  const card = await ownCard(request, context);
  if (!card) return fail("Card not found", 404);
  const who = new URL(request.url).searchParams.get("employee");
  await store.putCard({ ...card, staff: (card.staff || []).filter((s) => s.id !== who) });
  return Response.json({ ok: true });
}
