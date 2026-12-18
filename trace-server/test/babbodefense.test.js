import { test } from "node:test";
import assert from "node:assert/strict";
import { parseRun, runMeta, runKey, RunError, nextEntry, renamedEntry, boardView, playerName, cleanName } from "../src/babbodefense.js";

const good = {
  v: 1, install: "0f8fad5b-d9cb-469f-a165-70867728950e", build: "a3228f3", version: "1.0.0-BETA", os: "Mac OS X 26.2",
  lang: "it", difficulty: 1, biome: "desertum", hero: "Ingegnera", result: "vittoria", sector: 3, wave: 8, core: 18, coreMax: 30,
  kills: 980, seconds: 1210, score: 52000, perks: ["Crit:1", "FireRate:0"], bonus: [{ s: 1, w: 7, g: "minkia" }],
  towers: { Mitragliera: 9, Laser: 4 }, waves: [{ s: 1, w: 1, core: 30, gold: 40, towers: 3, kills: 12, leaks: 0, secs: 35 }],
  at: "2026-12-14T11:00:00Z",
};

test("a valid run is kept with every field", () => {
  const r = parseRun(JSON.stringify(good));
  assert.equal(r.result, "vittoria");
  assert.equal(r.waves.length, 1);
  assert.deepEqual(r.towers, { Mitragliera: 9, Laser: 4 });
  assert.equal(runMeta(r).core, "18/30");
});

test("unknown values and wrong types are refused", () => {
  for (const bad of [{ v: 2 }, { install: "x" }, { result: "pareggio" }, { biome: "luna" }, { difficulty: 7 },
    { bonus: [{ s: 1, w: 1, g: "pippo" }] }, { waves: [{ s: 9 }] }, { core: -1 }, { at: "ieri" }]) {
    assert.throws(() => parseRun(JSON.stringify({ ...good, ...bad })), RunError);
  }
  assert.throws(() => parseRun("non json"), RunError);
});

test("long lists are cut, long texts trimmed", () => {
  const r = parseRun(JSON.stringify({ ...good, perks: Array(40).fill("Crit:2"), os: "x".repeat(300) }));
  assert.equal(r.perks.length, 12);
  assert.equal(r.os.length, 60);
});

test("keys sort by date under bd/", () => {
  assert.match(runKey(new Date("2026-12-14T11:22:33Z"), "id"), /^bd\/2026-12-14\/112233-id\.json$/);
});

test("keeps the War Bulletin fields", () => {
  const r = parseRun(JSON.stringify({ ...good, mode: "bollettino", week: "2026-W51", bulletin: 7, affixes: ["rinforzati", "scudati"], favor: "cassa_minkia" }));
  assert.deepEqual(r.bulletin, { week: "2026-W51", level: 7, affixes: ["rinforzati", "scudati"], favor: "cassa_minkia" });
  assert.equal(runMeta(r).bulletin, "2026-W51 +7");
});

test("refuses a bad bulletin week or affix", () => {
  const base = { ...good, mode: "bollettino", bulletin: 2 };
  assert.throws(() => parseRun(JSON.stringify({ ...base, week: "settimana" })), RunError);
  for (const week of ["2026-W00", "2026-W54", "2026-W99", "2026-W51-old", "2026-W51<script>"])
    assert.throws(() => parseRun(JSON.stringify({ ...base, week })), RunError, week);
  const ok = { ...base, week: "2026-W53" };
  assert.throws(() => parseRun(JSON.stringify({ ...ok, affixes: ["<script>"] })), RunError);
  assert.throws(() => parseRun(JSON.stringify({ ...ok, affixes: ["pippo"] })), RunError);
  assert.throws(() => parseRun(JSON.stringify({ ...ok, affixes: ["stormo", "stormo"] })), RunError);
  assert.throws(() => parseRun(JSON.stringify({ ...ok, affixes: ["rinforzati", "scudati", "stormo", "nebbia", "fantasmi"] })), RunError);
  assert.throws(() => parseRun(JSON.stringify({ ...ok, favor: "regalo" })), RunError);
});

test("bulletin level: no top level in the game, a missing level is refused, the favour is optional", () => {
  const base = { ...good, mode: "bollettino", week: "2026-W51" };
  assert.equal(parseRun(JSON.stringify({ ...base, bulletin: 100 })).bulletin.level, 100);
  assert.throws(() => parseRun(JSON.stringify(base)), RunError);
  assert.throws(() => parseRun(JSON.stringify({ ...base, bulletin: 0 })), RunError);
  assert.equal(parseRun(JSON.stringify({ ...base, bulletin: 3 })).bulletin.favor, undefined);
});

test("a normal run has no bulletin fields", () => {
  const r = parseRun(JSON.stringify(good));
  assert.equal("mode" in r, false);
  assert.equal("bulletin" in r, false);
  assert.equal(runMeta(r).bulletin, undefined);
});

test("keeps the wave a lost run ended in", () => {
  const last = { s: 3, w: 4, phase: "Defeat", coreStart: 35, gold: 120, leaked: { Guscioduro: { n: 2, dmg: 4 } }, towers: ["Laser:3", "Arco:1"] };
  const r = parseRun(JSON.stringify({ ...good, result: "sconfitta", last }));
  assert.deepEqual(r.last, last);
  assert.equal(parseRun(JSON.stringify(good)).last, undefined);
  for (const bad of [{ ...last, w: 9 }, { ...last, phase: "Boh" }, { ...last, towers: ["Laser"] }, { ...last, leaked: [] }, "x"])
    assert.throws(() => parseRun(JSON.stringify({ ...good, last: bad })), RunError);
});

