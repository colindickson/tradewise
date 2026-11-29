// Shared Auctionator prices: people upload Auctionator.lua, everyone's price
// history is merged per ruleset and faction, and each person downloads their own
// file with the merged prices put in.
//
//   node server.js            (Node 18+, no packages to install)
//   PORT=8080  DATA_DIR=./data  ADMIN_TOKEN=<secret>  MAX_UPLOAD_MB=64
'use strict';
const http = require('http');
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const A = require('./lib/auctionator');

const PORT = Number(process.env.PORT || 8080);
const DATA_DIR = path.resolve(process.env.DATA_DIR || path.join(__dirname, 'data'));
const ADMIN_TOKEN = process.env.ADMIN_TOKEN || '';
const MAX_UPLOAD = Number(process.env.MAX_UPLOAD_MB || 64) * 1024 * 1024;
const RULESETS = ['pve', 'pvp', 'rp', 'rp-pvp'];
const FACTIONS = ['alliance', 'horde'];
const POOLS = RULESETS.flatMap((r) => FACTIONS.map((f) => `${r}-${f}`));
const INDEX = path.join(__dirname, 'public', 'index.html');

fs.mkdirSync(DATA_DIR, { recursive: true });

// ---------- storage: one JSON file per contributor per pool, plus a merged cache ----------
const poolDir = (pool) => path.join(DATA_DIR, pool);
const mergedCache = new Map();

function readJSON(file) { try { return JSON.parse(fs.readFileSync(file, 'utf8')); } catch { return null; } }
function writeJSON(file, data) {
  fs.mkdirSync(path.dirname(file), { recursive: true });
  const tmp = file + '.' + process.pid + '.tmp';
  fs.writeFileSync(tmp, JSON.stringify(data));
  fs.renameSync(tmp, file);
}

function contributors(pool) {
  const dir = poolDir(pool);
  if (!fs.existsSync(dir)) return [];
  return fs.readdirSync(dir).filter((f) => /^c_[a-f0-9-]+\.json$/.test(f)).map((f) => f.slice(2, -5));
}

function merged(pool) {
  if (mergedCache.has(pool)) return mergedCache.get(pool);
  let m = readJSON(path.join(poolDir(pool), 'merged.json'));
  if (!m) {
    const realms = contributors(pool).map((id) => (readJSON(path.join(poolDir(pool), `c_${id}.json`)) || {}).items);
    m = { items: A.mergeRealms(...realms), updated: Date.now() };
    writeJSON(path.join(poolDir(pool), 'merged.json'), m);
  }
  mergedCache.set(pool, m);
  return m;
}

function saveContribution(pool, id, items) {
  writeJSON(path.join(poolDir(pool), `c_${id}.json`), { items, updated: Date.now() });
  // Fold into the merged data. A re-upload from the same person only ever adds
  // newer history, so folding in (rather than rebuilding) is correct.
  const m = merged(pool);
  const next = { items: A.mergeRealms(m.items, items), updated: Date.now() };
  writeJSON(path.join(poolDir(pool), 'merged.json'), next);
  mergedCache.set(pool, next);
}

function rebuild(pool) {
  mergedCache.delete(pool);
  try { fs.unlinkSync(path.join(poolDir(pool), 'merged.json')); } catch {}
  return merged(pool);
}

function poolStats() {
  const out = {};
  for (const pool of POOLS) {
    const people = contributors(pool).length;
    if (!people) { out[pool] = { contributors: 0, items: 0 }; continue; }
    const m = merged(pool);
    out[pool] = { contributors: people, items: Object.keys(m.items).length, newestDay: A.newestDay(m.items), updated: m.updated };
  }
  return out;
}

// ---------- helpers ----------
function guessPool(key) {
  const k = key.toLowerCase();
  let ruleset = '';
  if (/rp[\s_-]?pvp/.test(k)) ruleset = 'rp-pvp';
  else if (/pvp/.test(k)) ruleset = 'pvp';
  else if (/\brp\b|roleplay|role-play/.test(k)) ruleset = 'rp';
  else if (/pve|normal/.test(k)) ruleset = 'pve';
  const faction = /horde/.test(k) ? 'horde' : /alliance/.test(k) ? 'alliance' : '';
  return { ruleset, faction };
}

function readBody(req) {
  return new Promise((resolve, reject) => {
    const chunks = [];
    let size = 0;
    req.on('data', (c) => {
      size += c.length;
      if (size > MAX_UPLOAD) { reject(Object.assign(new Error('File too large'), { status: 413 })); req.destroy(); return; }
      chunks.push(c);
    });
    req.on('end', () => resolve(Buffer.concat(chunks)));
    req.on('error', reject);
  });
}

