// The numbers in the manager's overview: who comes most, and stamps and rewards per day and month.
import type { Member } from "./store";

const DAY = 24 * 60 * 60 * 1000;
export const zone = (tz: string | null) => {
  try { new Intl.DateTimeFormat("en", { timeZone: tz || "" }); return tz!; } catch { return "Asia/Makassar"; }
};
// "2027-01-31" on the shop's own calendar.
const dayIn = (tz: string) => {
  const f = new Intl.DateTimeFormat("en-CA", { timeZone: tz, year: "numeric", month: "2-digit", day: "2-digit" });
  return (at: number) => f.format(at);
};

/** Visits are days on which something was stamped or redeemed. Before 2027 only the last two were kept. */
function countVisits(m: Member, day: (at: number) => string) {
  const log = m.log || [];
  const before = m.visitsBefore ?? (log.length ? 0 : oldVisits(m));
  return before + new Set(log.map(([at]) => day(at))).size;
}
export const oldVisits = (m: Member) => (m.prevVisit ? 2 : m.lastVisit || m.lastScan ? 1 : 0);
export const visits = (m: Member, tz = zone(null)) => countVisits(m, dayIn(tz));

export function insights(members: Member[], goal: number, tz: string, now = Date.now()) {
  const day = dayIn(tz);
  const people = members.map((m) => ({
    name: m.name,
    stamps: m.stamps + m.redeemed * goal, // all stamps ever
    onCard: m.stamps,
    visits: countVisits(m, day),
    rewards: m.redeemed,
    lastVisit: m.lastVisit || m.lastScan || 0,
    since: m.createdAt,
  })).sort((a, b) => b.visits - a.visits || b.stamps - a.stamps || b.lastVisit - a.lastVisit);

  const events = members.flatMap((m) => (m.log || []).map(([at, stamps]) => ({ name: m.name, at, stamps })))
    .sort((a, b) => b.at - a.at);
  const empty = () => ({ stamps: 0, rewards: 0 });
  const days = new Map<string, { stamps: number; rewards: number }>();
  const months = new Map<string, { stamps: number; rewards: number }>();
  // Noon avoids skipping or doubling a day when the clock changes.
  const today = day(now), noon = Date.parse(`${today}T12:00:00Z`);
  for (let i = 29; i >= 0; i--) days.set(new Date(noon - i * DAY).toISOString().slice(0, 10), empty());
  const [year, month] = today.split("-").map(Number);
  for (let i = 11; i >= 0; i--) months.set(new Date(Date.UTC(year, month - 1 - i, 15)).toISOString().slice(0, 7), empty());
  for (const e of events) {
    const d = day(e.at);
    for (const total of [days.get(d), months.get(d.slice(0, 7))]) {
      if (!total) continue;
      if (e.stamps) total.stamps += e.stamps; else total.rewards++;
    }
  }
  const list = (m: typeof days) => [...m].map(([date, v]) => ({ date, ...v }));
  return {
    people: people.slice(0, 500),
    returning: people.filter((p) => p.visits >= 2).length,
    days: list(days), months: list(months),
    today: events.filter((e) => day(e.at) === today).slice(0, 200),
    gifts: events.filter((e) => !e.stamps).slice(0, 100),
    // Stamps from before we kept the date: they are in the totals, not in the days.
    undated: people.reduce((n, p) => n + p.stamps, 0) > events.reduce((n, e) => n + e.stamps, 0),
    inAppleWallet: members.filter((m) => Object.keys(m.applePush || {}).length > 0).length,
  };
}
