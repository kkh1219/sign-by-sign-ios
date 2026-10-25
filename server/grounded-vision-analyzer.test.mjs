import test from 'node:test';
import assert from 'node:assert/strict';
import { createGroundedVisionAnalyzer } from './grounded-vision-analyzer.mjs';

const image = Buffer.from([0xff, 0xd8, 0xff, 0xd9]);
const input = { image, targetLanguages: ['en', 'ja'], focusKorean: '' };
const answer = (korean, categoryID, placeType, businessName = korean) => ({
  found: true, korean, businessName, categoryID, alternatives: [], uncertain: false,
  uncertaintyReason: '', localized: {
    en: { meaning: korean, context: 'A cafe is here.', placeType, evidence: 'Decorative jars suggest a cafe.' },
    ja: { meaning: korean, context: 'ここはカフェです。', placeType: 'カフェ', evidence: '壺が見えます。' }
  }
});
const response = value => ({ status: 'completed', output: [{ content: [{ type: 'output_text', text: JSON.stringify(value) }] }] });

test('printed Latin name wins over invented Hangul and unsupported cafe becomes unknown', async () => {
  const calls = [];
  const analyzer = createGroundedVisionAnalyzer({
    baseAnalyzer: { analyze: async () => answer('한정선', 'cafe', 'Cafe', 'HANJUNGSUN') },
    client: { createResponse: async payload => {
      calls.push(payload);
      return response({ visibleName: '韓貞仙', otherVisibleText: ['HANJUNGSUN'],
        categoryID: 'unknown', categoryEvidence: '', uncertain: true });
    } }, model: 'test-model'
  });
  const result = await analyzer.analyze({ ...input, visibleTexts: ['HANJUNGSUN'] });
  assert.equal(result.korean, 'HANJUNGSUN');
  assert.equal(result.businessName, 'HANJUNGSUN');
  assert.equal(result.categoryID, 'unknown');
  assert.equal(result.uncertain, true);
  assert.equal(result.localized.en.placeType, '');
  assert.equal(result.localized.ja.placeType, '');
  assert.doesNotMatch(JSON.stringify(result.localized), /cafe|カフェ/i);
  assert.equal(calls.length, 1);
  assert.equal(calls[0].model, 'test-model');
  assert.equal(calls[0].store, false);
  assert.match(calls[0].input[0].content[1].image_url, /^data:image\/jpeg;base64,/);
  assert.doesNotMatch(calls[0].input[0].content[0].text, /cafe/i);
});

test('uncertain visual evidence also removes unverified alternative readings', async () => {
  const speculative = { ...answer('한정선', 'cafe', 'Cafe'), alternatives: ['한정순'] };
  const analyzer = createGroundedVisionAnalyzer({
    baseAnalyzer: { analyze: async () => speculative },
    client: { createResponse: async () => response({ visibleName: '韓貞仙',
      otherVisibleText: ['HANJUNGSUN'], categoryID: 'unknown',
      categoryEvidence: '', uncertain: true }) }, model: 'test-model'
  });
  const result = await analyzer.analyze(input);
  assert.deepEqual(result.alternatives, []);
});

test('matching printed name and independently supported category keep specific result', async () => {
  const original = answer('우대포', 'restaurant', 'Charcoal grill restaurant');
  const analyzer = createGroundedVisionAnalyzer({
    baseAnalyzer: { analyze: async () => original },
    client: { createResponse: async () => response({ visibleName: '우대포',
      otherVisibleText: ['참숯구이'], categoryID: 'restaurant',
      categoryEvidence: '참숯구이', uncertain: false }) }, model: 'test-model'
  });
  assert.deepEqual(await analyzer.analyze({ ...input, visibleTexts: ['우대포', '참숯구이'] }), original);
});

test('disagreeing or ungrounded categories are withheld instead of silently replaced', async () => {
  const original = answer('GS25', 'shopping', 'Convenience store');
  for (const categoryID of ['restaurant', 'unknown']) {
    const analyzer = createGroundedVisionAnalyzer({
      baseAnalyzer: { analyze: async () => original },
      client: { createResponse: async () => response({ visibleName: 'GS25', otherVisibleText: [],
        categoryID, categoryEvidence: categoryID === 'unknown' ? '' : 'A menu is visible',
        uncertain: categoryID === 'unknown' }) }, model: 'test-model'
    });
    const result = await analyzer.analyze(input);
    assert.equal(result.categoryID, 'unknown');
    assert.equal(result.localized.en.placeType, '');
  }
});

test('independent OCR prevents two matching hallucinated Hangul names from being trusted', async () => {
  const analyzer = createGroundedVisionAnalyzer({
    baseAnalyzer: { analyze: async () => answer('한정선', 'cafe', 'Cafe') },
    client: { createResponse: async () => response({ visibleName: '한정선',
      otherVisibleText: [], categoryID: 'cafe', categoryEvidence: 'A cup is visible',
      uncertain: false }) }, model: 'test-model'
  });
  const result = await analyzer.analyze({ ...input, visibleTexts: ['HANJUNGSUN'] });
  assert.equal(result.korean, 'HANJUNGSUN');
  assert.equal(result.categoryID, 'unknown');
  assert.equal(result.uncertain, true);
});

test('malformed independent evidence fails closed', async () => {
  const analyzer = createGroundedVisionAnalyzer({
    baseAnalyzer: { analyze: async () => answer('우대포', 'restaurant', 'Restaurant') },
    client: { createResponse: async () => response({ visibleName: '', otherVisibleText: [],
      categoryID: 'cafe', categoryEvidence: '', uncertain: false }) }, model: 'test-model'
  });
  await assert.rejects(() => analyzer.analyze(input), error => error.code === 'invalid_analysis');
});
