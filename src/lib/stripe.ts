// Reads this product's payments from Stripe with a restricted, read-only key.
export type Payment = { id: string; paidAt: number; amount: number; currency: string; business: string; plan: "monthly" | "yearly" | ""; subscription: string };

export type Session = { client_reference_id: string | null; subscription: string | null; currency: string | null; amount_subtotal: number | null };
export type Invoice = {
  id: string; subscription: string | null; amount_paid: number; currency: string; created: number;
  customer_name: string | null; status_transitions?: { paid_at: number | null };
};

// Monthly €29, yearly €290, in cents and excluding VAT.
const PLANS: Record<number, Payment["plan"]> = { 2900: "monthly", 29000: "yearly" };

// The Stripe account is also used for other sales, so only subscriptions bought
// for a stamp card (or at exactly these prices) are kept.
export function toPayments(sessions: Session[], invoices: Invoice[], names: Map<string, string>): Payment[] {
  const ours = new Map<string, { business: string; plan: Payment["plan"] }>();
  for (const s of sessions) {
    if (!s.subscription) continue;
    const business = names.get(s.client_reference_id ?? "") ?? "";
    const plan = s.currency === "eur" ? PLANS[s.amount_subtotal ?? 0] ?? "" : "";
    if (business || plan) ours.set(s.subscription, { business, plan });
  }
  return invoices
    .filter((i) => i.amount_paid > 0 && i.subscription && ours.has(i.subscription))
    .map((i) => {
      const sub = ours.get(i.subscription!)!;
      return {
        id: i.id, subscription: i.subscription!, amount: i.amount_paid / 100, currency: i.currency, plan: sub.plan,
        paidAt: (i.status_transitions?.paid_at || i.created) * 1000,
        business: sub.business || i.customer_name || "Unknown business",
      };
    })
    .sort((a, b) => b.paidAt - a.paidAt);
}

async function list<T>(path: string, key: string): Promise<T[]> {
  const all: T[] = [];
  let after = "";
  // At most 1000 records, newest first.
  for (let page = 0; page < 10; page++) {
    const r = await fetch("https://api.stripe.com/v1/" + path + "&limit=100" + after, {
      headers: { authorization: "Bearer " + key, "stripe-version": "2024-06-20" },
      cache: "no-store",
    });
    if (!r.ok) throw new Error("Stripe said no (" + r.status + "). Check the key and its read permissions.");
    const body = (await r.json()) as { data: (T & { id: string })[]; has_more: boolean };
    all.push(...body.data);
    if (!body.has_more) break;
    after = "&starting_after=" + body.data[body.data.length - 1].id;
  }
  return all;
}

export async function stripePayments(key: string, names: Map<string, string>) {
  const [sessions, invoices] = await Promise.all([
    list<Session>("checkout/sessions?status=complete", key),
    list<Invoice>("invoices?status=paid", key),
  ]);
  return toPayments(sessions, invoices, names);
}

// How long a card's latest payment lasts, with a few days of grace for a late
// renewal. A cancelled subscription gets no new invoice, so it simply runs out.
export function paidFor(cardId: string, sessions: Session[], invoices: Invoice[]) {
  const subs = new Map(sessions.filter((s) => s.subscription && s.client_reference_id === cardId)
    .map((s) => [s.subscription!, s.amount_subtotal ?? 0]));
  let best: { until: number; plan: "monthly" | "yearly" } | null = null;
  for (const i of invoices) {
    if (!(i.amount_paid > 0) || !i.subscription || !subs.has(i.subscription)) continue;
    const plan = subs.get(i.subscription)! >= 10000 ? "yearly" as const : "monthly" as const;
    const paidAt = (i.status_transitions?.paid_at || i.created) * 1000;
    const until = paidAt + ((plan === "yearly" ? 366 : 31) + 4) * 24 * 60 * 60 * 1000;
    if (!best || until > best.until) best = { until, plan };
  }
  return best;
}

export async function stripePaid(key: string, cardId: string) {
  const [sessions, invoices] = await Promise.all([
    list<Session>("checkout/sessions?status=complete", key),
    list<Invoice>("invoices?status=paid", key),
  ]);
  return paidFor(cardId, sessions, invoices);
}
