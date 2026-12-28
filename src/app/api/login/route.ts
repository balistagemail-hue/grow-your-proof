import { after } from "next/server";
import { mailLinks } from "@/lib/login-mail";
import { mailReady } from "@/lib/mail";
import { fail, text } from "@/lib/store";

export async function POST(request: Request) {
  const b = await request.json().catch(() => null);
  const email = text(b?.email, 120).toLowerCase();
  if (!/^[^@\s<>]+@[^@\s<>]+\.[^@\s<>]+$/.test(email)) return fail("Enter a valid email address");
  if (!mailReady()) return fail("Logging in by email is not switched on yet. Email Partner@growyourproof.com and we will help you.", 503);
  // Same answer whether or not the address is known, and sent after the reply,
  // so nobody can find out who has an account.
  after(() => mailLinks(email).catch((e) => console.error("Login mail failed:", e.message)));
  return Response.json({ ok: true });
}
