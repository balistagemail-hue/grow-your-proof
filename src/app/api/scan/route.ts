import { after } from "next/server";
import { access } from "@/lib/access";
import { applePush } from "@/lib/apple-wallet";
import { googleUpdate } from "@/lib/google-wallet";
import { oldVisits } from "@/lib/insights";
import { fail, publicCard, store, text } from "@/lib/store";

export async function POST(request: Request) {
  const b = await request.json().catch(() => null);
  const token = text(b?.token, 64);
  const action = b?.action;
  if (!["look", "add", "undo", "redeem"].includes(action)) return fail("Unknown action");
  const count = b?.count === undefined ? 1 : b.count;
  if (!Number.isInteger(count) || count < 1 || count > 12) return fail("Invalid number of stamps");
  const found = await store.getMember(token);
  const card = found && (await store.getCard(found.cardId));
  // Same message for a wrong key and a wrong card, so nothing leaks.
  const unknown = "This card is not from your business";
  // The owner's key, the dashboard scanner's key and each employee's own key can stamp.
  const key = request.headers.get("x-admin-key");
  if (!card || !key) return fail(unknown, 404);
  const who = card.staff?.find((s) => s.key === key);
  if (who?.off) return fail("Your access is switched off. Ask your manager.", 401);
  if (!who && key !== card.adminKey && key !== card.staffKey) return fail(unknown, 404);
  // Show who it is before any stamp is given.
  if (action === "look") return Response.json({ name: found.name, stamps: found.stamps, goal: card.goal, reward: card.reward, card: publicCard(card) });
  // Only new stamps stop after the trial: a full card can always be redeemed.
  if (action === "add" && !(await access(card)).ok)
    return fail("Your free days are over. Choose a plan in your dashboard to give stamps again.", 402);
  const out = await store.changeMember(token, (m) => {
    if (!m.log) { m.visitsBefore = oldVisits(m); m.log = []; }
    if (action === "add") {
      if (m.stamps >= card.goal) return { error: "Card is full: redeem the reward first", status: 409 };
      if (Date.now() - m.lastScan < 5000) return { error: "Just stamped. Wait a few seconds.", status: 429 };
      const added = Math.min(count, card.goal - m.stamps);
      m.stamps += added; m.lastAdd = added; m.lastScan = Date.now();
      m.prevVisit = m.lastVisit; m.lastVisit = m.lastScan;
      m.log.push([m.lastScan, added]);
    } else if (action === "undo") {
      if (m.stamps === 0) return { error: "Nothing to undo", status: 409 };
      const gone = Math.min(m.stamps, m.lastAdd || 1), last = m.log.at(-1);
      if (last && last[1] > 0) { last[1] -= gone; if (last[1] <= 0) m.log.pop(); }
      m.stamps -= gone; m.lastAdd = undefined; m.lastScan = 0;
      m.lastVisit = m.prevVisit;
    } else {
      if (m.stamps < card.goal) return { error: "Card is not full yet", status: 409 };
      m.stamps = 0; m.redeemed++; m.lastAdd = undefined; m.lastVisit = Date.now();
      m.log.push([m.lastVisit, 0]);
    }
    m.updatedAt = Date.now();
    return { member: { ...m } };
  });
  if (!out) return fail(unknown, 404);
  if ("error" in out) return fail(out.error!, out.status);
  after(() => applePush(out.member).catch((e) => console.error("Apple push failed:", e.message)));
  let walletWarning = "";
  await googleUpdate(card, out.member).catch(async () => {
    walletWarning = "Stamp saved, but Google Wallet did not update";
    // Remember it for the owner's overview. The stamp itself is already saved.
    await store.putCard({ ...card, walletErrorAt: Date.now() }).catch(() => {});
  });
  return Response.json({
    name: out.member.name, stamps: out.member.stamps, goal: card.goal, added: out.member.lastAdd || 0,
    reward: card.reward, walletWarning,
  });
}
