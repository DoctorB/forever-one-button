// trace.lucabottani.dev: collection point for Forever One Button logs.
//   GET  /            the page: paste the line from /fob share, send it
//   POST /api/share   the pasted line (text/plain) -> stored in KV, summary back
//   POST /api/regia/report   an error report sent by Regia (JSON) -> stored in KV
//   POST /api/babbodefense/run   an anonymous BabboDefense run report (JSON) -> stored in KV
//   POST /api/babbodefense/board {week, install, name?} -> the week's War Bulletin leaderboard (chosen or made-up names)
//   GET  /admin       the owner's list page (token in the #fragment, kept in localStorage)
//   GET  /admin/list  ?prefix=&cursor=   (Authorization: Bearer ADMIN_TOKEN)
//   GET  /admin/get   ?key=              (same)
// No IP address or other request data is stored: only the log and the
// header it carries (addon version, client build, class, level, locale).
import { decodeShare, parseText, summarize, storageKey, ShareError, MAX_PASTE_BYTES } from "./share.js";
import { page } from "./page.js";
import { adminPage } from "./admin-page.js";
import { FAVICON } from "./favicon.js";
import { parseReport, reportMeta, reportKey, ReportError, MAX_REPORT_BYTES } from "./regia.js";
import { parseRun, runMeta, runKey, RunError, MAX_RUN_BYTES, nextEntry, renamedEntry, boardView, boardPrefix, boardEntryKey, validInstall, WEEK, cleanName } from "./babbodefense.js";

const BOARD_KEEP_SECONDS = 60 * 24 * 3600;   // a week's leaderboard is kept two months

// Logs are deleted by KV itself after this long (privacy notice: 180 days).
const KEEP_SECONDS = 180 * 24 * 3600;   // not exported: a Worker module may export only its handler

const SECURITY_HEADERS = {
  "Content-Security-Policy": "default-src 'none'; script-src 'self' 'unsafe-inline'; style-src 'unsafe-inline'; connect-src 'self'; img-src 'self' data:; base-uri 'none'; form-action 'self'; frame-ancestors 'none'",
  "X-Content-Type-Options": "nosniff",
  "Referrer-Policy": "no-referrer",
  "Strict-Transport-Security": "max-age=31536000",
};

function json(body, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json; charset=utf-8", "Cache-Control": "no-store", ...SECURITY_HEADERS },
  });
}

function html(body) {
  return new Response(body, {
    headers: { "Content-Type": "text/html; charset=utf-8", "Cache-Control": "public, max-age=300", ...SECURITY_HEADERS },
  });
}

function sameSecret(given, expected) {
  if (typeof given !== "string" || typeof expected !== "string" || expected.length < 32) return false;
  const a = new TextEncoder().encode(given);
  const b = new TextEncoder().encode(expected);
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a[i] ^ b[i];
  return diff === 0;
}

async function readLimited(request, limit) {
  const declared = Number(request.headers.get("Content-Length") ?? "0");
  if (declared > limit) throw new ShareError("too_large", "The pasted text is larger than the site accepts.");
  const reader = request.body?.getReader();
  if (!reader) return "";
  const chunks = [];
  let total = 0;
  for (;;) {
    const { done, value } = await reader.read();
    if (done) break;
    total += value.length;
    if (total > limit) {
      await reader.cancel();
      throw new ShareError("too_large", "The pasted text is larger than the site accepts.");
    }
    chunks.push(value);
  }
  return new TextDecoder().decode(await new Blob(chunks).arrayBuffer());
}

