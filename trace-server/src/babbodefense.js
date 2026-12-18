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
export const WEEK = /^\d{4}-W(0[1-9]|[1-4]\d|5[0-3])$/;
const MAX_LEVEL = 9999;
const PHASES = new Set(["Break", "Wave", "Victory", "Defeat"]);
const STEP = /^[a-z0-9]{1,20}$/;
const LEFT = new Set(["chiuso", "menu", "nuova"]);
const TOWER_LEVEL = /^[A-Za-z]{1,20}:[1-9]$/;   // the game has no top level: each win unlocks the next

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

  // The wave a lost or abandoned run ended in (the game sends it since build d047bfb): Core at its start, gold in hand,
  // the enemies that reached the Core by kind (how many, life taken) and the towers on the field as "Kind:level".
  let last;
  if (j.last !== undefined) {
    const l = j.last;
    if (!l || typeof l !== "object" || Array.isArray(l)) throw new RunError("field", "Field last must be an object.");
    const phase = text(l.phase, 12, "last.phase");
    if (phase !== undefined && !PHASES.has(phase)) throw new RunError("field", "Unknown phase.");
    const leaked = {};
    if (l.leaked !== undefined) {
      if (!l.leaked || typeof l.leaked !== "object" || Array.isArray(l.leaked)) throw new RunError("field", "Field last.leaked must be an object.");
      for (const [k, v] of Object.entries(l.leaked).slice(0, 20))
        leaked[text(k, 24, "last.leaked.key", true)] = { n: int(v?.n, 0, 1000, "last.leaked.n"), dmg: int(v.dmg, 0, 999, "last.leaked.dmg") };
    }
    if (l.towers !== undefined && !Array.isArray(l.towers)) throw new RunError("field", "Field last.towers must be a list.");
    const lastTowers = (l.towers ?? []).slice(0, 80).map((t, i) => {
      const v = text(t, 24, `last.towers[${i}]`, true);
      if (!TOWER_LEVEL.test(v)) throw new RunError("field", "Field last.towers must hold Kind:level.");
      return v;
    });
    last = {
      s: int(l.s, 1, 3, "last.s"), w: int(l.w, 1, 8, "last.w"), ...(phase ? { phase } : {}),
      coreStart: int(l.coreStart, 0, 999, "last.coreStart"), gold: int(l.gold, 0, 1000000, "last.gold"), leaked, towers: lastTowers,
    };
  }

  // The free demo marks its reports; the tutorial sends one at its end (finished or left) with the step it stopped at.
  const edition = j.edition === undefined ? undefined : text(j.edition, 10, "edition");
  if (edition !== undefined && edition !== "demo") throw new RunError("field", "Unknown edition.");
  // How an abandoned run was left (game closed, back to the menu, a new run), whether it was saved to be continued,
  // and how many times a run was continued from its save.
  const left = j.left === undefined ? undefined : text(j.left, 10, "left");
  if (left !== undefined && !LEFT.has(left)) throw new RunError("field", "Unknown way of leaving.");
  if (j.saved !== undefined && typeof j.saved !== "boolean") throw new RunError("field", "Field saved must be true or false.");
  const resumed = j.resumed === undefined ? 0 : int(j.resumed, 0, 1000, "resumed");
  // The name the player chose for the War Bulletin leaderboard: kept only when acceptable, otherwise ignored.
  const name = j.mode === "bollettino" ? cleanName(j.name) : undefined;
  let tutorialStep;
  if (j.mode === "addestramento") {
    tutorialStep = text(j.step, 40, "step", true);
    if (!STEP.test(tutorialStep)) throw new RunError("field", "Unknown tutorial step.");
  }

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
    ...(edition ? { edition } : {}),
    ...(left && result === "abbandono" ? { left, ...(j.saved === true ? { saved: true } : {}) } : {}),
    ...(resumed > 0 ? { resumed } : {}),
    ...(name ? { name } : {}),
    ...(last ? { last } : {}),
    ...(tutorialStep ? { mode: "addestramento", step: tutorialStep } : {}),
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
    ...(r.edition ? { edition: r.edition } : {}),
    ...(r.step ? { tutorial: r.step } : {}),
    ...(r.left ? { left: r.left + (r.saved ? " (salvata)" : "") } : {}),
    ...(r.resumed ? { resumed: r.resumed } : {}),
  };
}

export function runKey(now, id) {
  const iso = now.toISOString();
  return `bd/${iso.slice(0, 10)}/${iso.slice(11, 19).replaceAll(":", "")}-${id}.json`;
}

// ------------------------------------------------------------------ War Bulletin weekly leaderboard
// Built from the War Bulletin run reports the game already sends (so only from players who left statistics on).
// One KV key per install and week (bd-lb/<week>/<install>), its best run in the key's metadata: two runs ending at
// the same time never overwrite each other, and the board is read with one list. Players appear under the name they
// chose or a made-up one derived from the install id; the install id itself is never sent back.

