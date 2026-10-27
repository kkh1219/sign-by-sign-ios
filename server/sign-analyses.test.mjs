import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { createSignAnalysisServer } from './sign-analyses.mjs';
import { AnalysisError } from './vision-analyzer.mjs';

const token = 'test-only-gateway-token';
const id = '9ca9eaae-7a80-4c31-a6c8-d1c223a4bb6b';
const jpeg = new Blob([readFileSync(new URL('../assets/signs/restroom.jpg', import.meta.url))], { type: 'image/jpeg' });
const result = {
  found: true, korean: '포장 가능', businessName: '', categoryID: 'cafe', alternatives: [], uncertain: false,
  uncertaintyReason: '', localized: {
    en: { meaning: 'Takeaway available', context: 'You can take your order with you.', placeType: '', evidence: '' },
    ja: { meaning: '持ち帰りできます', context: '注文した飲食物を持ち帰れます。', placeType: '', evidence: '' }
  }
};

async function withServer(options, fn) {
  const server = createSignAnalysisServer({ authToken: token, ...options });
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  try { await fn(`http://127.0.0.1:${server.address().port}`); }
  finally { await new Promise(resolve => server.close(resolve)); }
}

function form(overrides = {}) {
  const data = new FormData();
  data.set('requestId', overrides.requestId ?? id);
  data.set('targetLanguages', overrides.targetLanguages ?? JSON.stringify(['en', 'ja']));
  if (overrides.focusKorean !== undefined) data.set('focusKorean', overrides.focusKorean);
  if (overrides.visibleTexts !== undefined) data.set('visibleTexts', overrides.visibleTexts);
  data.set('image', overrides.image ?? jpeg, 'sign.jpg');
  return data;
}

async function post(base, body = form(), headers = {}) {
  return fetch(`${base}/v1/sign-analyses`, {
    method: 'POST', headers: { authorization: `Bearer ${token}`, ...headers }, body
  });
}

test('contract: injected analyzer returns versioned matching ID and localized result', async () => {
  await withServer({ analyzer: { analyze: async () => result } }, async base => {
    const response = await post(base);
    assert.equal(response.status, 200);
    assert.equal(response.headers.get('cache-control'), 'no-store');
    assert.deepEqual(await response.json(), { schemaVersion: 1, requestId: id, ...result });
  });
});

test('contract: medical storefront category reaches the iPhone unchanged', async () => {
  const medical = { ...result, korean: '약국', categoryID: 'medical',
    localized: {
      en: { meaning: 'Pharmacy', context: 'Buy medicine here.', placeType: 'Pharmacy', evidence: '약국 is printed on the sign.' },
      ja: { meaning: '薬局', context: '薬を買えます。', placeType: '薬局', evidence: '看板に薬局と書かれています。' }
    } };
  await withServer({ analyzer: { analyze: async () => medical } }, async base => {
    const response = await post(base);
    assert.equal(response.status, 200);
    assert.equal((await response.json()).categoryID, 'medical');
  });
});

test('validated on-device text candidates reach the visual verifier without being logged', async () => {
  const logs = [];
  await withServer({ logger: line => logs.push(line), analyzer: { analyze: async input => {
    assert.deepEqual(input.visibleTexts, ['HANJUNGSUN', '韓貞仙']);
    return result;
  } } }, async base => {
    const response = await post(base, form({ visibleTexts: JSON.stringify(['HANJUNGSUN', '韓貞仙']) }));
    assert.equal(response.status, 200);
  });
  assert.doesNotMatch(logs.join('\n'), /HANJUNGSUN|韓貞仙/);
});

test('oversized or malformed on-device text candidates are rejected', async () => {
  await withServer({ analyzer: { analyze: async () => result } }, async base => {
    for (const visibleTexts of ['not json', JSON.stringify(['x'.repeat(81)]),
      JSON.stringify(['one', 'two', 'three', 'four', 'five', 'six'])]) {
      const response = await post(base, form({ visibleTexts }));
      assert.equal(response.status, 400);
    }
  });
});

test('no analyzer fails closed with stable error code', async () => {
  await withServer({}, async base => {
    const response = await post(base);
    assert.equal(response.status, 503);
    assert.deepEqual(await response.json(), { schemaVersion: 1, requestId: id, error: { code: 'analysis_unavailable', message: 'Analysis is temporarily unavailable.' } });
  });
});