async function share(request, env) {
  if (env.LIMITER) {
    // The address is only the rate-limit key, held by Cloudflare for the
    // window; it is not written anywhere.
    const { success } = await env.LIMITER.limit({ key: request.headers.get("CF-Connecting-IP") ?? "unknown" });
    if (!success) return json({ ok: false, code: "rate", message: "Too many logs in a short time: wait a minute and try again." }, 429);
  }
  try {
    const paste = await readLimited(request, MAX_PASTE_BYTES + 1024);
    const decoded = await decodeShare(paste);
    const { header, entries } = parseText(decoded.text);
    const summary = summarize(entries);
    const id = crypto.randomUUID();
    const key = storageKey(new Date(), id);
    await env.SHARES.put(key, decoded.text, {
      expirationTtl: KEEP_SECONDS,
      metadata: {
        addon: header.addon ?? "", build: header.build ?? "", class: header.class ?? "",
        level: header.level ?? "", locale: header.locale ?? "", entries: String(entries.length),
        compressed: decoded.compressed ? "1" : "0",
      },
    });
    return json({ ok: true, id, header, summary: { ...summary, first: undefined, last: undefined } });
  } catch (error) {
    if (error instanceof ShareError) {
      return json({ ok: false, code: error.code, message: error.message }, error.code === "too_large" ? 413 : 400);
    }
    console.error("share failed", error);
    return json({ ok: false, code: "server", message: "The site could not store the log. Try again later." }, 500);
  }
}

// Regia error reports: sent by Regia itself (not by a browser), only with the
// user's consent. Same rate limit, retention and no-IP rule as the shares.
async function regiaReport(request, env) {
  if (env.LIMITER) {
    const { success } = await env.LIMITER.limit({ key: request.headers.get("CF-Connecting-IP") ?? "unknown" });
    if (!success) return json({ ok: false, code: "rate" }, 429);
  }
  try {
    const raw = await readLimited(request, MAX_REPORT_BYTES);
    const report = parseReport(raw);
    const id = crypto.randomUUID();
    await env.SHARES.put(reportKey(new Date(), id), JSON.stringify(report), { expirationTtl: KEEP_SECONDS, metadata: reportMeta(report) });
    return json({ ok: true, id });
  } catch (error) {
    if (error instanceof ReportError) return json({ ok: false, code: error.code, message: error.message }, 400);
    if (error instanceof ShareError) return json({ ok: false, code: error.code }, 413);
    console.error("regia report failed", error);
    return json({ ok: false, code: "server" }, 500);
  }
}

// BabboDefense run reports: sent by the game at the end of a run (the player can turn them off in the settings).
// Same rate limit, retention and no-IP rule as the other reports.
async function babboRun(request, env) {
  if (env.LIMITER) {
    const { success } = await env.LIMITER.limit({ key: request.headers.get("CF-Connecting-IP") ?? "unknown" });
    if (!success) return json({ ok: false, code: "rate" }, 429);
  }
  try {
    const raw = await readLimited(request, MAX_RUN_BYTES);
    const run = parseRun(raw);
    const id = crypto.randomUUID();
    await env.SHARES.put(runKey(new Date(), id), JSON.stringify(run), { expirationTtl: KEEP_SECONDS, metadata: runMeta(run) });
    if (run.bulletin) {
      // The weekly leaderboard: this install's entry changes when the run beats its best (or brings a new name).
      const key = boardEntryKey(run.bulletin.week, run.install);
      const current = (await env.SHARES.getWithMetadata(key)).metadata;
      const entry = nextEntry(current, run);
      if (entry) await env.SHARES.put(key, "", { expirationTtl: BOARD_KEEP_SECONDS, metadata: entry });
      const view = boardView(await readBoard(env, run.bulletin.week, run.install, entry), run.install);
      return json({ ok: true, id, ...(view.me ? { rank: view.me.rank, players: view.players } : {}) });
    }
    return json({ ok: true, id });
  } catch (error) {
    if (error instanceof RunError) return json({ ok: false, code: error.code, message: error.message }, 400);
    if (error instanceof ShareError) return json({ ok: false, code: error.code }, 413);
    console.error("babbodefense run failed", error);
    return json({ ok: false, code: "server" }, 500);
  }
}

// The week's entries, with this install's newest entry in place of a listing that may still be a minute old.
async function readBoard(env, week, install, fresh) {
  const entries = [];
  let cursor;
  do {
    const listed = await env.SHARES.list({ prefix: boardPrefix(week), cursor, limit: 1000 });
    for (const k of listed.keys) if (k.metadata) entries.push({ install: k.name.slice(boardPrefix(week).length), ...k.metadata });
    cursor = listed.list_complete ? undefined : listed.cursor;
  } while (cursor && entries.length < 5000);
  if (fresh) {
    const i = entries.findIndex((e) => e.install === install);
    if (i >= 0) entries[i] = { install, ...fresh }; else entries.push({ install, ...fresh });
  }
  return entries;
}

