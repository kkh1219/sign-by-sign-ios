import { TypecastClient } from '@neosapience/typecast-js';
import { readFile, writeFile, mkdir, rename, stat } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

const projectRoot = join(dirname(fileURLToPath(import.meta.url)), '..');
const outputDir = join(projectRoot, 'assets', 'audio', 'typecast');
const htmlPath = join(projectRoot, 'design.html');
const model = 'ssfm-v30';
const voiceName = '은경';
const signs = [
  ['exit', '출구'],
  ['takeout', '포장 가능'],
  ['pharmacy', '약국'],
  ['noentry', '출입 금지'],
  ['sale', '할인'],
  ['checkin', '체크인'],
  ['transfer', '환승'],
  ['open', '영업중'],
  ['restroom', '화장실'],
  ['slippery', '미끄럼 주의'],
  ['checkout', '계산대'],
  ['frontdesk', '프런트'],
  ['moneyexchange', '환전'],
  ['hanbokrental', '한복 대여'],
  ['ticket', '매표소'],
  ['traditionaltea', '전통차'],
  ['noodles', '칼국수'],
  ['fishmarket', '어시장'],
  ['beach', '해수욕장'],
  ['busstop', '버스 정류장'],
];

const key = process.env.TYPECAST_API_KEY?.trim();
if (!key) {
  console.error('TYPECAST_API_KEY is not set. Set it in this shell; do not put it in HTML or commit it.');
  process.exit(1);
}

const client = new TypecastClient({
  apiKey: key,
  // The user came from the API page and explicitly requested this attribution.
  source: 'api-page',
  generatedBy: 'codex',
});

const voices = await client.getVoicesV3({ model });
const exactMatches = voices.filter(voice => {
  const name = voice.voice_name?.kor;
  return typeof name === 'string' && name.trim() === voiceName;
});
const selected = process.env.TYPECAST_VOICE_ID
  ? voices.find(voice => voice.voice_id === process.env.TYPECAST_VOICE_ID)
  : exactMatches.length === 1 ? exactMatches[0] : null;

if (!selected) {
  const possible = voices.filter(voice =>
    typeof voice.voice_name?.kor === 'string' && voice.voice_name.kor.includes(voiceName)
  );
  console.error(`Could not uniquely resolve '${voiceName}' for ${model}. Matching voices:`);
  for (const voice of possible) console.error(`- ${voice.voice_name.kor}: ${voice.voice_id}`);
  console.error('If the intended voice is listed, rerun with TYPECAST_VOICE_ID set to its ID.');
  process.exit(1);
}

const html = await readFile(htmlPath, 'utf8');
for (const [id, korean] of signs) {
  if (!html.includes(`id:'${id}'`) || !html.includes(`ko:'${korean}'`)) {
    throw new Error(`Prototype card ${id} / ${korean} does not match the generation manifest.`);
  }
}

await mkdir(outputDir, { recursive: true });
const voiceMarker = join(outputDir, 'voice-id.txt');
try {
  const previousVoiceId = (await readFile(voiceMarker, 'utf8')).trim();
  if (previousVoiceId && previousVoiceId !== selected.voice_id) {
    throw new Error(`Existing clips were made with ${previousVoiceId}; move them before changing voices.`);
  }
} catch (error) {
  if (error.code !== 'ENOENT') throw error;
  await writeFile(voiceMarker, `${selected.voice_id}\n`);
}
console.log(`Generating ${signs.length} Korean clips with ${selected.voice_name.kor} (${selected.voice_id}).`);
for (const [id, korean] of signs) {
  const destination = join(outputDir, `${id}.mp3`);
  try {
    if ((await stat(destination)).size > 0) {
      console.log(`Already present: ${id}.mp3`);
      continue;
    }
  } catch { /* Generate this clip. */ }

  let audio;
  try {
    audio = await client.textToSpeech({
      text: korean,
      model,
      voice_id: selected.voice_id,
      language: 'kor',
      output: { audio_format: 'mp3' },
    });
  } catch (error) {
    if (error.statusCode === 403 && error.response?.error_code === 'UNUSUAL_ACTIVITY_DETECTED') {
      console.error('Typecast blocked synthesis: 403 UNUSUAL_ACTIVITY_DETECTED. Resolve the API account restriction before retrying.');
      process.exit(1);
    }
    throw error;
  }
  const bytes = Buffer.from(audio.audioData);
  if (bytes.length < 100) throw new Error(`Empty or invalid audio for ${id}.`);
  const temporary = `${destination}.part`;
  await writeFile(temporary, bytes);
  await rename(temporary, destination);
  console.log(`Saved: ${id}.mp3 (${bytes.length} bytes)`);
}

const updated = html.replace('const TYPECAST_AUDIO_READY = false;', 'const TYPECAST_AUDIO_READY = true;');
if (updated === html && !html.includes('const TYPECAST_AUDIO_READY = true;')) {
  throw new Error('Could not find the Typecast audio switch in design.html.');
}
if (updated !== html) await writeFile(htmlPath, updated);
console.log('All clips are local; design.html now uses Typecast audio.');
