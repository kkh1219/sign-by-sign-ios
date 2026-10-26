import { readFile, stat } from 'node:fs/promises';
import { createOllamaResponseClient } from '../server/ollama-client.mjs';
import { createVisionAnalyzer } from '../server/vision-analyzer.mjs';
import { createGroundedVisionAnalyzer } from '../server/grounded-vision-analyzer.mjs';

const [manifestPath, imageRoot, ocrPath] = process.argv.slice(2);
if (!manifestPath || !imageRoot || !ocrPath) {
  throw new Error('Usage: node qa/run-live-photo-validation.mjs CASES.json IMAGE_ROOT OCR.json');
}
const cases = JSON.parse(await readFile(manifestPath, 'utf8'));
const hints = JSON.parse(await readFile(ocrPath, 'utf8'));
const model = process.env.SIGN_ANALYSIS_LOCAL_MODEL || 'qwen3-vl:4b-instruct';
const client = createOllamaResponseClient();
const analyzer = createGroundedVisionAnalyzer({
  baseAnalyzer: createVisionAnalyzer({ client, model }), client, model
});

for (const [index, item] of cases.entries()) {
  const path = `${imageRoot}/${item.id}.jpg`;
  const bytes = await stat(path);
  if (bytes.size > 6_000_000) throw new Error(`Oversize test image: ${item.id}`);
  const started = Date.now();
  const input = { requestId: crypto.randomUUID(), image: await readFile(path),
    targetLanguages: ['en', 'ja'], focusKorean: '', visibleTexts: hints[item.id] || [] };
  try {
    const result = await analyzer.analyze(input);
    process.stdout.write(JSON.stringify({ index: index + 1, id: item.id,
      kind: item.kind, expected: item.expected, expectedName: item.name,
      found: result.found, korean: result.korean, businessName: result.businessName,
      categoryID: result.categoryID, uncertain: result.uncertain,
      placeTypeEN: result.localized?.en?.placeType,
      contextEN: result.localized?.en?.context,
      evidenceEN: result.localized?.en?.evidence,
      placeTypeJA: result.localized?.ja?.placeType,
      ocr: input.visibleTexts, durationMs: Date.now() - started }) + '\n');
  } catch (error) {
    process.stdout.write(JSON.stringify({ index: index + 1, id: item.id,
      kind: item.kind, expected: item.expected, expectedName: item.name,
      error: error?.code || error?.message || String(error),
      ocr: input.visibleTexts, durationMs: Date.now() - started }) + '\n');
  }
}
