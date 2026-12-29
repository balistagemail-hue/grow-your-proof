// Each employee logs in to the app with a code of their own. We keep only a hash.
import { createHash, randomInt } from "node:crypto";

// No 0/O or 1/l/I: the code is typed over from a mail or a screen.
const LETTERS = "ABCDEFGHJKMNPQRSTUVWXYZ23456789";

export function newStaffCode() {
  const part = () => Array.from({ length: 5 }, () => LETTERS[randomInt(LETTERS.length)]).join("");
  return `${part()}-${part()}`;
}

// Capitals, spaces and the dash don't matter when typing.
export const staffCodeHash = (code: string) =>
  createHash("sha256").update(code.toUpperCase().replace(/[^A-Z0-9]/g, "")).digest("hex");
