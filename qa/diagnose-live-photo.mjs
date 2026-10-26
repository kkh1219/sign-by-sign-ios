import { readFile } from 'node:fs/promises';
import { createOllamaResponseClient } from '../server/ollama-client.mjs';
import { createVisionAnalyzer } from '../server/vision-analyzer.mjs';
import { createGroundedVisionAnalyzer } from '../server/grounded-vision-analyzer.mjs';

const id = process.argv[2];
if (!id || !/^[a-z0-9-]+$/.test(id)) throw new Error('Provide a safe case ID.');
const root = '/private/tmp/signbysign-final-photo-qa';
const hints = JSON.parse(await readFile(`${root}/ocr-hints.json`, 'utf8'));
const baseClient = createOllamaResponseClient({ fetchImpl: async (url, options) => {
  const budget = JSON.parse(options.body).options.num_predict;
  const response = await fetch(url, options);
  const body = await response.clone().json();
  const content = body.message?.content || '';
  process.stdout.write(JSON.stringify({ ollama: { budget, doneReason: body.done_reason,
    chars: content.length, tail: content.slice(-320) } }) + '\n');
  return response;
} });
let stage = 0;
const client = { async createResponse(payload) {
  stage += 1;
  const response = await baseClient.createResponse(payload);
  const raw = response.output?.[0]?.content?.[0]?.text;
  process.stdout.write(JSON.stringify({ stage, raw }) + '\n');
  return response;
} };
const model = process.env.SIGN_ANALYSIS_LOCAL_MODEL || 'qwen3-vl:4b-instruct';
const analyzer = createGroundedVisionAnalyzer({
  baseAnalyzer: createVisionAnalyzer({ client, model }), client, model
});
try {
  const result = await analyzer.analyze({ image: await readFile(`${root}/${id}.jpg`),
    targetLanguages: ['en', 'ja'], focusKorean: '', visibleTexts: hints[id] || [] });
  process.stdout.write(JSON.stringify({ result }) + '\n');
} catch (error) {
  process.stdout.write(JSON.stringify({ error: error.code || error.message }) + '\n');
}
