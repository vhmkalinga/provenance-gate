import { test, before, after } from 'node:test';
import assert from 'node:assert/strict';
import { createApp } from '../src/app.js';

let server;
let base;

before(async () => {
  server = createApp({ version: '1.2.3', commit: 'abc123' });
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  base = `http://127.0.0.1:${server.address().port}`;
});

after(() => new Promise((resolve) => server.close(resolve)));

test('root reports the build identity', async () => {
  const res = await fetch(base);
  assert.equal(res.status, 200);
  const body = await res.json();
  assert.equal(body.version, '1.2.3');
  assert.equal(body.commit, 'abc123');
});

test('health check', async () => {
  const res = await fetch(`${base}/healthz`);
  assert.deepEqual(await res.json(), { status: 'ok' });
});

test('unknown path returns 404', async () => {
  assert.equal((await fetch(`${base}/nope`)).status, 404);
});

test('writes are refused', async () => {
  assert.equal((await fetch(base, { method: 'POST' })).status, 405);
});

test('defaults apply when no build identity is given', async () => {
  const app = createApp();
  await new Promise((resolve) => app.listen(0, '127.0.0.1', resolve));
  const body = await (await fetch(`http://127.0.0.1:${app.address().port}`)).json();
  await new Promise((resolve) => app.close(resolve));
  assert.equal(body.version, 'dev');
  assert.equal(body.commit, 'unknown');
});
