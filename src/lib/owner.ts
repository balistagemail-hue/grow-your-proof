// Whether a request carries the platform owner's secret code.
import { timingSafeEqual } from "node:crypto";

export function isOwner(request: Request) {
  const secret = Buffer.from(process.env.ADMIN_KEY || "");
  const given = Buffer.from(request.headers.get("x-admin-key") || "");
  return secret.length > 0 && given.length === secret.length && timingSafeEqual(given, secret);
}
