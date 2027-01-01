// Storage for the stamp card app.
// With DATABASE_URL / POSTGRES_URL (Vercel + Neon) data lives in Postgres.
// Without it, local development uses .data/store.json.
import { promises as fs } from "node:fs";
import path from "node:path";
import { randomBytes } from "node:crypto";
import { neon } from "@neondatabase/serverless";

export type Card = {
  id: string; adminKey: string; business: string; reward: string; goal: number;
  bg: string; fg: string; accent: string; logo: string; createdAt: number;
  lat?: number; lng?: number; // shop location, for "you are nearby" messages
  spend?: number; // average euros per visit, filled in by the business
  plan?: "monthly" | "yearly"; // set by the owner after payment in Stripe
  walletErrorAt?: number; // last time Google Wallet could not be updated
  category?: string; website?: string; // noted by the owner for their overview
  posterPlaced?: boolean; // the QR poster is at their counter
  icon?: string; // picture on a full stamp
  stamp?: string; // the business's own picture for a full stamp, instead of icon
  font?: string; posterBg?: string; posterFg?: string; // empty poster colours mean: same as the card
  dot?: string; // colour of a full stamp when icon is "plain": a filled circle
  logoBg?: "none"; // no white block behind the logo
  designedAt?: number; // last change of the design, so wallets fetch the new logo
  email?: string; // the business's address, for the owner only: never in publicCard
  mailedAt?: number; // last login mail, to limit how often one is sent
  staffKey?: string; // for the scanner in the dashboard: can scan and stamp, nothing else
  // Employees with their own code for the scanner. "off": the manager took the access away for now.
  staff?: { id: string; name: string; key: string; codeHash: string; off?: boolean }[];
  paidUntil?: number; paidPlan?: "monthly" | "yearly"; checkedAt?: number; // from Stripe
  passwordHash?: string; passwordSentAt?: number; // the app password, mailed after payment
};
export type Member = {
  token: string; cardId: string; name: string; email: string;
  stamps: number; redeemed: number; marketing: boolean;
  lastScan: number; createdAt: number;
  // Last day at the shop, and the one before it so "undo" can put it back.
  lastVisit?: number; prevVisit?: number;
  log?: [number, number][]; // every scan: when, and how many stamps (0 = the reward was given)
  visitsBefore?: number; // visits from before the log started
  lastAdd?: number; // stamps given at the last scan, so "undo" takes back all of them
  applePush?: Record<string, string>; // iPhones holding the pass: device id to push token
  updatedAt?: number; // last time something on the card changed
};

// A business the owner is talking to that has no card yet.
export type Lead = {
  id: string; name: string; category: string; contact: string; note: string;
  stage: "new" | "contacted" | "interested"; plan: "" | "monthly" | "yearly"; createdAt: number;
  follow?: string; // day to get back to them, YYYY-MM-DD
};

export const newId = (bytes = 9) => randomBytes(bytes).toString("base64url");

type Store = {
  getCard(id: string): Promise<Card | null>;
  putCard(card: Card): Promise<void>;
  listCards(): Promise<Card[]>;
  getMember(token: string): Promise<Member | null>;
  listMembers(cardId: string): Promise<Member[]>;
  listMembersByDevice(deviceId: string): Promise<Member[]>;
  addMember(member: Member): Promise<void>;
  // Applies fn to the latest version, so two scans never overwrite each other.
  changeMember<T>(token: string, fn: (m: Member) => T): Promise<T | null>;
  deleteMember(token: string): Promise<void>;
  listLeads(): Promise<Lead[]>;
  putLead(lead: Lead): Promise<void>;
  deleteLead(id: string): Promise<void>;
};