test("keeps the demo edition and the tutorial step", () => {
  const r = parseRun(JSON.stringify({ ...good, edition: "demo", mode: "addestramento", step: "ondata2", result: "abbandono" }));
  assert.equal(r.edition, "demo");
  assert.equal(r.mode, "addestramento");
  assert.equal(r.step, "ondata2");
  assert.equal(runMeta(r).tutorial, "ondata2");
  assert.equal(parseRun(JSON.stringify(good)).edition, undefined);
  assert.throws(() => parseRun(JSON.stringify({ ...good, edition: "full" })), RunError);
  assert.throws(() => parseRun(JSON.stringify({ ...good, mode: "addestramento" })), RunError);
  assert.throws(() => parseRun(JSON.stringify({ ...good, mode: "addestramento", step: "<b>" })), RunError);
});

test("keeps how an abandoned run was left and how often a run was continued", () => {
  const r = parseRun(JSON.stringify({ ...good, result: "abbandono", left: "chiuso", saved: true, resumed: 2 }));
  assert.equal(r.left, "chiuso");
  assert.equal(r.saved, true);
  assert.equal(r.resumed, 2);
  assert.equal(runMeta(r).left, "chiuso (salvata)");
  const won = parseRun(JSON.stringify({ ...good, result: "vittoria", left: "menu" }));
  assert.equal(won.left, undefined);
  assert.equal(won.resumed, undefined);
  assert.throws(() => parseRun(JSON.stringify({ ...good, result: "abbandono", left: "boh" })), RunError);
  assert.throws(() => parseRun(JSON.stringify({ ...good, result: "abbandono", saved: "si" })), RunError);
});

const U = (n) => `${String(n).repeat(8)}-1111-2222-3333-444444444444`;
const brun = (install, level, result, score, name) => ({ install, result, score, hero: "Ranger", bulletin: { week: "2026-W51", level }, ...(name ? { name } : {}) });

test("weekly leaderboard: best run per install, levels beaten first, install id never shown", () => {
  const board = {};
  for (const r of [brun(U(1), 3, "vittoria", 9000), brun(U(2), 4, "sconfitta", 12000), brun(U(3), 4, "vittoria", 5000)]) board[r.install] = nextEntry(board[r.install], r);
  assert.equal(nextEntry(board[U(1)], brun(U(1), 2, "vittoria", 99999)), null);
  assert.equal(nextEntry(undefined, brun(U(4), 5, "abbandono", 1)), null);
  const entries = Object.entries(board).map(([install, e]) => ({ install, ...e }));
  const view = boardView(entries, U(1));
  assert.deepEqual(view.top.map((e) => e.rank + ":" + e.level + ":" + e.score), ["1:4:5000", "2:4:12000", "3:3:9000"]);
  assert.equal(view.me.rank, 3);
  assert.equal(view.players, 3);
  assert.ok(!JSON.stringify(view).includes(U(1)));
  assert.equal(view.top[0].name, playerName(U(3)));
  assert.match(playerName("x"), /^[A-Z][a-z]+ [A-Z][a-z]+ \d{2}$/);
  assert.equal(boardView(null, "").top.length, 0);
});

test("chosen leaderboard names: tidy, short, no insults, no false alarms", () => {
  assert.equal(cleanName("  Luca   il  Grande "), "Luca il Grande");
  assert.equal(cleanName("Zè_Babbo.99"), "Zè_Babbo.99");
  for (const fine of ["Claudio", "Magnifica", "Cristoforo", "Penelope", "Figaro", "Sussex 7", "Knight", "Nightmare", "Nigel", "Lucaz", "Picazo",
    "Luca Zanetti", "Foti", "Ignazio", "Donazione", "Badminton", "Troiano"]) assert.equal(cleanName(fine), fine, fine);
  for (const bad of ["ab", "a".repeat(17), "<script>", "C4zz0ne", "s t r o n z o", "FUUUCK", "Minchione", 42, "-abc", "abc-", "Сazzo", "Troia", "porco dio", "Nazi"])
    assert.equal(cleanName(bad), null, String(bad));
});

test("names on the board: kept, changed by a later run or a rename, reset to the made-up one", () => {
  let e = nextEntry(undefined, brun(U(5), 1, "vittoria", 10, "Pippo"));
  assert.equal(e.name, "Pippo");
  e = nextEntry(e, brun(U(5), 1, "vittoria", 5, "Pluto"));   // worse run, new name
  assert.equal(e.name, "Pluto");
  assert.equal(e.score, 10);
  e = nextEntry(e, brun(U(5), 2, "vittoria", 20));            // better run without a name keeps the chosen one
  assert.equal(e.name, "Pluto");
  assert.equal(renamedEntry(e, "Paperino").name, "Paperino");
  assert.equal(renamedEntry(e, "").name, undefined);
  assert.equal(renamedEntry(undefined, "X"), null);
  assert.equal(boardView([{ install: U(5), ...renamedEntry(e, "") }], U(5)).me.name, playerName(U(5)));
  assert.equal(nextEntry(undefined, { ...brun(U(6), 1, "vittoria", 1), hero: "<b>x</b>" }).hero, "");
  assert.equal(parseRun(JSON.stringify({ ...good, mode: "bollettino", week: "2026-W51", bulletin: 1, name: "Cazzone" })).name, undefined);
});
