// Google Wallet loyalty passes. Inactive until these env vars exist:
// GOOGLE_WALLET_ISSUER_ID, GOOGLE_WALLET_SA_EMAIL, GOOGLE_WALLET_PRIVATE_KEY
import { createSign } from "node:crypto";
import type { Card, Member } from "./store";

function config() {
  const issuer = process.env.GOOGLE_WALLET_ISSUER_ID;
  const email = process.env.GOOGLE_WALLET_SA_EMAIL;
  const key = process.env.GOOGLE_WALLET_PRIVATE_KEY?.replace(/\\n/g, "\n");
  return issuer && email && key ? { issuer, email, key } : null;
}

function sign(payload: object, key: string) {
  const b64 = (o: object) => Buffer.from(JSON.stringify(o)).toString("base64url");
  const body = `${b64({ alg: "RS256", typ: "JWT" })}.${b64(payload)}`;
  return `${body}.${createSign("RSA-SHA256").update(body).sign(key, "base64url")}`;
}


// What every card of one business shares.
function classObject(issuer: string, card: Card) {
  return {
    id: `${issuer}.c_${card.id}`, issuerName: card.business,
    programName: `${card.goal} stamps = ${card.reward}`, hexBackgroundColor: card.bg,
    // The number makes Google fetch a changed logo again.
    programLogo: { sourceUri: { uri: `https://www.growyourproof.com/api/cards/${card.id}/logo?v=${card.designedAt || 0}` } },
  };
}

function passObject(issuer: string, card: Card, m: Member) {
  return {
    id: `${issuer}.m_${m.token}`,
    // Google shows a notification when the customer is near the shop.
    ...(card.lat !== undefined && { merchantLocations: [{ latitude: card.lat, longitude: card.lng }] }),
    classId: `${issuer}.c_${card.id}`,
    state: "ACTIVE",
    accountName: m.name,
    accountId: m.token.slice(0, 8),
    loyaltyPoints: { label: "Stamps", balance: { string: `${m.stamps}/${card.goal}` } },
    barcode: { type: "QR_CODE", value: m.token },
  };
}

export function googleSaveUrl(card: Card, m: Member): string | null {
  const c = config();
  if (!c) return null;
  const token = sign({
    iss: c.email, aud: "google", typ: "savetowallet", iat: Math.floor(Date.now() / 1000),
    payload: {
      loyaltyClasses: [{ ...classObject(c.issuer, card), reviewStatus: "UNDER_REVIEW" }],
      loyaltyObjects: [passObject(c.issuer, card, m)],
    },
  }, c.key);
  return `https://pay.google.com/gp/v/save/${token}`;
}

async function send(c: NonNullable<ReturnType<typeof config>>, path: string, body: object) {
  const now = Math.floor(Date.now() / 1000);
  const assertion = sign({
    iss: c.email, scope: "https://www.googleapis.com/auth/wallet_object.issuer",
    aud: "https://oauth2.googleapis.com/token", iat: now, exp: now + 600,
  }, c.key);
  const auth = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    body: new URLSearchParams({ grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion }),
  });
  if (!auth.ok) throw new Error(`Google auth failed: ${auth.status}`);
  const { access_token } = await auth.json();
  const res = await fetch(`https://walletobjects.googleapis.com/walletobjects/v1/${path}`, {
    method: "PATCH",
    headers: { authorization: `Bearer ${access_token}`, "content-type": "application/json" },
    body: JSON.stringify(body),
  });
  // 404 = the customer never added it to Google Wallet
  if (!res.ok && res.status !== 404) throw new Error(`Google update failed: ${res.status}`);
}

// Pushes the new stamp count to a pass that is already saved.
export async function googleUpdate(card: Card, m: Member) {
  const c = config();
  if (!c) return;
  const o = passObject(c.issuer, card, m);
  await send(c, `loyaltyObject/${o.id}`, { loyaltyPoints: o.loyaltyPoints, merchantLocations: o.merchantLocations });
}

// Pushes a new design to the cards of a business that are already saved.
export async function googleDesign(card: Card) {
  const c = config();
  if (!c) return;
  const o = classObject(c.issuer, card);
  await send(c, `loyaltyClass/${o.id}`, { ...o, reviewStatus: "UNDER_REVIEW" });
}
