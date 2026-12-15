// BabboDefense run reports: one per finished or abandoned run, sent by the game itself (unless the player turned
// the statistics off in its settings). Anonymous: a random install id, no names, no IP stored. Used to balance the
// difficulty levels. Pure functions: the Worker (index.js) and the tests use them alike.

export const MAX_RUN_BYTES = 16 * 1024;
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
const RESULTS = new Set(["vittoria", "sconfitta", "abbandono"]);
const BIOMES = new Set(["sudatorium", "emoroider", "desertum"]);
const GENERALS = new Set(["masturzio", "minkia", "anziano"]);
// War Bulletin ids, as in the game's Bulletin.cs.
const AFFIXES = new Set(["rinforzati", "di_corsa", "inflazione", "nebbia", "solidali", "pozza_di_linfa", "rigenerazione",
  "scudati", "boss_gonfiato", "fantasmi", "terremoto", "stormo"]);
const FAVORS = new Set(["saldi_masturzio", "cassa_minkia", "rimborso_pieno", "nucleo_blindato", "munizioni_extra", "doppia_chiamata"]);
const WEEK = /^\d{4}-W(0[1-9]|[1-4]\d|5[0-3])$/;
const MAX_LEVEL = 9999;   // the game has no top level: each win unlocks the next

export class RunError extends Error {
  constructor(code, message) {
    super(message);
    this.code = code;
  }
}

function text(value, max, field, required = false) {
  if (value === undefined || value === null || value === "") {
    if (required) throw new RunError("field", `Missing field: ${field}.`);
    return undefined;
  }
  if (typeof value !== "string") throw new RunError("field", `Field ${field} must be a string.`);
  return value.slice(0, max);
}

function int(value, min, max, field) {
  if (!Number.isInteger(value) || value < min || value > max) throw new RunError("field", `Field ${field} is out of range.`);
  return value;
}

/** Checks a run report and returns the stored form; throws RunError when it is not a valid report. */
export function parseRun(raw) {
  let j;
  try {
    j = JSON.parse(raw);
  } catch {
    throw new RunError("json", "The report is not valid JSON.");
  }
  if (!j || typeof j !== "object" || Array.isArray(j)) throw new RunError("json", "The report must be a JSON object.");
  if (j.v !== 1) throw new RunError("version", "Unknown report version.");
  const install = text(j.install, 36, "install", true);
  if (!UUID.test(install)) throw new RunError("field", "Field install must be a UUID.");
  const result = text(j.result, 12, "result", true);
  if (!RESULTS.has(result)) throw new RunError("field", "Unknown result.");
  const biome = text(j.biome, 12, "biome", true);
  if (!BIOMES.has(biome)) throw new RunError("field", "Unknown biome.");
  const at = text(j.at, 30, "at", true);
  if (Number.isNaN(Date.parse(at))) throw new RunError("field", "Field at must be a date.");

  const perks = Array.isArray(j.perks) ? j.perks.slice(0, 12).map((p, i) => text(p, 40, `perks[${i}]`, true)) : [];
  const bonus = Array.isArray(j.bonus)
    ? j.bonus.slice(0, 3).map((b) => {
        const g = text(b?.g, 12, "bonus.g", true);
        if (!GENERALS.has(g)) throw new RunError("field", "Unknown general.");
        return { s: int(b.s, 1, 3, "bonus.s"), w: int(b.w, 0, 8, "bonus.w"), g };
      })
    : [];
  const waves = Array.isArray(j.waves)
    ? j.waves.slice(0, 30).map((w) => ({
        s: int(w?.s, 1, 3, "waves.s"), w: int(w.w, 1, 8, "waves.w"), core: int(w.core, 0, 999, "waves.core"),
        gold: int(w.gold, 0, 1000000, "waves.gold"), towers: int(w.towers, 0, 500, "waves.towers"),
        kills: int(w.kills, 0, 100000, "waves.kills"), leaks: int(w.leaks, 0, 1000, "waves.leaks"),
        secs: int(w.secs, 0, 100000, "waves.secs"),
      }))
    : [];
  const towers = {};
  if (j.towers && typeof j.towers === "object" && !Array.isArray(j.towers))
    for (const [k, v] of Object.entries(j.towers).slice(0, 10)) towers[text(k, 20, "towers.key", true)] = int(v, 0, 500, "towers.value");

  // War Bulletin runs (weekly challenge): the week, the level, the active malus and the favour.
  let bulletin;
  if (j.mode === "bollettino") {
    // Checked whole, before any cut: a longer value is refused, not shortened into a valid one.
    const week = text(j.week, 100, "week", true);
    if (!WEEK.test(week)) throw new RunError("field", "Field week must look like 2026-W51.");
    if (j.affixes !== undefined && !Array.isArray(j.affixes)) throw new RunError("field", "Field affixes must be a list.");
    const affixes = (j.affixes ?? []).map((a, i) => text(a, 100, `affixes[${i}]`, true));
    if (affixes.length > 4) throw new RunError("field", "Too many affixes.");
    if (affixes.some((a) => !AFFIXES.has(a))) throw new RunError("field", "Unknown affix.");
    if (new Set(affixes).size !== affixes.length) throw new RunError("field", "Repeated affix.");
    const favor = text(j.favor, 100, "favor");
    if (favor !== undefined && !FAVORS.has(favor)) throw new RunError("field", "Unknown favour.");
    bulletin = { week, level: int(j.bulletin, 1, MAX_LEVEL, "bulletin"), affixes, favor };
  }

  return {
    v: 1,
    install,
    build: text(j.build, 20, "build"),
    version: text(j.version, 20, "version"),
    os: text(j.os, 60, "os"),
    lang: text(j.lang, 10, "lang"),
    difficulty: int(j.difficulty, 0, 2, "difficulty"),
    biome,
    hero: text(j.hero, 20, "hero"),
    result,
    sector: int(j.sector, 1, 3, "sector"),
    wave: int(j.wave, 0, 8, "wave"),
    core: int(j.core, 0, 999, "core"),
    coreMax: int(j.coreMax, 1, 999, "coreMax"),
    kills: int(j.kills, 0, 100000, "kills"),
    seconds: int(j.seconds, 0, 100000, "seconds"),
    score: int(j.score, 0, 100000000, "score"),
    perks,
    bonus,
    towers,
    waves,
    ...(bulletin ? { mode: "bollettino", bulletin } : {}),
    at,
  };
}

/** KV metadata shown in the admin list (KV allows at most 1024 bytes). */
export function runMeta(r) {
  return {
    result: r.result, difficulty: r.difficulty, biome: r.biome, sector: r.sector, wave: r.wave,
    core: `${r.core}/${r.coreMax}`, minutes: Math.round(r.seconds / 60), build: r.build ?? "", install: r.install.slice(0, 8),
    ...(r.bulletin ? { bulletin: `${r.bulletin.week} +${r.bulletin.level}` } : {}),
  };
}

export function runKey(now, id) {
  const iso = now.toISOString();
  return `bd/${iso.slice(0, 10)}/${iso.slice(11, 19).replaceAll(":", "")}-${id}.json`;
}
