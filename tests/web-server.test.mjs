import test from 'node:test';
import assert from 'node:assert/strict';
import { analyzeSign, makeServer } from '../scripts/web-server.mjs';

const image = 'data:image/jpeg;base64,/9j/2Q==';
test('vision request reads a photo and returns a sign suggestion', async () => {
  let request;
  const answer = { found: true, korean_text: '카페', english_meaning: 'Cafe', context_note: 'A cafe sign.', category: 'cafe', alternatives: ['커피'], uncertain: false, uncertainty_note: '' };
  const result = await analyzeSign(image, {
    apiKey: 'test-only',
    fetchImpl: async (url, options) => { request = { url, ...options }; return { ok: true, json: async () => ({ output: [{ content: [{ type: 'output_text', text: JSON.stringify(answer) }] }] }) }; }
  });
  assert.equal(request.url, 'https://api.openai.com/v1/responses');
  const body = JSON.parse(request.body);
  assert.equal(body.input[0].content[1].image_url, image);
  assert.equal(body.store, false);
  assert.deepEqual(result, { found: true, ko: '카페', en: 'Cafe', context: 'A cafe sign.', category: 'cafe', candidates: ['카페', '커피'], uncertain: false, uncertainty: '' });
});

test('missing key and unreadable signs have explicit outcomes', async () => {
  await assert.rejects(analyzeSign(image, { apiKey: '' }), /OPENAI_API_KEY/);
  const result = await analyzeSign(image, {
    apiKey: 'test-only',
    fetchImpl: async () => ({ ok: true, json: async () => ({ output: [{ content: [{ type: 'output_text', text: JSON.stringify({ found: false, korean_text: '', english_meaning: '', context_note: '', category: 'unknown', alternatives: [], uncertain: true, uncertainty_note: 'Blurred' }) }] }] }) })
  });
  assert.equal(result.found, false);
  assert.equal(result.en, '');
});

test('local endpoint rejects other origins and keeps the key off static pages', async () => {
  const server = makeServer({ apiKey: 'test-only' });
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  try {
    const base = `http://127.0.0.1:${server.address().port}`;
    const blocked = await fetch(`${base}/api/analyze-sign`, { method: 'POST', headers: { origin: 'https://elsewhere.example', 'content-type': 'application/json' }, body: JSON.stringify({ image }) });
    assert.equal(blocked.status, 403);
    const secret = await fetch(`${base}/.env`);
    assert.equal(secret.status, 404);
    const page = await fetch(`${base}/design.html`);
    assert.equal(page.status, 200);
    assert.match(await page.text(), /analyzeBrowserDraft/);
  } finally { server.close(); }
});