const RANKS = ["Recluta", "Caporale", "Sergente", "Tenente", "Capitano", "Maggiore", "Colonnello", "Generale"];
const WORDS = ["Babbo", "Spora", "Radice", "Duna", "Moscone", "Verme", "Ragno", "Nucleo", "Pomata", "Sudore", "Libellula", "Ammantide"];
export const BOARD_SIZE = 10;
const HERO = /^[A-Za-z]{1,20}$/;

export function boardPrefix(week) { return `bd-lb/${week}/`; }
export function boardEntryKey(week, install) { return `bd-lb/${week}/${install}`; }
export function validInstall(install) { return typeof install === "string" && UUID.test(install); }

/** A stable made-up name for an install: "Sergente Spora 47". */
export function playerName(install) {
  let h = 2166136261;
  for (const c of install) { h ^= c.charCodeAt(0); h = Math.imul(h, 16777619) >>> 0; }
  return `${RANKS[h % RANKS.length]} ${WORDS[(h >>> 8) % WORDS.length]} ${10 + ((h >>> 16) % 90)}`;
}

// Names the players choose: 3-16 Latin letters, digits, spaces and . _ ' - (Latin only, so look-alike letters from
// other alphabets cannot hide a word). Insults are checked on the joined name for long stems, and word by word for
// short ones, so that "Knight", "Ignazio", "Foti" or "Luca Zanetti" stay acceptable.
const NAME_CHARS = /^[\p{Script=Latin}\p{N}][\p{Script=Latin}\p{N} ._'-]{1,14}[\p{Script=Latin}\p{N}.]$/u;
const JOINED = ["porcodio", "diocane", "dioporco", "diobestia", "porcamadona", "madonaputana", "rotinculo", "inculat", "vafancul",
  "stronz", "putan", "zocol", "coglion", "ricchion", "ricion", "frocio", "fuck", "shit", "bitch", "whore", "faget", "faggot", "niger", "niga",
  "hitler", "porn", "lucabotani"];
const WORD_START = ["caz", "minchi", "merd", "fotut", "fotit", "cunt", "slut", "stupr", "nazist"];
const WORD_EXACT = ["troia", "troie", "negro", "negri", "nazi", "admin", "culo", "figa", "fica"];
const LEET = { 0: "o", 1: "i", 3: "e", 4: "a", 5: "s", 7: "t", 8: "b", "@": "a", $: "s" };
const flatten = (t) => t.toLowerCase().normalize("NFD").replace(/\p{M}/gu, "").replace(/[0134578@$]/g, (c) => LEET[c]).replace(/[^a-z]/g, "").replace(/(.)\1+/g, "$1");

/** The chosen name made tidy, or null when it is not acceptable. */
export function cleanName(raw) {
  if (typeof raw !== "string") return null;
  const name = raw.normalize("NFC").replace(/\s+/g, " ").trim();
  if (!NAME_CHARS.test(name)) return null;
  const joined = flatten(name);
  if (JOINED.some((w) => joined.includes(w))) return null;
  for (const word of name.split(/[ ._'-]+/).map(flatten).filter(Boolean))
    if (WORD_START.some((w) => word.startsWith(w)) || WORD_EXACT.includes(word)) return null;
  return name;
}

/** Levels beaten: a won run counts its level, a lost one the level before. */
function beaten(e) { return e.won ? e.level : e.level - 1; }
function better(a, b) { return beaten(a) !== beaten(b) ? beaten(a) > beaten(b) : a.score > b.score; }

/**
 * This install's entry after a War Bulletin run (parsed), given its current one: null when nothing changes.
 * A run that is not better keeps the old result but takes the run's name, when it brings a different one.
 */
export function nextEntry(current, run) {
  if (!run.bulletin || run.result === "abbandono") return null;
  const entry = { level: run.bulletin.level, won: run.result === "vittoria", score: run.score, hero: HERO.test(run.hero ?? "") ? run.hero : "", ...(run.name ? { name: run.name } : {}) };
  if (!current) return entry;
  if (better(entry, current)) return { ...entry, ...(!run.name && current.name ? { name: current.name } : {}) };
  if (run.name && run.name !== current.name) return { ...current, name: run.name };
  return null;
}

/** A new name on an entry ("" goes back to the made-up one). */
export function renamedEntry(current, name) {
  if (!current) return null;
  const { name: _old, ...rest } = current;
  return name ? { ...rest, name } : rest;
}

/** What the game shows, from the week's entries ({install, ...entry}): the top and the asking install's own place. */
export function boardView(entries, install) {
  const list = (Array.isArray(entries) ? entries : []).filter((e) => e && typeof e.level === "number").slice();
  list.sort((a, b) => (better(a, b) ? -1 : better(b, a) ? 1 : 0));
  const show = (e, i) => ({ rank: i + 1, name: e.name ?? playerName(e.install), level: e.level, won: !!e.won, score: e.score, ...(e.install === install ? { me: true } : {}) });
  const i = install ? list.findIndex((e) => e.install === install) : -1;
  return {
    ok: true, players: list.length, top: list.slice(0, BOARD_SIZE).map(show), ...(i >= 0 ? { me: show(list[i], i) } : {}),
    ...(install ? { defaultName: playerName(install) } : {}),
  };
}
