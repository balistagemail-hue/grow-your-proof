import { after } from "next/server";
import { mailLinks } from "@/lib/login-mail";
import { mailReady } from "@/lib/mail";
import { ICONS, PICTURE } from "@/lib/pictures";
import { fail, newId, store, text, type Card } from "@/lib/store";

const HEX = /^#[0-9a-f]{6}$/i;

export async function POST(request: Request) {
  const b = await request.json().catch(() => null);
  if (!b) return fail("Invalid request");
  const business = text(b.business, 40);
  const reward = text(b.reward, 60);
  const goal = Number(b.goal);
  const email = text(b.email, 120).toLowerCase();
  if (!business || !reward) return fail("Business name and reward are required");
  if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email)) return fail("Enter a valid email address");
  if (!Number.isInteger(goal) || goal < 5 || goal > 12) return fail("Choose 5 to 12 stamps");
  if (![b.bg, b.fg, b.accent].every((c) => typeof c === "string" && HEX.test(c))) return fail("Invalid colour");
  const logo = typeof b.logo === "string" && b.logo.length < 150_000 && PICTURE.test(b.logo) ? b.logo : "";
  const stamp = typeof b.stamp === "string" && b.stamp.length < 150_000 && PICTURE.test(b.stamp) ? b.stamp : "";
  const card: Card = {
    id: newId(), adminKey: newId(24), business, email, reward, goal,
    bg: b.bg, fg: b.fg, accent: b.accent, logo, createdAt: Date.now(),
    icon: ICONS.includes(b.icon) ? b.icon : "coffee", stamp,
  };
  await store.putCard(card);
  // The new business gets its link by mail, so it can't get lost.
  if (mailReady()) after(() => mailLinks(email).catch((e) => console.error("Welcome mail failed:", e.message)));
  return Response.json({ id: card.id, adminKey: card.adminKey }, { status: 201 });
}