// The War Bulletin leaderboard of a week, asked by the game (POST so the install id stays out of URLs and logs).
// With a name it also renames the player's entry ("" goes back to the made-up name).
async function babboBoard(request, env) {
  try {
    const raw = await readLimited(request, 1024);
    const j = JSON.parse(raw);
    const week = typeof j?.week === "string" ? j.week : "";
    if (!WEEK.test(week)) return json({ ok: false, code: "field" }, 400);
    const install = validInstall(j.install) ? j.install : "";
    let fresh;
    if (j.name !== undefined) {
      const name = j.name === "" ? "" : cleanName(j.name);
      if (name === null || !install) return json({ ok: false, code: "name" }, 400);
      if (env.LIMITER) {
        // Own bucket: renaming never uses up the run reports' allowance.
        const { success } = await env.LIMITER.limit({ key: "name:" + (request.headers.get("CF-Connecting-IP") ?? "unknown") });
        if (!success) return json({ ok: false, code: "rate" }, 429);
      }
      const key = boardEntryKey(week, install);
      fresh = renamedEntry((await env.SHARES.getWithMetadata(key)).metadata, name);
      if (fresh) await env.SHARES.put(key, "", { expirationTtl: BOARD_KEEP_SECONDS, metadata: fresh });
    }
    return json(boardView(await readBoard(env, week, install, fresh), install));
  } catch (error) {
    if (error instanceof SyntaxError) return json({ ok: false, code: "json" }, 400);
    if (error instanceof ShareError) return json({ ok: false, code: error.code }, 413);
    console.error("babbodefense board failed", error);
    return json({ ok: false, code: "server" }, 500);
  }
}

async function admin(request, env, url) {
  const auth = request.headers.get("Authorization") ?? "";
  if (!sameSecret(auth.replace(/^Bearer /, ""), env.ADMIN_TOKEN)) return json({ ok: false }, 404);
  if (url.pathname === "/admin/list") {
    const listed = await env.SHARES.list({
      prefix: url.searchParams.get("prefix") ?? "fob/",
      cursor: url.searchParams.get("cursor") ?? undefined,
      limit: 1000,
    });
    return json({
      ok: true,
      objects: listed.keys.map((k) => ({ key: k.name, expiration: k.expiration, meta: k.metadata })),
      cursor: listed.list_complete ? null : listed.cursor,
    });
  }
  if (url.pathname === "/admin/get") {
    const text = await env.SHARES.get(url.searchParams.get("key") ?? "");
    if (text === null) return json({ ok: false }, 404);
    return new Response(text, { headers: { "Content-Type": "text/plain; charset=utf-8", "Cache-Control": "no-store" } });
  }
  return json({ ok: false }, 404);
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (url.pathname === "/" && (request.method === "GET" || request.method === "HEAD")) return html(page());
    if (url.pathname === "/api/share") {
      if (request.method !== "POST") return json({ ok: false, code: "method" }, 405);
      return share(request, env);
    }
    if (url.pathname === "/api/regia/report") {
      if (request.method !== "POST") return json({ ok: false, code: "method" }, 405);
      return regiaReport(request, env);
    }
    if (url.pathname === "/api/babbodefense/run") {
      if (request.method !== "POST") return json({ ok: false, code: "method" }, 405);
      return babboRun(request, env);
    }
    if (url.pathname === "/api/babbodefense/board") {
      if (request.method !== "POST") return json({ ok: false, code: "method" }, 405);
      return babboBoard(request, env);
    }
    if (url.pathname === "/favicon.svg" && (request.method === "GET" || request.method === "HEAD")) {
      return new Response(FAVICON, { headers: { "Content-Type": "image/svg+xml", "Cache-Control": "public, max-age=86400", ...SECURITY_HEADERS } });
    }
    if (url.pathname === "/admin" && request.method === "GET") {
      const response = html(adminPage());
      response.headers.set("Cache-Control", "no-store");
      return response;
    }
    if (url.pathname.startsWith("/admin/") && request.method === "GET") return admin(request, env, url);
    return json({ ok: false, code: "not_found" }, 404);
  },
};
