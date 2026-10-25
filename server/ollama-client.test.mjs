import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { createOllamaResponseClient } from './ollama-client.mjs';
import { createVisionAnalyzer } from './vision-analyzer.mjs';

test('local Ollama receives a photo and strict schema without a paid API credential', async () => {
  let sent;
  const expected = { found: true, korean: '금연구역', businessName: '', categoryID: 'safety', alternatives: [],
    uncertain: false, uncertaintyReason: '', localized: {
      en: { meaning: 'No smoking area', context: 'Do not smoke here.', placeType: '', evidence: '' },
      ja: { meaning: '禁煙エリア', context: 'ここでは喫煙できません。', placeType: '', evidence: '' }
    } };
  const client = createOllamaResponseClient({ fetchImpl: async (url, options) => {
    sent = { url, options, body: JSON.parse(options.body) };
    return { ok: true, json: async () => ({ done: true, message: { content: JSON.stringify(expected) } }) };
  } });
  const analyzer = createVisionAnalyzer({ client, model: 'qwen3-vl:4b-instruct' });
  const result = await analyzer.analyze({ image: readFileSync(new URL('../assets/signs/nosmoking-v2.jpg', import.meta.url)), targetLanguages: ['en', 'ja'] });
  assert.deepEqual(result, expected);
  assert.equal(sent.url.hostname, '127.0.0.1');
  assert.equal(sent.body.model, 'qwen3-vl:4b-instruct');
  assert.equal(sent.body.messages[1].images.length, 1);
  assert.equal(sent.body.format.properties.localized.required.length, 2);
  assert.equal(sent.body.stream, false);
  assert.equal(sent.options.headers.Authorization, undefined);
});

test('Ollama client rejects non-local endpoints and incomplete replies', async () => {
  assert.throws(() => createOllamaResponseClient({ endpoint: 'https://example.com/api/chat' }), /loopback/);
  const client = createOllamaResponseClient({ fetchImpl: async () => ({ ok: true, json: async () => ({ done: false }) }) });
  await assert.rejects(() => client.createResponse({
    input: [{ content: [{ type: 'input_text', text: 'Sign' }, { type: 'input_image', image_url: 'data:image/jpeg;base64,/9j/' }] }],
    text: { format: { schema: { type: 'object' } } }
  }), error => error.code === 'invalid_analysis');
});
