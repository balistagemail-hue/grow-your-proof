// Whether a business may still use its card: 7 days free, then a paid plan.
import { store, type Card } from "./store";
import { stripePaid } from "./stripe";

const DAY = 24 * 60 * 60 * 1000;
export type Access = { ok: boolean; plan: "monthly" | "yearly" | ""; trialDaysLeft: number };

export async function access(card: Card): Promise<Access> {
  const now = Date.now();
  const trialDaysLeft = Math.max(0, Math.ceil((card.createdAt + 7 * DAY - now) / DAY));
  // Set by hand by the owner in their overview.
  if (card.plan) return { ok: true, plan: card.plan, trialDaysLeft };
  const paid = () => (card.paidUntil && card.paidUntil > now ? card.paidPlan || "" : "");
  const key = process.env.STRIPE_KEY;
  // Ask Stripe, at most once a minute for each card.
  if (!paid() && key && (card.checkedAt || 0) < now - 60_000) {
    try {
      const found = await stripePaid(key, card.id);
      // The caller's card is updated too, so a later save keeps these fields.
      Object.assign(card, { checkedAt: now, paidUntil: found?.until, paidPlan: found?.plan });
      await store.putCard(card);
    } catch (e) {
      // A Stripe outage must not lock out a paying shop.
      console.error("Stripe check failed:", e instanceof Error ? e.message : e);
      return { ok: true, plan: "", trialDaysLeft };
    }
  }
  const plan = paid();
  return { ok: !!plan || trialDaysLeft > 0, plan, trialDaysLeft };
}
