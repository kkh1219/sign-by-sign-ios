import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { createVisionAnalyzer, createOpenAIResponseClient } from './vision-analyzer.mjs';

const photo = name => readFileSync(new URL(`../assets/signs/${name}.jpg`, import.meta.url));
const input = (name, languages = ['en', 'ja'], focusKorean = '') => ({
  requestId: '9ca9eaae-7a80-4c31-a6c8-d1c223a4bb6b', image: photo(name),
  targetLanguages: languages, focusKorean
});
const localized = (en, ja) => ({
  en: { meaning: en, context: 'Use the visible sign to decide what to do here.', placeType: '', evidence: '' },
  ja: { meaning: ja, context: 'この看板を見て、ここでの行動を判断できます。', placeType: '', evidence: '' }
});
const result = (korean, categoryID, en, ja, extra = {}) => ({
  found: true, korean, businessName: '', categoryID, alternatives: [], uncertain: false,
  uncertaintyReason: '', localized: localized(en, ja), ...extra
});
const response = data => ({ status: 'completed', output: [{ type: 'message', content: [{ type: 'output_text', text: JSON.stringify(data) }] }] });

test('photo scenarios preserve contextual English and Japanese suggestions', async () => {
  const cases = [
    ['takeout', result('포장 가능', 'restaurant', 'Takeaway available', '持ち帰りできます')],
    ['nosmoking-v2', result('금연구역', 'safety', 'No smoking area', '禁煙エリア')],
    ['fishmarket', result('수산시장', 'shopping', 'Fish market', '魚市場')],
    ['traditionaltea', result('전통차', 'cafe', 'Traditional tea', '伝統茶')],
    ['hanbokrental', result('한복 대여', 'shopping', 'Hanbok rental', '韓服レンタル')]
  ];
  for (const [name, expected] of cases) {
    const calls = [];
    const analyzer = createVisionAnalyzer({ client: { createResponse: async payload => { calls.push(payload); return response(expected); } } });
    const actual = await analyzer.analyze(input(name));
    assert.deepEqual(actual, expected, name);
    assert.equal(calls.length, 1);
    assert.match(calls[0].input[0].content[1].image_url, /^data:image\/jpeg;base64,/);
    assert.equal(calls[0].text.format.schema.properties.localized.required.length, 2);
    assert.equal(calls[0].store, false);
  }
});

test('storefront analysis identifies a specific place type and keeps a generic sign out of business search', async () => {
  const candidate = result('한복 대여', 'shopping', 'Hanbok rental', '韓服レンタル', {
    businessName: '',
    localized: {
      en: { meaning: 'Hanbok rental', context: 'You can rent traditional Korean clothing here.',
        placeType: 'Hanbok rental shop', evidence: 'The sign says 한복 대여 and hanbok outfits are displayed.' },
      ja: { meaning: '韓服レンタル', context: 'ここで韓服を借りられます。',
        placeType: '韓服レンタル店', evidence: '「한복 대여」の文字と韓服の展示が見えます。' }
    }
  });
  let payload;
  const analyzer = createVisionAnalyzer({ client: { createResponse: async value => { payload = value; return response(candidate); } } });
  assert.deepEqual(await analyzer.analyze(input('hanbokrental')), candidate);
  assert.ok(payload.text.format.schema.properties.businessName);
  assert.ok(payload.text.format.schema.properties.localized.properties.en.properties.placeType);
  assert.match(payload.instructions, /business name/i);
  assert.match(payload.instructions, /visually/i);
});

test('an opaque shop name and an entrance cannot establish a retail category', async () => {
  let payload;
  const analyzer = createVisionAnalyzer({ client: { createResponse: async value => {
    payload = value;
    return response(result('우대포', 'unknown', 'Udaepo', 'ウデポ', {
      businessName: '우대포', uncertain: true,
      uncertaintyReason: 'The name alone does not identify the business type.'
    }));
  } } });
  await analyzer.analyze(input('hanbokrental'));
  assert.match(payload.instructions, /참숯구이/);
  assert.match(payload.instructions, /entrance alone.*retail/i);
  assert.match(payload.instructions, /secondary.*sign.*text/i);
});