function send(res, status, body, headers = {}) {
  const isBuf = Buffer.isBuffer(body);
  const data = isBuf ? body : typeof body === 'string' ? body : JSON.stringify(body);
  res.writeHead(status, {
    'Content-Type': isBuf ? 'application/octet-stream' : typeof body === 'string' ? 'text/html; charset=utf-8' : 'application/json',
    'Cache-Control': 'no-store',
    'X-Content-Type-Options': 'nosniff',
    ...headers,
  });
  res.end(data);
}

const isAdmin = (req) => ADMIN_TOKEN && req.headers.authorization === `Bearer ${ADMIN_TOKEN}`;
const validId = (id) => typeof id === 'string' && /^[a-f0-9-]{16,64}$/.test(id);

// ---------- routes ----------
async function handle(req, res) {
  const url = new URL(req.url, 'http://x');
  const route = `${req.method} ${url.pathname}`;

  if (route === 'GET /' || route === 'GET /index.html') return send(res, 200, fs.readFileSync(INDEX, 'utf8'));
  if (route === 'GET /api/stats') return send(res, 200, { pools: poolStats(), rulesets: RULESETS, factions: FACTIONS, keepDays: A.KEEP_DAYS });

  // Look inside an uploaded file: which realms, how many items, a guess at the pool.
  if (route === 'POST /api/inspect') {
    const file = A.readFile(await readBody(req));
    const realms = Object.entries(file.realms).map(([key, r]) => ({
      key, items: Object.keys(r.items).length, newestDay: A.newestDay(r.items), error: r.error, guess: guessPool(key),
    }));
    return send(res, 200, { realms, pools: poolStats() });
  }

  // Share (optional) and get the file back with merged prices.
  // ?map={"<realm key>":"pve-horde",...}&share=1, header X-Contributor: <id>
  if (route === 'POST /api/merge') {
    let map;
    try { map = JSON.parse(url.searchParams.get('map') || '{}'); } catch { map = null; }
    if (!map || typeof map !== 'object') return send(res, 400, { error: 'Bad realm choices' });
    for (const pool of Object.values(map)) if (!POOLS.includes(pool)) return send(res, 400, { error: `Unknown ruleset/faction "${pool}"` });
    if (Object.keys(map).length === 0) return send(res, 400, { error: 'Pick a ruleset and faction for at least one realm' });
    const share = url.searchParams.get('share') === '1';
    let id = req.headers['x-contributor'];
    if (share && !validId(id)) id = crypto.randomUUID();

    const buf = await readBody(req);
    const file = A.readFile(buf);
    const replacements = {};
    const summary = [];
    for (const [key, pool] of Object.entries(map)) {
      const own = file.realms[key];
      if (!own || own.error) continue;
      if (share && Object.keys(own.items).length) saveContribution(pool, id, A.mergeRealms((readJSON(path.join(poolDir(pool), `c_${id}.json`)) || {}).items, own.items));
      const result = A.mergeRealms(own.items, merged(pool).items);
      replacements[key] = result;
      summary.push(`${key}=${pool}:${Object.keys(own.items).length}->${Object.keys(result).length}`);
    }
    if (!Object.keys(replacements).length) return send(res, 400, { error: 'None of the chosen realms had readable price data' });
    const out = A.writeFile(buf, file, replacements);
    console.log(new Date().toISOString(), 'merge', share ? `shared as ${id.slice(0, 8)}` : 'not shared', summary.join(' '));
    return send(res, 200, out, {
      'Content-Disposition': 'attachment; filename="Auctionator.lua"',
      'X-Merge-Summary': encodeURIComponent(summary.join(' ')),
      ...(share ? { 'X-Contributor': id } : {}),
    });
  }

  // Admin: list contributors, remove one (bad data), rebuild a pool.
  if (url.pathname.startsWith('/api/admin/')) {
    if (!isAdmin(req)) return send(res, 403, { error: 'Admin token required' });
    if (route === 'GET /api/admin/contributors') {
      const out = {};
      for (const pool of POOLS) out[pool] = contributors(pool).map((id) => {
        const st = fs.statSync(path.join(poolDir(pool), `c_${id}.json`));
        return { id, updated: st.mtime, bytes: st.size };
      });
      return send(res, 200, out);
    }
    if (route === 'POST /api/admin/remove') {
      const pool = url.searchParams.get('pool'), id = url.searchParams.get('id');
      if (!POOLS.includes(pool) || !validId(id)) return send(res, 400, { error: 'pool and id required' });
      try { fs.unlinkSync(path.join(poolDir(pool), `c_${id}.json`)); } catch { return send(res, 404, { error: 'not found' }); }
      rebuild(pool);
      return send(res, 200, { removed: id, pool });
    }
  }
  return send(res, 404, { error: 'Not found' });
}

const server = http.createServer((req, res) => {
  handle(req, res).catch((e) => {
    if (!res.headersSent) send(res, e.status || 400, { error: e.message });
  });
});

if (require.main === module) {
  server.listen(PORT, () => console.log(`Auctionator price share on http://localhost:${PORT} (data in ${DATA_DIR})`));
}
module.exports = { server, guessPool };
