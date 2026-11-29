// Reading, merging and writing Auctionator's price database.
//
// In Auctionator.lua, AUCTIONATOR_PRICE_DATABASE looks like:
//   { ["__dbversion"] = 8, ["<realm key>"] = <CBOR string or Lua table>, ... }
// Each realm holds items keyed by Auctionator's item key ("4306", "g:...", ...):
//   { m = last seen min price, s = last seen unix time,
//     h = { ["<day>"] = highest low price that day },
//     l = { ["<day>"] = lowest low price that day, only when lower than h },
//     a = { ["<day>"] = most seen for sale that day } }
// Days count from 2020-01-01 (Auctionator's SCAN_DAY_0).
'use strict';
const { parseSavedVariables, toLua } = require('./lua');
const cbor = require('./cbor');

const DB_NAME = 'AUCTIONATOR_PRICE_DATABASE';
const SUPPORTED_DB_VERSION = 8;
const KEEP_DAYS = 180; // drop history older than this many days before the newest day

function get(m, k) { return m instanceof Map ? m.get(k) : m ? m[k] : undefined; }

function dayMap(v) {
  const out = {};
  if (!v || typeof v !== 'object') return out;
  const entries = v instanceof Map ? v.entries() : Array.isArray(v) ? v.map((x, i) => [i + 1, x]) : Object.entries(v);
  for (const [k, n] of entries) {
    const day = Number(k);
    if (Number.isInteger(day) && day > 0 && day < 100000 && typeof n === 'number' && Number.isFinite(n) && n >= 0) {
      out[String(day)] = Math.round(n);
    }
  }
  return out;
}

function toItem(raw) {
  if (typeof raw === 'string') {
    try { raw = cbor.decode(Buffer.from(raw, 'latin1')); } catch { return null; }
  }
  if (!raw || typeof raw !== 'object') return null;
  const m = get(raw, 'm'), s = get(raw, 's');
  const item = { m: typeof m === 'number' ? Math.round(m) : 0, s: typeof s === 'number' ? Math.round(s) : 0,
    h: dayMap(get(raw, 'h')), l: dayMap(get(raw, 'l')), a: dayMap(get(raw, 'a')) };
  if (!item.m && Object.keys(item.h).length === 0) return null;
  return item;
}

// One realm's raw data (CBOR string or table) -> { itemKey: item }
function toRealm(raw) {
  if (typeof raw === 'string') raw = cbor.decode(Buffer.from(raw, 'latin1'));
  if (!(raw instanceof Map)) throw new Error('realm data is not a table');
  const items = {};
  for (const [k, v] of raw) {
    if (k === 'version' || k === '__dbversion') continue;
    const item = toItem(v);
    if (item) items[String(k)] = item;
  }
  return items;
}

// Reads a whole Auctionator.lua. Returns { parsed, db, realms: { key: { items, error? } } }
function readFile(buf) {
  let parsed;
  try { parsed = parseSavedVariables(buf, [DB_NAME]); }
  catch (e) { throw new Error("This doesn't look like a WoW saved-variables file (" + e.message + ')'); }
  const entry = parsed[DB_NAME];
  if (!entry || !(entry.value instanceof Map)) throw new Error('No Auctionator price data in this file. Upload Auctionator.lua from WTF\\Account\\<account>\\SavedVariables.');
  const db = entry.value;
  const version = db.get('__dbversion');
  if (version !== SUPPORTED_DB_VERSION) throw new Error(`Unsupported Auctionator database version ${version} (expected ${SUPPORTED_DB_VERSION}). Update Auctionator, log in once, and try again.`);
  const realms = {};
  for (const [key] of db.spans) {
    if (key === '__dbversion' || typeof key !== 'string') continue;
    try { realms[key] = { items: toRealm(db.get(key)) }; }
    catch (e) { realms[key] = { items: {}, error: e.message }; }
  }
  return { parsed, entry, db, realms };
}

function lowOf(item, day) { return item.l[day] ?? item.h[day]; }

function mergeItem(a, b) {
  if (!a) return b;
  if (!b) return a;
  const newer = (b.s || 0) > (a.s || 0) ? b : a;
  const out = { m: newer.m, s: newer.s, h: {}, l: {}, a: {} };
  const days = new Set([...Object.keys(a.h), ...Object.keys(b.h)]);
  for (const d of days) {
    const highs = [a.h[d], b.h[d]].filter((x) => x !== undefined);
    const lows = [lowOf(a, d), lowOf(b, d)].filter((x) => x !== undefined);
    const high = Math.max(...highs), low = Math.min(...lows);
    out.h[d] = high;
    if (low < high) out.l[d] = low;
    const av = [a.a[d], b.a[d]].filter((x) => x !== undefined);
    if (av.length) out.a[d] = Math.max(...av);
  }
  return out;
}

function prune(items) {
  let newest = 0;
  for (const it of Object.values(items)) for (const d of Object.keys(it.h)) newest = Math.max(newest, Number(d));
  const cutoff = newest - KEEP_DAYS;
  for (const it of Object.values(items)) {
    for (const f of ['h', 'l', 'a']) for (const d of Object.keys(it[f])) if (Number(d) <= cutoff) delete it[f][d];
  }
  return items;
}

// Merge any number of { itemKey: item } realms. Inputs are not modified.
function mergeRealms(...realms) {
  const out = {};
  for (const r of realms) {
    for (const [k, item] of Object.entries(r || {})) out[k] = mergeItem(out[k], item);
  }
  return prune(out);
}

function realmToLua(items) {
  const t = new Map([['version', 2]]);
  for (const [k, it] of Object.entries(items)) {
    const e = new Map([['m', it.m], ['s', it.s], ['h', it.h], ['l', it.l]]);
    if (Object.keys(it.a).length) e.set('a', it.a);
    t.set(k, e);
  }
  return toLua(t, '');
}

// Returns a copy of the original file bytes with the given realms replaced by
// plain Lua tables (Auctionator reads those as-is and re-packs them on logout).
// Everything else in the file is left byte for byte as it was.
function writeFile(buf, file, replacements) {
  const spans = file.db.spans;
  const edits = [];
  for (const [key, items] of Object.entries(replacements)) {
    const span = spans.get(key);
    if (!span) continue;
    edits.push([span[0], span[1], Buffer.from(realmToLua(items), 'latin1')]);
  }
  edits.sort((x, y) => x[0] - y[0]);
  const parts = [];
  let pos = 0;
  for (const [s, e, text] of edits) { parts.push(buf.subarray(pos, s), text); pos = e; }
  parts.push(buf.subarray(pos));
  return Buffer.concat(parts);
}

function newestDay(items) {
  let newest = 0;
  for (const it of Object.values(items)) for (const d of Object.keys(it.h)) newest = Math.max(newest, Number(d));
  return newest;
}

module.exports = { readFile, mergeRealms, writeFile, newestDay, toItem, KEEP_DAYS };
