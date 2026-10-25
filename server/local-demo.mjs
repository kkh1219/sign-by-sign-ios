import { randomBytes } from 'node:crypto';
import { writeFileSync, unlinkSync, readFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { isIP } from 'node:net';
import { createSignAnalysisServer } from './sign-analyses.mjs';
import { createVisionAnalyzer } from './vision-analyzer.mjs';
import { createGroundedVisionAnalyzer } from './grounded-vision-analyzer.mjs';
import { createOllamaResponseClient } from './ollama-client.mjs';
import { createDemoGateway } from './demo-gateway.mjs';

const model = process.env.SIGN_ANALYSIS_LOCAL_MODEL || 'qwen3-vl:4b-instruct';
const bindHost = process.env.SIGN_ANALYSIS_DEMO_HOST || '127.0.0.1';
const allowedClientIP = process.env.SIGN_ANALYSIS_ALLOWED_CLIENT || null;
const isPrivateIPv4 = address => {
  if (isIP(address) !== 4) return false;
  const [first, second] = address.split('.').map(Number);
  return first === 10 || (first === 172 && second >= 16 && second <= 31)
    || (first === 192 && second === 168) || (first === 169 && second === 254);
};
if (bindHost !== '127.0.0.1' && (!isPrivateIPv4(bindHost) || !isPrivateIPv4(allowedClientIP))) {
  throw new Error('A LAN demo requires a specific local bind IP and a specific allowed client IP.');
}
const statePath = process.env.SIGN_ANALYSIS_DEMO_STATE || join(tmpdir(), 'signbysign-local-demo-session.json');
const backendToken = randomBytes(32).toString('hex');
const demoToken = randomBytes(32).toString('hex');
const client = createOllamaResponseClient();
const analyzer = createGroundedVisionAnalyzer({
  baseAnalyzer: createVisionAnalyzer({ client, model }), client, model
});
const backend = createSignAnalysisServer({ authToken: backendToken, analyzer,
  logger: line => process.stdout.write(`${line}\n`) });

await new Promise((resolve, reject) => backend.once('error', reject).listen(0, '127.0.0.1', resolve));
const gateway = createDemoGateway({ demoToken, backendToken, backendPort: backend.address().port,
  allowedClientIP,
  samplePhoto: bindHost === '127.0.0.1' ? null :
    readFileSync(new URL('../native/SignBySignCore/Sources/SignBySignContent/Resources/signs/convenience-store.jpg',
      import.meta.url)) });
try {
  await new Promise((resolve, reject) => gateway.once('error', reject).listen(8787, bindHost, resolve));
} catch (error) {
  backend.close();
  throw error;
}
writeFileSync(statePath, JSON.stringify({ port: 8787, demoToken, model, bindHost }), { mode: 0o600 });
process.stdout.write(JSON.stringify({ event: 'local_demo_started', port: 8787, model, bindHost,
  allowedClientIP, statePath }) + '\n');
const stop = () => {
  try { unlinkSync(statePath); } catch { /* already removed */ }
  gateway.close();
  backend.close();
};
process.once('SIGINT', stop);
process.once('SIGTERM', stop);