function postgres(url: string): Store {
  const sql = neon(url);
  let ready: Promise<unknown> | null = null;
  const init = () => (ready ??= (async () => {
    await sql`CREATE TABLE IF NOT EXISTS stamp_cards (id text PRIMARY KEY, data jsonb NOT NULL)`;
    await sql`CREATE TABLE IF NOT EXISTS stamp_members (token text PRIMARY KEY, card_id text NOT NULL, version int NOT NULL DEFAULT 0, data jsonb NOT NULL)`;
    await sql`CREATE INDEX IF NOT EXISTS stamp_members_card ON stamp_members (card_id)`;
    await sql`CREATE TABLE IF NOT EXISTS stamp_leads (id text PRIMARY KEY, data jsonb NOT NULL)`;
  })().catch((e) => { ready = null; throw e; }));
  return {
    async getCard(id) {
      await init();
      const [row] = await sql`SELECT data FROM stamp_cards WHERE id = ${id}`;
      return (row?.data as Card) ?? null;
    },
    async putCard(c) {
      await init();
      await sql`INSERT INTO stamp_cards (id, data) VALUES (${c.id}, ${JSON.stringify(c)})
        ON CONFLICT (id) DO UPDATE SET data = EXCLUDED.data`;
    },
    async listCards() {
      await init();
      const rows = await sql`SELECT data FROM stamp_cards`;
      return rows.map((r) => r.data as Card);
    },
    async getMember(token) {
      await init();
      const [row] = await sql`SELECT data FROM stamp_members WHERE token = ${token}`;
      return (row?.data as Member) ?? null;
    },
    async listMembers(cardId) {
      await init();
      const rows = await sql`SELECT data FROM stamp_members WHERE card_id = ${cardId}`;
      return rows.map((r) => r.data as Member);
    },
    async listMembersByDevice(deviceId) {
      await init();
      const rows = await sql`SELECT data FROM stamp_members WHERE data->'applePush' ->> ${deviceId} IS NOT NULL`;
      return rows.map((r) => r.data as Member);
    },
    async addMember(m) {
      await init();
      await sql`INSERT INTO stamp_members (token, card_id, data) VALUES (${m.token}, ${m.cardId}, ${JSON.stringify(m)})`;
    },
    async changeMember(token, fn) {
      await init();
      for (let attempt = 0; attempt < 5; attempt++) {
        const [row] = await sql`SELECT data, version FROM stamp_members WHERE token = ${token}`;
        if (!row) return null;
        const m = row.data as Member;
        const result = fn(m);
        const saved = await sql`UPDATE stamp_members SET data = ${JSON.stringify(m)}, version = version + 1
          WHERE token = ${token} AND version = ${row.version} RETURNING token`;
        if (saved.length) return result;
      }
      throw new Error("Card is busy, try again");
    },
    async deleteMember(token) {
      await init();
      await sql`DELETE FROM stamp_members WHERE token = ${token}`;
    },
    async listLeads() {
      await init();
      const rows = await sql`SELECT data FROM stamp_leads`;
      return rows.map((r) => r.data as Lead);
    },
    async putLead(l) {
      await init();
      await sql`INSERT INTO stamp_leads (id, data) VALUES (${l.id}, ${JSON.stringify(l)})
        ON CONFLICT (id) DO UPDATE SET data = EXCLUDED.data`;
    },
    async deleteLead(id) {
      await init();
      await sql`DELETE FROM stamp_leads WHERE id = ${id}`;
    },
  };
}

function localFile(): Store {
  type Data = { cards: Record<string, Card>; members: Record<string, Member>; leads?: Record<string, Lead> };
  const FILE = path.join(process.cwd(), ".data", "store.json");
  let queue: Promise<unknown> = Promise.resolve();
  async function read(): Promise<Data> {
    if (process.env.VERCEL) throw new Error("No database configured");
    try {
      return JSON.parse(await fs.readFile(FILE, "utf8"));
    } catch (e) {
      if ((e as NodeJS.ErrnoException).code === "ENOENT") return { cards: {}, members: {} };
      throw e;
    }
  }
  function update<T>(fn: (data: Data) => T): Promise<T> {
    const run = queue.then(async () => {
      const data = await read();
      const result = fn(data);
      await fs.mkdir(path.dirname(FILE), { recursive: true });
      await fs.writeFile(FILE + ".tmp", JSON.stringify(data));
      await fs.rename(FILE + ".tmp", FILE);
      return result;
    });
    queue = run.catch(() => {});
    return run;
  }
  return {
    getCard: async (id) => (await read()).cards[id] ?? null,
    putCard: (c) => update((d) => { d.cards[c.id] = c; }),
    listCards: async () => Object.values((await read()).cards),
    getMember: async (t) => (await read()).members[t] ?? null,
    listMembers: async (id) => Object.values((await read()).members).filter((m) => m.cardId === id),
    listMembersByDevice: async (id) => Object.values((await read()).members).filter((m) => m.applePush?.[id]),
    addMember: (m) => update((d) => { d.members[m.token] = m; }),
    changeMember: (t, fn) => update((d) => (d.members[t] ? fn(d.members[t]) : null)),
    deleteMember: (t) => update((d) => { delete d.members[t]; }),
    listLeads: async () => Object.values((await read()).leads ?? {}),
    putLead: (l) => update((d) => { (d.leads ??= {})[l.id] = l; }),
    deleteLead: (id) => update((d) => { delete d.leads?.[id]; }),
  };
}

const url = process.env.DATABASE_URL || process.env.POSTGRES_URL;
export const store: Store = url ? postgres(url) : localFile();

export const publicCard = (c: Card) => ({
  id: c.id, business: c.business, reward: c.reward, goal: c.goal,
  bg: c.bg, fg: c.fg, accent: c.accent, logo: c.logo, icon: c.icon, stamp: c.stamp,
  font: c.font, posterBg: c.posterBg, posterFg: c.posterFg, dot: c.dot, logoBg: c.logoBg,
});
export const fail = (error: string, status = 400) => Response.json({ error }, { status });
export const text = (v: unknown, max: number) => (typeof v === "string" ? v.trim().slice(0, max) : "");
