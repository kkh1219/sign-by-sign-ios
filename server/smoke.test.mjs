import test from 'node:test';
import assert from 'node:assert/strict';
import { runBackendSmoke } from './smoke.mjs';

test('production smoke checks authentication, errors, and a localized analysis', async () => {
  const calls = [];
  const fetchImpl = async (_url, options) => {
    calls.push(options);
    if (calls.length === 1) return { status: 401 };
    if (calls.length === 2) return { status: 415 };
    return { status: 200, json: async () => ({ schemaVersion: 1,
      requestId: options.body.get('requestId'), found: true, korean: '화장실',
      localized: { en: { meaning: 'Restroom', context: 'Find a restroom here.' },
        ja: { meaning: 'トイレ', context: 'ここにトイレがあります。' } }
    }) };
  };
  await runBackendSmoke({ endpoint: 'https://backend.signbysign.app/v1/sign-analyses',
    token: 'test-only-gateway-token', image: Uint8Array.from([0xff, 0xd8, 0xff, 0xd9]), fetchImpl });
  assert.equal(calls.length, 3);
  assert.equal(calls[0].headers, undefined);
  assert.equal(calls[1].headers.authorization, 'Bearer test-only-gateway-token');
  assert.deepEqual(JSON.parse(calls[2].body.get('targetLanguages')), ['en', 'ja']);
  assert.ok(calls.every(call => call.signal && typeof call.signal.aborted === 'boolean'));
});

test('smoke refuses missing credentials and insecure endpoints', async () => {
  const fail = config => assert.rejects(() => runBackendSmoke({
    image: Uint8Array.from([1]), fetchImpl: async () => { throw new Error('must not send'); }, ...config
  }));
  await fail({ endpoint: 'http://backend.signbysign.app/v1/sign-analyses', token: 'secret' });
  await fail({ endpoint: 'https://backend.signbysign.app/v1/sign-analyses', token: '' });
});