test('unauthorized requests are rejected before analyzer is reached', async () => {
  let calls = 0;
  await withServer({ analyzer: { analyze: async () => { calls++; return result; } } }, async base => {
    const response = await post(base, form(), { authorization: 'Bearer wrong' });
    assert.equal(response.status, 401);
    assert.equal((await response.json()).error.code, 'unauthorized');
    assert.equal(calls, 0);
  });
});

test('rate limit rejects excess requests before analyzer is reached', async () => {
  let calls = 0;
  await withServer({ rateLimit: 1, analyzer: { analyze: async () => { calls++; return result; } } }, async base => {
    assert.equal((await post(base)).status, 200);
    const response = await post(base);
    assert.equal(response.status, 429);
    assert.equal(response.headers.get('retry-after'), '60');
    assert.equal((await response.json()).error.code, 'rate_limited');
    assert.equal(calls, 1);
  });
});

test('oversized and mislabeled images are rejected', async () => {
  await withServer({ maxImageBytes: 16, analyzer: { analyze: async () => result } }, async base => {
    const big = new Blob([new Uint8Array(17).fill(1)], { type: 'image/jpeg' });
    assert.equal((await post(base, form({ image: big }))).status, 413);
    const png = new Blob([Uint8Array.from([0x89, 0x50, 0x4e, 0x47])], { type: 'image/jpeg' });
    const response = await post(base, form({ image: png }));
    assert.equal(response.status, 415);
    assert.equal((await response.json()).error.code, 'unsupported_image');
  });
});

test('malformed multipart fields and request IDs are rejected', async () => {
  await withServer({ analyzer: { analyze: async () => result } }, async base => {
    const badId = await post(base, form({ requestId: 'not-a-uuid' }));
    assert.equal((await badId.json()).error.code, 'invalid_request');
    const duplicate = form(); duplicate.append('requestId', id);
    const badFields = await post(base, duplicate);
    assert.equal((await badFields.json()).error.code, 'invalid_request');
    const text = await post(base, 'not multipart', { 'content-type': 'text/plain' });
    assert.equal(text.status, 415);
  });
});

test('invalid analyzer output is not sent to the app', async () => {
  await withServer({ analyzer: { analyze: async () => ({ ...result, localized: { en: result.localized.en } }) } }, async base => {
    const response = await post(base);
    assert.equal(response.status, 502);
    assert.equal((await response.json()).error.code, 'invalid_analysis');
  });
});

test('analyzer cannot override the contract envelope or add private fields', async () => {
  const tampered = { ...result, schemaVersion: 99, requestId: 'wrong', secret: 'private response text' };
  await withServer({ analyzer: { analyze: async () => tampered } }, async base => {
    const response = await post(base);
    assert.equal(response.status, 200);
    assert.deepEqual(await response.json(), { schemaVersion: 1, requestId: id, ...result });
  });
});

test('fake JPEG wrapper without a frame is rejected', async () => {
  const fake = new Blob([Uint8Array.from([0xff, 0xd8, 0xff, 0xe0, 0, 4, 1, 2, 0xff, 0xd9])], { type: 'image/jpeg' });
  await withServer({ analyzer: { analyze: async () => result } }, async base => {
    const response = await post(base, form({ image: fake }));
    assert.equal(response.status, 415);
    assert.equal((await response.json()).error.code, 'unsupported_image');
  });
});

test('operational logs exclude photograph and personal text', async () => {
  const logs = [];
  await withServer({ logger: line => logs.push(line), analyzer: { analyze: async () => { throw new Error('private photo and 민감한 간판'); } } }, async base => {
    const response = await post(base, form({ focusKorean: '민감한 간판' }));
    assert.equal(response.status, 502);
  });
  const joined = logs.join('\n');
  assert.ok(joined.includes(id));
  assert.ok(!joined.includes('민감한'));
  assert.ok(!joined.includes('private photo'));
});

test('provider throttling and timeout use stable retryable error codes', async () => {
  for (const [providerCode, status, publicCode] of [
    ['provider_rate_limited', 429, 'analysis_rate_limited'],
    ['provider_timeout', 504, 'analysis_timeout']
  ]) {
    await withServer({ analyzer: { analyze: async () => { throw new AnalysisError(providerCode); } } }, async base => {
      const response = await post(base);
      assert.equal(response.status, status);
      assert.equal((await response.json()).error.code, publicCode);
    });
  }
});

test('malformed provider analysis retains invalid_analysis code', async () => {
  await withServer({ analyzer: { analyze: async () => { throw new AnalysisError('invalid_analysis'); } } }, async base => {
    const response = await post(base);
    assert.equal(response.status, 502);
    assert.equal((await response.json()).error.code, 'invalid_analysis');
  });
});
