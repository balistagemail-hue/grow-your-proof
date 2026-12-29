// The password a paying business uses to log in to the iPhone app.
// We make it, mail it, and keep only a hash.
import { randomBytes, randomInt, scryptSync, timingSafeEqual } from "node:crypto";
import { mailReady, sendMail } from "./mail";
import { store, type Card } from "./store";

// No 0/O or 1/l/I: the password is often typed over from a mail.
const LETTERS = "abcdefghjkmnpqrstuvwxyz23456789";
const hash = (password: string, salt: string) => scryptSync(password, salt, 32).toString("hex");

export function passwordMatches(card: Card, password: string) {
  const [salt, stored] = (card.passwordHash || "").split(":");
  if (!salt || !stored) return false;
  return timingSafeEqual(Buffer.from(hash(password, salt), "hex"), Buffer.from(stored, "hex"));
}

/** Sets a new password and mails it. Only call for a business with a paid plan. */
export async function mailNewPassword(card: Card) {
  if (!card.email || !mailReady()) return;
  const password = Array.from({ length: 12 }, () => LETTERS[randomInt(LETTERS.length)]).join("");
  const salt = randomBytes(16).toString("hex");
  const before = { passwordHash: card.passwordHash, passwordSentAt: card.passwordSentAt };
  Object.assign(card, { passwordHash: `${salt}:${hash(password, salt)}`, passwordSentAt: Date.now() });
  await store.putCard(card);
  try {
    await sendMail(card.email, "Your password for the Grow Your Proof app",
      `Log in to the Grow Your Proof app as Manager with:\n\n` +
      `Email: ${card.email}\nPassword: ${password}\n\nBusiness: ${card.business}\n\n` +
      "Keep this mail private: with it someone can see your customers and change your card.\n\nGrow Your Proof");
  } catch (e) {
    // The mail never left: keep the old password, so a later visit tries again.
    Object.assign(card, before);
    await store.putCard(card);
    throw e;
  }
}
