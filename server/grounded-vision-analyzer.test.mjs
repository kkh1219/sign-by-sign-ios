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
const response = value => ({ status: 'completed', output: [{ content: [{ type: 'output_text', text: JSON.stringify({ multipleStorefronts: false, targetAmbiguous: false, ...value }) }] }] });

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

test('printed pharmacy sign keeps a medical result after independent visual verification', async () => {
  const original = answer('은혜약국', 'medical', 'Pharmacy', '은혜약국');
  const analyzer = createGroundedVisionAnalyzer({
    baseAnalyzer: { analyze: async () => original },
    client: { createResponse: async payload => {
      assert.match(payload.instructions, /약국.*medical/i);
      return response({ visibleName: '은혜약국', otherVisibleText: [],
        categoryID: 'medical', categoryEvidence: '약국', uncertain: false });
    } }, model: 'test-model'
  });
  assert.deepEqual(await analyzer.analyze({ ...input, visibleTexts: ['은혜약국'] }), original);
});

test('printed drugstore with retail products is shopping even if first pass mistakes a cross for pharmacy', async () => {
  const analyzer = createGroundedVisionAnalyzer({
    baseAnalyzer: { analyze: async () => answer('드럭스토어', 'medical', 'Pharmacy') },
    client: { createResponse: async () => response({ visibleName: '드럭스토어',
      otherVisibleText: ['스킨케어', '메이크업', '건강기능식품'], categoryID: 'shopping',
      categoryEvidence: '스킨케어, 메이크업, 건강기능식품', uncertain: false }) }, model: 'test-model'
  });
  const result = await analyzer.analyze(input);
  assert.equal(result.categoryID, 'shopping');
  assert.equal(result.uncertain, false);
  assert.equal(result.localized.en.placeType, 'Drugstore');
  assert.equal(result.localized.ja.placeType, 'ドラッグストア');
  assert.doesNotMatch(JSON.stringify(result.localized), /Pharmacy|薬局/);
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

test('printed no-smoking instruction remains safety even when verifier focuses on the park', async () => {
  const original = answer('금연공원', 'safety', '');
  const analyzer = createGroundedVisionAnalyzer({
    baseAnalyzer: { analyze: async () => original },
    client: { createResponse: async () => response({ visibleName: '금연공원',
      otherVisibleText: ['NO SMOKING', '이 공원은 금연구역입니다.'],
      categoryID: 'sights', categoryEvidence: '금연공원', uncertain: false }) }, model: 'test-model'
  });
  const result = await analyzer.analyze(input);
  assert.equal(result.categoryID, 'safety');
  assert.equal(result.uncertain, false);
});

test('long secondary notice does not invalidate an otherwise readable sign', async () => {
  const original = answer('금연구역', 'safety', '');
  const analyzer = createGroundedVisionAnalyzer({
    baseAnalyzer: { analyze: async () => original },
    client: { createResponse: async () => response({ visibleName: '성남시',
      otherVisibleText: ['금연구역', 'No Smoking Area', '이 공원은 간접흡연의 피해로부터 시민의 건강을 보호하기 위하여 금연구역으로 지정되었습니다. 위반 시 과태료가 부과됩니다.'],
      categoryID: 'sights', categoryEvidence: '성남시', uncertain: false }) }, model: 'test-model'
  });
  assert.equal((await analyzer.analyze(input)).categoryID, 'safety');
});

test('two separate storefronts require a single-storefront retake', async () => {
  const analyzer = createGroundedVisionAnalyzer({
    baseAnalyzer: { analyze: async () => answer('편의점', 'shopping', 'Convenience store') },
    client: { createResponse: async () => response({ visibleName: 'CU',
      otherVisibleText: ['GS25', '편의점'], multipleStorefronts: true, targetAmbiguous: true,
      categoryID: 'shopping', categoryEvidence: 'CU and GS25 signs', uncertain: false }) }, model: 'test-model'
  });
  const result = await analyzer.analyze(input);
  assert.equal(result.found, false);
  assert.equal(result.categoryID, 'unknown');
  assert.equal(result.uncertain, true);
  assert.equal(result.uncertaintyReason, 'multiple_storefronts');
});

test('disagreeing visual reads without corroborating OCR ask for a clearer photo', async () => {
  const analyzer = createGroundedVisionAnalyzer({
    baseAnalyzer: { analyze: async () => answer('방망국', 'restaurant', 'Restaurant') },
    client: { createResponse: async () => response({ visibleName: '방구',
      otherVisibleText: ['참숯구이'], categoryID: 'restaurant',
      categoryEvidence: '참숯구이', uncertain: false }) }, model: 'test-model'
  });
  const result = await analyzer.analyze({ ...input, visibleTexts: ['방'] });
  assert.equal(result.found, false);
  assert.equal(result.korean, '');
});

test('a clearly printed numeric shop name can be shown cautiously when the first pass found no Hangul', async () => {
  const empty = { found: false, korean: '', businessName: '', categoryID: 'unknown',
    alternatives: [], uncertain: true, uncertaintyReason: 'No legible sign found.',
    localized: { en: { meaning: '', context: '', placeType: '', evidence: '' },
      ja: { meaning: '', context: '', placeType: '', evidence: '' } } };
  const analyzer = createGroundedVisionAnalyzer({
    baseAnalyzer: { analyze: async () => empty },
    client: { createResponse: async () => response({ visibleName: '200°',
      otherVisibleText: [], categoryID: 'unknown', categoryEvidence: '', uncertain: true }) },
    model: 'test-model'
  });
  const result = await analyzer.analyze(input);
  assert.equal(result.found, true);
  assert.equal(result.korean, '200°');
  assert.equal(result.categoryID, 'unknown');
  assert.equal(result.uncertain, true);
});

test('a genuinely unreadable photo stays a retake result without a provider error', async () => {
  const empty = { found: false, korean: '', businessName: '', categoryID: 'unknown',
    alternatives: [], uncertain: true, uncertaintyReason: 'No legible sign found.',
    localized: { en: { meaning: '', context: '', placeType: '', evidence: '' },
      ja: { meaning: '', context: '', placeType: '', evidence: '' } } };
  const analyzer = createGroundedVisionAnalyzer({
    baseAnalyzer: { analyze: async () => empty },
    client: { createResponse: async () => response({ visibleName: '',
      otherVisibleText: [], categoryID: 'unknown', categoryEvidence: '', uncertain: true }) },
    model: 'test-model'
  });
  assert.deepEqual(await analyzer.analyze(input), empty);
});

test('a printed beauty-salon sign has a supported service category', async () => {
  const original = answer('태양 미용실', 'safety', 'Beauty salon');
  const analyzer = createGroundedVisionAnalyzer({
    baseAnalyzer: { analyze: async () => original },
    client: { createResponse: async () => response({ visibleName: '태양 미용실',
      otherVisibleText: [], categoryID: 'unknown', categoryEvidence: '', uncertain: true }) },
    model: 'test-model'
  });
  const result = await analyzer.analyze(input);
  assert.equal(result.categoryID, 'amenities');
  assert.equal(result.uncertain, false);
  assert.match(result.localized.en.placeType, /salon/i);
});

test('small neighboring signs do not override a clear primary salon storefront', async () => {
  const original = answer('태양 미용실', 'amenities', 'Hair salon');
  const analyzer = createGroundedVisionAnalyzer({
    baseAnalyzer: { analyze: async () => original },
    client: { createResponse: async () => response({ visibleName: '태양 미용실',
      otherVisibleText: ['공간 ENG'], multipleStorefronts: true, targetAmbiguous: false,
      categoryID: 'amenities', categoryEvidence: '미용실', uncertain: false }) },
    model: 'test-model'
  });
  const result = await analyzer.analyze(input);
  assert.equal(result.categoryID, 'amenities');
  assert.equal(result.found, true);
});

test('two convenience-store brands require retake even when the verifier picks one entrance', async () => {
  const analyzer = createGroundedVisionAnalyzer({
    baseAnalyzer: { analyze: async () => answer('편의점', 'shopping', 'Convenience store', '') },
    client: { createResponse: async () => response({ visibleName: 'CU',
      otherVisibleText: ['편의점'], multipleStorefronts: true, targetAmbiguous: false,
      categoryID: 'shopping', categoryEvidence: 'CU', uncertain: false }) },
    model: 'test-model'
  });
  const result = await analyzer.analyze({ ...input, visibleTexts: ['GS25', '편의점'] });
  assert.equal(result.found, false);
  assert.equal(result.uncertaintyReason, 'multiple_storefronts');
});

test('a pharmacy and hair salon in one photo require retake despite one chosen sign', async () => {
  const analyzer = createGroundedVisionAnalyzer({
    baseAnalyzer: { analyze: async () => answer('케이 앤 케이 헤어샵', 'amenities', 'Hair salon') },
    client: { createResponse: async () => response({ visibleName: '케이 앤 케이 헤어샵',
      otherVisibleText: ['K&K HAIR', '약국', 'CU'], multipleStorefronts: true,
      targetAmbiguous: false, categoryID: 'amenities', categoryEvidence: '헤어샵', uncertain: false }) },
    model: 'test-model'
  });
  const result = await analyzer.analyze({ ...input, visibleTexts: ['통증의학과', '이비인후과', '약국'] });
  assert.equal(result.found, false);
  assert.equal(result.uncertaintyReason, 'multiple_storefronts');
});

test('restaurant descriptor stays evidence while the main printed brand becomes the name', async () => {
  const analyzer = createGroundedVisionAnalyzer({
    baseAnalyzer: { analyze: async () => answer('마라탕 마라상궈 전문점', 'restaurant', 'Restaurant') },
    client: { createResponse: async () => response({ visibleName: '마라공방',
      otherVisibleText: ['마라탕 마라상궈 전문점', '미술학원'], multipleStorefronts: true,
      targetAmbiguous: false, categoryID: 'restaurant',
      categoryEvidence: '마라탕 마라상궈 전문점', uncertain: false }) },
    model: 'test-model'
  });
  const result = await analyzer.analyze({ ...input, visibleTexts: ['바라', '공방', '마라탕 마라상궈 전문점', '미술학원'] });
  assert.equal(result.found, true);
  assert.equal(result.korean, '마라공방');
  assert.equal(result.businessName, '마라공방');
  assert.equal(result.localized.en.placeType, 'Malatang restaurant');
});

test('several hotel names in one street photo require retake', async () => {
  const analyzer = createGroundedVisionAnalyzer({
    baseAnalyzer: { analyze: async () => answer("HOTEL L'ARIA", 'stay', 'Hotel') },
    client: { createResponse: async () => response({ visibleName: "HOTEL L'ARIA",
      otherVisibleText: ['SAMBO MOTEL', '삼보모텔', 'E·GOT'], multipleStorefronts: true,
      targetAmbiguous: false, categoryID: 'stay', categoryEvidence: "HOTEL L'ARIA",
      uncertain: false }) }, model: 'test-model'
  });
  assert.equal((await analyzer.analyze(input)).uncertaintyReason, 'multiple_storefronts');
});

test('tea and separate street-food signs in an alley require retake', async () => {
  const analyzer = createGroundedVisionAnalyzer({
    baseAnalyzer: { analyze: async () => answer('양꼬치', 'restaurant', 'Restaurant') },
    client: { createResponse: async () => response({ visibleName: '양꼬치',
      otherVisibleText: ['떡볶이'], multipleStorefronts: true, targetAmbiguous: false,
      categoryID: 'restaurant', categoryEvidence: '양꼬치', uncertain: false }) },
    model: 'test-model'
  });
  assert.equal((await analyzer.analyze({ ...input, visibleTexts: ['TEA THREE LOBOS', '떡볶이'] })).found, false);
});

test('a hair and massage storefront in one street photo require retake', async () => {
  const analyzer = createGroundedVisionAnalyzer({
    baseAnalyzer: { analyze: async () => answer('안경 매장', 'shopping', 'Optician') },
    client: { createResponse: async () => response({ visibleName: '안경 매장',
      otherVisibleText: ['파리안경'], multipleStorefronts: true, targetAmbiguous: false,
      categoryID: 'unknown', categoryEvidence: '', uncertain: true }) },
    model: 'test-model'
  });
  assert.equal((await analyzer.analyze({ ...input, visibleTexts: ['laml 헤어', '안마지압원'] })).found, false);
});
