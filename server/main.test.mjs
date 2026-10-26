import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { serverConfig, createConfiguredServer } from './main.mjs';

const base = { SIGN_ANALYSIS_GATEWAY_TOKEN: 'test-credential-that-is-long-enough' };

test('local configuration stays on loopback', () => {
  assert.deepEqual(serverConfig(base), { authToken: base.SIGN_ANALYSIS_GATEWAY_TOKEN, port: 8443, host: '127.0.0.1', tls: null });
});

test('production cannot start without TLS and server secret', () => {
  assert.throws(() => serverConfig({ ...base, NODE_ENV: 'production' }), /TLS/);
  assert.throws(() => serverConfig({ ...base, SIGN_ANALYSIS_HOST: '0.0.0.0' }), /loopback/);
  assert.throws(() => serverConfig({ ...base, SIGN_ANALYSIS_PORT: '0' }), /PORT/);
  assert.throws(() => serverConfig({ ...base, SIGN_ANALYSIS_TLS_CERT_PATH: 'cert.pem' }), /TLS/);
  assert.throws(() => serverConfig({ ...base, SIGN_ANALYSIS_GATEWAY_TOKEN: 'short' }), /TOKEN/);
});

test('runtime injects the AI adapter when its server secret exists', () => {
  const requests = [];
  const server = createConfiguredServer({ ...base, AI_PROVIDER_API_KEY: 'provider-secret' }, {
    fetchImpl: async (url, options) => { requests.push({ url, options }); return { ok: false, status: 429 }; }
  });
  assert.ok(server);
  assert.equal(requests.length, 0); // No provider call before a validated HTTP request.
});

test('configured HTTP server returns an image analysis through the injected provider', async () => {
  const answer = { found: true, korean: '금연구역', businessName: '', categoryID: 'safety', alternatives: [],
    uncertain: false, uncertaintyReason: '', localized: {
      en: { meaning: 'No smoking area', context: 'Do not smoke here.', placeType: '', evidence: '' },
      ja: { meaning: '禁煙エリア', context: 'ここでは喫煙できません。', placeType: '', evidence: '' }
    } };
  let calls = 0;
  const fetchImpl = async (_url, options) => {
    calls += 1;
    const payload = JSON.parse(options.body);
    assert.equal(payload.store, false);
    assert.match(payload.input[0].content[1].image_url, /^data:image\/jpeg;base64,/);
    const value = calls === 1 ? answer : { visibleName: '금연구역', otherVisibleText: [],
      categoryID: 'safety', categoryEvidence: '금연구역', uncertain: false,
      multipleStorefronts: false, targetAmbiguous: false };
    return { ok: true, json: async () => ({ status: 'completed', output: [{ content: [{ type: 'output_text', text: JSON.stringify(value) }] }] }) };
  };
  const server = createConfiguredServer({ ...base, AI_PROVIDER_API_KEY: 'provider-secret' }, { fetchImpl });
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  try {
    const form = new FormData();
    form.set('requestId', '9ca9eaae-7a80-4c31-a6c8-d1c223a4bb6b');
    form.set('targetLanguages', '["en","ja"]');
    form.set('image', new Blob([readFileSync(new URL('../assets/signs/nosmoking-v2.jpg', import.meta.url))], { type: 'image/jpeg' }), 'sign.jpg');
    const response = await fetch(`http://127.0.0.1:${server.address().port}/v1/sign-analyses`, {
      method: 'POST', headers: { authorization: `Bearer ${base.SIGN_ANALYSIS_GATEWAY_TOKEN}` }, body: form
    });
    assert.equal(response.status, 200);
    const body = await response.json();
    assert.equal(body.korean, '금연구역');
    assert.equal(body.localized.ja.meaning, '禁煙エリア');
    assert.equal(calls, 2);
  } finally { await new Promise(resolve => server.close(resolve)); }
});