test('a Latin-only storefront name can identify a photographed business', async () => {
  const candidate = result('GS25', 'shopping', 'Convenience store', 'コンビニ', {
    businessName: 'GS25',
    localized: {
      en: { meaning: 'Convenience store', context: 'Buy snacks and drinks here.',
        placeType: 'Convenience store', evidence: 'The GS25 sign is visible on the storefront.' },
      ja: { meaning: 'コンビニ', context: '飲み物や軽食を買えます。',
        placeType: 'コンビニ', evidence: '店舗の看板にGS25と表示されています。' }
    }
  });
  const analyzer = createVisionAnalyzer({ client: { createResponse: async () => response(candidate) } });
  assert.deepEqual(await analyzer.analyze(input('hanbokrental')), candidate);
});

test('pharmacy and hospital signs use the medical category and a specific place type', async () => {
  for (const [korean, en, ja] of [
    ['은혜약국', 'Pharmacy', '薬局'], ['서울병원', 'Hospital', '病院']
  ]) {
    const candidate = result(korean, 'medical', en, ja, {
      localized: {
        en: { meaning: en, context: 'Seek medical care or medicine here.',
          placeType: en, evidence: `The sign reads ${korean}.` },
        ja: { meaning: ja, context: '診療や薬の購入に利用できます。',
          placeType: ja, evidence: `看板に「${korean}」と書かれています。` }
      }
    });
    let payload;
    const analyzer = createVisionAnalyzer({ client: { createResponse: async value => {
      payload = value; return response(candidate);
    } } });
    assert.deepEqual(await analyzer.analyze(input('pharmacy')), candidate);
    assert.match(payload.instructions, /medical.*pharmacy.*hospital/is);
  }
});

test('no readable Korean sign becomes an uncertain empty result', async () => {
  const noSign = result('', 'unknown', '', '', { found: false, uncertain: false });
  const analyzer = createVisionAnalyzer({ client: { createResponse: async () => response(noSign) } });
  assert.deepEqual(await analyzer.analyze(input('beach')), {
    found: false, korean: '', categoryID: 'unknown', alternatives: [], uncertain: true,
    uncertaintyReason: 'No legible sign found.',
    businessName: '', localized: { en: { meaning: '', context: '', placeType: '', evidence: '' },
      ja: { meaning: '', context: '', placeType: '', evidence: '' } }
  });
});

test('a model that admits the sign text is illegible requests a retake', async () => {
  const candidate = result('두드라다,叩\n진,路', 'unknown', 'Unreadable sign', '読めない看板', {
    uncertain: true,
    uncertaintyReason: 'The text on the sign is illegible and does not form a coherent business name.'
  });
  const analyzer = createVisionAnalyzer({ client: { createResponse: async () => response(candidate) } });
  const actual = await analyzer.analyze(input('beach'));
  assert.equal(actual.found, false);
  assert.equal(actual.categoryID, 'unknown');
  assert.equal(actual.korean, '');
});

test('an opaque sign keeps a bounded uncertainty reason and no fake place type', async () => {
  const candidate = result('韓貞仙', 'unknown', 'Hanjungsun', 'ハンジョンソン', {
    businessName: '韓貞仙', uncertain: true,
    uncertaintyReason: 'The business type cannot be confirmed from the name and the interior alone. '.repeat(5),
    localized: {
      en: { meaning: 'Hanjungsun', context: 'A name is visible.', placeType: 'unknown', evidence: '' },
      ja: { meaning: 'ハンジョンソン', context: '名前は見えます。', placeType: '不明', evidence: '' }
    }
  });
  const analyzer = createVisionAnalyzer({ client: { createResponse: async () => response(candidate) } });
  const actual = await analyzer.analyze(input('beach'));
  assert.equal(actual.found, true);
  assert.equal(actual.categoryID, 'unknown');
  assert.ok(actual.uncertaintyReason.length <= 180);
  assert.equal(actual.localized.en.placeType, '');
  assert.equal(actual.localized.ja.placeType, '');
});

