import { after } from "next/server";
import { access } from "@/lib/access";
import { mailNewPassword, passwordMatches } from "@/lib/app-password";
import { staffCodeHash } from "@/lib/staff-code";
import { fail, store, text } from "@/lib/store";

const WAIT = 5 * 60 * 1000;

// Logging in to the iPhone app: an employee with their code, a manager with a password.
export async function POST(request: Request) {
  const b = await request.json().catch(() => null);
  if (typeof b?.code === "string") {
    const hash = staffCodeHash(b.code.slice(0, 40));
    for (const card of await store.listCards()) {
      const who = card.staff?.find((s) => s.codeHash === hash);
      if (who?.off) return fail("Your access is switched off. Ask your manager.", 401);
      if (who) return Response.json({ cardId: card.id, key: who.key, business: card.business });
    }
    return fail("That code is not known", 401);
  }
  const email = text(b?.email, 120).toLowerCase();
  if (!email) return fail("Enter your email address");
  const cards = (await store.listCards()).filter((c) => c.email === email).sort((a, b) => b.createdAt - a.createdAt);

  if (b?.reset === true) {
    // Same answer whether or not the address is known.
    after(async () => {
      for (const card of cards.slice(0, 5)) {
        if ((card.passwordSentAt || 0) > Date.now() - WAIT) continue;
        if (!(await access(card)).plan) continue;
        await mailNewPassword(card).catch((e) => console.error("Password mail failed:", e.message));
      }
    });
    return Response.json({ ok: true });
  }

  const password = typeof b?.password === "string" ? b.password.trim().slice(0, 100) : "";
  const card = cards.find((c) => passwordMatches(c, password));
  if (!card) return fail("That email address and password do not match", 401);
  return Response.json({ cardId: card.id, key: card.adminKey, business: card.business });
}
