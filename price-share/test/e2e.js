// End-to-end: start the server, upload two people's files, check the merged file.
// usage: node test/e2e.js <colin.lua> <friend.lua> <outdir>
'use strict';
const fs = require('fs'), path = require('path'), os = require('os'), assert = require('assert');
const { execFileSync } = require('child_process');
const [colinFile, friendFile, outDir] = process.argv.slice(2);
process.env.DATA_DIR = fs.mkdtempSync(path.join(os.tmpdir(), 'pricedata-'));
process.env.ADMIN_TOKEN = 'test-admin';
const { server, guessPool } = require('../server');

(async () => {
  await new Promise((r) => server.listen(0, r));
  const base = `http://127.0.0.1:${server.address().port}`;
  const post = (p, body, headers = {}) => fetch(base + p, { method: 'POST', body, headers });

  assert.deepStrictEqual(guessPool('Forever PvP Horde'), { ruleset: 'pvp', faction: 'horde' });
  assert.deepStrictEqual(guessPool('Forever RP-PvP Alliance'), { ruleset: 'rp-pvp', faction: 'alliance' });
  assert.deepStrictEqual(guessPool('Forever'), { ruleset: '', faction: '' });

  const colin = fs.readFileSync(colinFile), friend = fs.readFileSync(friendFile);
  let r = await post('/api/inspect', colin);
  let j = await r.json();
  assert.strictEqual(r.status, 200, JSON.stringify(j));
  assert.strictEqual(j.realms.length, 2);
  const pvp = j.realms.find((x) => x.key === 'Forever PvP Horde');
  assert.strictEqual(pvp.items, 2); assert.strictEqual(pvp.newestDay, 2520);
  console.log('ok   inspect', JSON.stringify(j.realms.map((x) => [x.key, x.items, x.guess])));

  r = await post('/api/inspect', Buffer.from('not a lua file {{{'));
  assert.strictEqual(r.status, 400); console.log('ok   junk rejected:', (await r.json()).error);

  // friend shares first
  const map = encodeURIComponent(JSON.stringify({ 'Forever PvP Horde': 'pvp-horde' }));
  r = await post(`/api/merge?map=${map}&share=1`, friend);
  assert.strictEqual(r.status, 200);
  const friendId = r.headers.get('x-contributor'); assert(friendId);
  console.log('ok   friend shared as', friendId.slice(0, 8));

  // colin shares and downloads
  const map2 = encodeURIComponent(JSON.stringify({ 'Forever PvP Horde': 'pvp-horde', 'Forever PvE Alliance': 'pve-alliance' }));
  r = await post(`/api/merge?map=${map2}&share=1`, colin);
  assert.strictEqual(r.status, 200);
  console.log('ok   summary', decodeURIComponent(r.headers.get('x-merge-summary')));
  const out = Buffer.from(await r.arrayBuffer());
  fs.writeFileSync(path.join(outDir, 'merged.lua'), out);

  // download without sharing doesn't add a contributor
  r = await post(`/api/merge?map=${map}&share=0`, colin);
  assert.strictEqual(r.status, 200); assert(!r.headers.get('x-contributor'));
  j = await (await fetch(base + '/api/stats')).json();
  assert.strictEqual(j.pools['pvp-horde'].contributors, 2);
  assert.strictEqual(j.pools['pvp-horde'].items, 3);
  assert.strictEqual(j.pools['pve-alliance'].contributors, 1);
  assert.strictEqual(j.pools['pvp-alliance'].contributors, 0);
  console.log('ok   stats', JSON.stringify(j.pools['pvp-horde']));

  r = await post(`/api/merge?map=${encodeURIComponent('{"Forever PvP Horde":"bogus"}')}&share=1`, colin);
  assert.strictEqual(r.status, 400); console.log('ok   bad pool rejected');

  // admin
  r = await fetch(base + '/api/admin/contributors'); assert.strictEqual(r.status, 403);
  r = await post(`/api/admin/remove?pool=pvp-horde&id=${friendId}`, '', { Authorization: 'Bearer test-admin' });
  assert.strictEqual(r.status, 200);
  j = await (await fetch(base + '/api/stats')).json();
  assert.strictEqual(j.pools['pvp-horde'].contributors, 1);
  assert.strictEqual(j.pools['pvp-horde'].items, 2, 'friend-only item gone after removal');
  console.log('ok   admin remove rebuilds the pool');

  r = await fetch(base + '/'); assert.strictEqual(r.status, 200); assert((await r.text()).includes('Shared AH prices'));
  server.close();
  console.log('E2E PASSED');
})().catch((e) => { console.error(e); process.exit(1); });
