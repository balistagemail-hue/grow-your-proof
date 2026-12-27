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
