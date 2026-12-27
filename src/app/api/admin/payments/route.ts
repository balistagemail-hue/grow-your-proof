// The owner's payments from Stripe. Off unless STRIPE_KEY is set.
import { isOwner } from "@/lib/owner";
import { fail, store } from "@/lib/store";
import { stripePayments } from "@/lib/stripe";

export async function GET(request: Request) {
  if (!isOwner(request)) return fail("Not found", 404);
  const key = process.env.STRIPE_KEY;
  if (!key) return Response.json({ connected: false, payments: [] });
  const names = new Map((await store.listCards()).map((c) => [c.id, c.business]));
  try {
    return Response.json({ connected: true, payments: await stripePayments(key, names) });
  } catch (e) {
    return fail(e instanceof Error ? e.message : "Stripe is not reachable", 502);
  }
}
