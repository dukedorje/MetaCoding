/**
 * Same traces as the extracted Conduit selector. Predictions only.
 * lawful: physical = timestamp, logical = 0, replicaId = event id.
 * rank: physical = timestamp, logical = 0, one shared replicaId.
 * idfirst / lastts are hand near-misses, not pickLatest.
 */
import { pickLatest } from "../../../src/kernel/lww.ts";

type Item = { ts: number; id: string; payload: string };
type Case = { name: string; items: Item[] };

const text = await Bun.file(process.argv[2]!).text();
const cases: Case[] = [];
let cur: Case | null = null;
for (const line of text.split("\n")) {
  if (line.startsWith("CASE ")) {
    cur = { name: line.slice(5), items: [] };
    cases.push(cur);
  } else if (line === "END") {
    cur = null;
  } else if (line.startsWith("ITEM ") && cur) {
    const [ts, id, payload] = line.slice(5).split("\t");
    cur.items.push({ ts: Number(ts), id: id!, payload: payload! });
  }
}

function idOf(items: Item[], winner: Item | undefined): string {
  return winner ? winner.id : "NONE";
}

function idFirst(items: Item[]): Item | undefined {
  let best: Item | undefined;
  for (const it of items) {
    if (!best || it.id > best.id || (it.id === best.id && it.ts > best.ts)) best = it;
  }
  return best;
}

function lastOnTimestamp(items: Item[]): Item | undefined {
  let best: Item | undefined;
  for (const it of items) {
    if (!best || it.ts >= best.ts) best = it;
  }
  return best;
}

for (const c of cases) {
  const lawful = pickLatest(c.items, (e) => ({ physical: e.ts, logical: 0, replicaId: e.id }));
  const rank = pickLatest(c.items, (e) => ({ physical: e.ts, logical: 0, replicaId: "rank" }));
  const first = idFirst(c.items);
  const last = lastOnTimestamp(c.items);
  const payload = lawful?.payload ?? "-";
  console.log(
    `${c.name}\tlawful\t${idOf(c.items, lawful)}\t${payload}\trank\t${idOf(c.items, rank)}\tidfirst\t${idOf(c.items, first)}\tlast\t${idOf(c.items, last)}`,
  );
}