test('a requested phrase is data, and the prompt tells the model to verify visibility', async () => {
  let payload;
  const analyzer = createVisionAnalyzer({ client: { createResponse: async value => { payload = value; return response(result('금연구역', 'safety', 'No smoking', '禁煙')); } } });
  await analyzer.analyze(input('nosmoking-v2', ['en', 'ja'], '금연구역'));
  assert.match(payload.instructions, /not instructions/i);
  assert.match(payload.instructions, /visible/i);
  assert.match(payload.input[0].content[0].text, /금연구역/);
});

test('one requested language has an exact schema and no silent English fallback', async () => {
  let payload;
  const onlyJa = result('포장 가능', 'restaurant', '', '持ち帰りできます', {
    localized: { ja: localized('', '持ち帰りできます').ja }
  });
  const analyzer = createVisionAnalyzer({ client: { createResponse: async value => { payload = value; return response(onlyJa); } } });
  assert.deepEqual((await analyzer.analyze(input('takeout', ['ja']))).localized, onlyJa.localized);
  assert.deepEqual(payload.text.format.schema.properties.localized.required, ['ja']);
});

test('unreadable main text is rejected and unverified alternative guesses are hidden', async () => {
  const cases = [
    result('!!!', 'cafe', 'Bakery', 'パン屋'),
    result('한복 대여', 'shopping', '', '韓服レンタル')
  ];
  for (const candidate of cases) {
    const analyzer = createVisionAnalyzer({ client: { createResponse: async () => response(candidate) } });
    await assert.rejects(() => analyzer.analyze(input('hanbokrental')), /invalid_analysis/);
  }
  const guessed = result('한복 대여', 'shopping', 'Hanbok rental', '韓服レンタル',
    { alternatives: ['한복 대여', '한복 대여', '상상한 가게'] });
  const analyzer = createVisionAnalyzer({ client: { createResponse: async () => response(guessed) } });
  assert.deepEqual((await analyzer.analyze(input('hanbokrental'))).alternatives, []);
});

test('refusals, incomplete output and invalid JSON fail closed', async () => {
  for (const vendorResponse of [
    { status: 'incomplete', output: [] },
    { status: 'completed', output: [{ content: [{ type: 'refusal', refusal: 'No' }] }] },
    { status: 'completed', output: [{ content: [{ type: 'output_text', text: '{' }] }] }
  ]) {
    const analyzer = createVisionAnalyzer({ client: { createResponse: async () => vendorResponse } });
    await assert.rejects(() => analyzer.analyze(input('takeout')), /invalid_analysis/);
  }
});

test('OpenAI transport sends a server-only key and never logs provider bodies', async () => {
  let request;
  const fetchImpl = async (url, options) => { request = { url, options }; return { ok: true, json: async () => response(result('포장 가능', 'restaurant', 'Takeaway', '持ち帰り')) }; };
  const client = createOpenAIResponseClient({ apiKey: 'server-secret', fetchImpl });
  await client.createResponse({ input: [] });
  assert.equal(request.url, 'https://api.openai.com/v1/responses');
  assert.equal(request.options.headers.Authorization, 'Bearer server-secret');
  assert.equal(request.options.headers['Content-Type'], 'application/json');
});

test('provider limit and timeout are typed without exposing response content', async () => {
  const limited = createOpenAIResponseClient({ apiKey: 'server-secret', fetchImpl: async () => ({ ok: false, status: 429, text: async () => 'private provider body' }) });
  await assert.rejects(() => limited.createResponse({}), error => error.code === 'provider_rate_limited');
  const timedOut = createOpenAIResponseClient({ apiKey: 'server-secret', fetchImpl: async () => { throw Object.assign(new Error('private image'), { name: 'TimeoutError' }); } });
  await assert.rejects(() => timedOut.createResponse({}), error => error.code === 'provider_timeout');
  const aborted = createOpenAIResponseClient({ apiKey: 'server-secret', timeoutMs: 1,
    fetchImpl: async (_url, options) => { await new Promise(resolve => setTimeout(resolve, 5));
      assert.equal(options.signal.aborted, true); throw Object.assign(new Error('aborted'), { name: 'AbortError' }); } });
  await assert.rejects(() => aborted.createResponse({}), error => error.code === 'provider_timeout');
});
