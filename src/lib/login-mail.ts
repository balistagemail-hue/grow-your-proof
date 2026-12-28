// The mail with a business's private dashboard link.
import { sendMail } from "./mail";
import { store, type Card } from "./store";

// Fixed address: never built from the request, so a link can't be redirected.
const SITE = "https://www.growyourproof.com";
const WAIT = 5 * 60 * 1000;

export async function mailLinks(email: string) {
  const cards = (await store.listCards()).filter((c) => c.email === email);
  // At most one mail per address every five minutes.
  if (!cards.length || cards.some((c) => c.mailedAt && c.mailedAt > Date.now() - WAIT)) return;
  const links = cards.sort((a, b) => b.createdAt - a.createdAt).slice(0, 5)
    .map((c: Card) => `${c.business}\n${SITE}/app/dashboard.html#${c.id}.${c.adminKey}`);
  await store.putCard({ ...cards[0], mailedAt: Date.now() });
  await sendMail(email, "Your Grow Your Proof dashboard",
    `Here is the link to your dashboard:\n\n${links.join("\n\n")}\n\n` +
    "Keep this mail private: anyone with the link can give stamps.\n" +
    "Did you not ask for this? Then you can ignore this mail.\n\nGrow Your Proof");
}
