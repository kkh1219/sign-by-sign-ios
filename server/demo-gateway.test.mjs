import test from 'node:test';
import assert from 'node:assert/strict';
import { createDemoGateway } from './demo-gateway.mjs';

const demoToken = 'a'.repeat(64);

test('demo gateway rejects missing token before reading or forwarding a photo', async () => {
  let forwards = 0;
  const server = createDemoGateway({ demoToken, backendToken: 'backend-only', backendPort: 1234,
    fetchImpl: async () => { forwards++; throw new Error('unexpected'); } });
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  try {
    const base = `http://127.0.0.1:${server.address().port}/v1/sign-analyses`;
    assert.equal((await fetch(base, { method: 'POST', body: 'photo' })).status, 401);
    assert.equal((await fetch(`${base}?demo=wrong`, { method: 'POST', body: 'photo' })).status, 401);
    assert.equal(forwards, 0);
  } finally { await new Promise(resolve => server.close(resolve)); }
});

test('demo gateway forwards only an authorized body using the private backend credential', async () => {
  let forwarded;
  const server = createDemoGateway({ demoToken, backendToken: 'backend-only', backendPort: 1234,
    fetchImpl: async (url, options) => {
      forwarded = { url, options };
      return { status: 200, arrayBuffer: async () => Buffer.from('{"ok":true}') };
    } });
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  try {
    const response = await fetch(`http://127.0.0.1:${server.address().port}/v1/sign-analyses?demo=${demoToken}`, {
      method: 'POST', headers: { 'content-type': 'image/jpeg' }, body: 'photo'
    });
    assert.equal(response.status, 200);
    assert.deepEqual(await response.json(), { ok: true });
    assert.equal(forwarded.url, 'http://127.0.0.1:1234/v1/sign-analyses');
    assert.equal(forwarded.options.headers.authorization, 'Bearer backend-only');
    assert.equal(forwarded.options.body.toString(), 'photo');
  } finally { await new Promise(resolve => server.close(resolve)); }
});

test('private device gateway rejects a different LAN client before forwarding', async () => {
  let forwards = 0;
  const server = createDemoGateway({ demoToken, backendToken: 'backend-only', backendPort: 1234,
    allowedClientIP: '172.20.10.1',
    fetchImpl: async () => { forwards++; throw new Error('unexpected'); } });
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  try {
    const response = await fetch(`http://127.0.0.1:${server.address().port}/v1/sign-analyses?demo=${demoToken}`,
      { method: 'POST', body: 'photo' });
    assert.equal(response.status, 403);
    assert.equal(forwards, 0);
  } finally { await new Promise(resolve => server.close(resolve)); }
});

test('private device gateway accepts only its named client with the temporary token', async () => {
  let forwards = 0;
  const server = createDemoGateway({ demoToken, backendToken: 'backend-only', backendPort: 1234,
    allowedClientIP: '127.0.0.1',
    fetchImpl: async () => {
      forwards++;
      return { status: 200, arrayBuffer: async () => Buffer.from('{}') };
    } });
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  try {
    const base = `http://127.0.0.1:${server.address().port}/v1/sign-analyses`;
    assert.equal((await fetch(`${base}?demo=${demoToken}`, { method: 'POST', body: 'photo' })).status, 200);
    assert.equal((await fetch(base, { method: 'POST', body: 'photo' })).status, 401);
    assert.equal(forwards, 1);
  } finally { await new Promise(resolve => server.close(resolve)); }
});

test('private device gateway serves only the bundled test photo to its named client', async () => {
  const sample = Buffer.from([0xff, 0xd8, 0xff, 0xd9]);
  const server = createDemoGateway({ demoToken, backendToken: 'backend-only', backendPort: 1234,
    allowedClientIP: '127.0.0.1', samplePhoto: sample });
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  try {
    const base = `http://127.0.0.1:${server.address().port}`;
    const image = await fetch(`${base}/demo-sample.jpg`);
    assert.equal(image.status, 200);
    assert.equal(image.headers.get('content-type'), 'image/jpeg');
    assert.deepEqual(Buffer.from(await image.arrayBuffer()), sample);
    assert.equal((await fetch(`${base}/other.jpg`)).status, 404);
  } finally { await new Promise(resolve => server.close(resolve)); }
});
