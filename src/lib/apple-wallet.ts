// Apple Wallet passes. Inactive until these env vars exist:
// APPLE_PASS_CERT and APPLE_PASS_KEY (both PEM text).
import { createHash, createHmac, timingSafeEqual, X509Certificate } from "node:crypto";
import http2 from "node:http2";
import { sign, zip } from "./apple-sign";
import { stampStrip } from "./apple-strip";
import { APPLE_WWDR } from "./apple-wwdr";
import { businessLogo } from "./card-logo";
import type { Card, Member } from "./store";

const SERVICE = "https://www.growyourproof.com/api/apple";

export function appleConfig() {
  const cert = process.env.APPLE_PASS_CERT?.replace(/\\n/g, "\n");
  const key = process.env.APPLE_PASS_KEY?.replace(/\\n/g, "\n");
  const chain = process.env.APPLE_WWDR_CERT?.replace(/\\n/g, "\n") || APPLE_WWDR;
  if (!cert || !key || !chain) return null;
  // The pass type and team are written in the certificate itself.
  const subject = new X509Certificate(cert).subject;
  const passType = /^UID=(.+)$/m.exec(subject)?.[1], team = /^OU=(.+)$/m.exec(subject)?.[1];
  return passType && team ? { cert, key, chain, passType, team } : null;
}

// Proves to us that a request comes from a phone that holds this pass.
const authToken = (serial: string, key: string) => createHmac("sha256", key).update(serial).digest("base64url");

export function fromPass(request: Request, serial: string) {
  const c = appleConfig();
  if (!c) return false;
  const given = Buffer.from(request.headers.get("authorization") || "");
  const want = Buffer.from("ApplePass " + authToken(serial, c.key));
  return given.length === want.length && timingSafeEqual(given, want);
}

const rgb = (hex: string) => `rgb(${[1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16)).join(", ")})`;

export function passJson(card: Card, m: Member, passType: string, team: string, key: string) {
  return {
    formatVersion: 1,
    passTypeIdentifier: passType,
    teamIdentifier: team,
    serialNumber: m.token,
    organizationName: card.business,
    description: `${card.business} stamp card`,
    ...(!card.logo && { logoText: card.business }),
    backgroundColor: rgb(card.bg),
    foregroundColor: rgb(card.fg),
    labelColor: rgb(card.accent),
    webServiceURL: SERVICE,
    authenticationToken: authToken(m.token, key),
    barcodes: [{ format: "PKBarcodeFormatQR", message: m.token, messageEncoding: "iso-8859-1" }],
    // The phone shows the card on the lock screen near the shop.
    ...(card.lat !== undefined && {
      locations: [{ latitude: card.lat, longitude: card.lng, relevantText: `You’re near ${card.business}` }],
    }),
    // The stamps themselves are drawn in strip.png.
    suppressStripShine: true,
    storeCard: {
      secondaryFields: [
        { key: "left", label: "REMAINING", value: toGo(card.goal - m.stamps) },
        { key: "count", label: "STAMPS", value: `${m.stamps}/${card.goal}`, changeMessage: "Your stamps: %@", textAlignment: "PKTextAlignmentRight" },
      ],
      auxiliaryFields: [
        { key: "reward", label: "REWARD", value: card.reward },
        { key: "name", label: "CARDHOLDER", value: m.name, textAlignment: "PKTextAlignmentRight" },
      ],
      backFields: [{ key: "about", label: "How it works", value: "Show the code at the counter to collect stamps." }],
    },
  };
}

const toGo = (left: number) => (left <= 0 ? "🎉 Reward ready!" : String(left));

export async function buildPass(card: Card, m: Member): Promise<Buffer | null> {
  const c = appleConfig();
  if (!c) return null;
  const files: Record<string, Buffer> = {
    "pass.json": Buffer.from(JSON.stringify(passJson(card, m, c.passType, c.team, c.key))),
  };
  // The icon shows in notifications. On the card itself: the business's logo, or just its name.
  [files["icon.png"], files["icon@2x.png"], files["icon@3x.png"]] = await Promise.all([29, 58, 87].map((n) => businessLogo(card, n)));
  const logo = /^data:image\/png;base64,(.+)$/.exec(card.logo || "")?.[1];
  if (logo) files["logo.png"] = files["logo@2x.png"] = Buffer.from(logo, "base64");
  [files["strip@2x.png"], files["strip@3x.png"]] = await Promise.all([stampStrip(card, m.stamps, 2), stampStrip(card, m.stamps, 3)]);
  const manifest = Object.fromEntries(Object.entries(files).map(([n, d]) => [n, createHash("sha1").update(d).digest("hex")]));
  files["manifest.json"] = Buffer.from(JSON.stringify(manifest));
  files["signature"] = sign(files["manifest.json"], c.cert, c.key, c.chain);
  return zip(files);
}

export const passResponse = (pass: Buffer, updatedAt: number) =>
  new Response(new Uint8Array(pass), {
    headers: {
      "content-type": "application/vnd.apple.pkpass",
      "content-disposition": 'attachment; filename="stamp-card.pkpass"',
      "cache-control": "no-store",
      "last-modified": new Date(updatedAt).toUTCString(),
    },
  });

// Tells the phones that hold this pass to fetch the new version.
export async function applePush(m: Member) {
  const c = appleConfig();
  const tokens = Object.values(m.applePush || {});
  if (!c || !tokens.length) return;
  const session = http2.connect("https://api.push.apple.com", { cert: c.cert, key: c.key });
  try {
    await Promise.all(tokens.map((t) => new Promise<void>((resolve, reject) => {
      session.once("error", reject);
      const req = session.request({ ":method": "POST", ":path": "/3/device/" + encodeURIComponent(t), "apns-topic": c.passType });
      req.setTimeout(5000, () => { req.close(); reject(new Error("Apple push timed out")); });
      req.on("response", (h) => {
        if (h[":status"] !== 200) console.error("Apple push said", h[":status"]);
      });
      req.on("error", reject);
      req.on("close", () => resolve());
      req.resume();
      req.end("{}");
    })));
  } finally {
    session.close();
  }
}
