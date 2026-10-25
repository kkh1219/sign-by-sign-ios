import { readFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';
import { spawnSync } from 'node:child_process';

const root = resolve(import.meta.dirname, '..');
const state = JSON.parse(readFileSync(join(tmpdir(), 'signbysign-local-demo-session.json'), 'utf8'));
if (!/^[a-f0-9]{64}$/.test(state.demoToken) || state.port !== 8787) {
  throw new Error('Start the local demo server before building the simulator app.');
}
const endpoint = `http://127.0.0.1:${state.port}/v1/sign-analyses?demo=${state.demoToken}`;
const developerDir = '/Applications/Xcode.app/Contents/Developer';
const derivedData = join(tmpdir(), 'signbysign-local-simulator');
const build = spawnSync('xcodebuild', [
  '-quiet', '-project', join(root, 'native/SignBySign.xcodeproj'),
  '-scheme', 'SignBySign', '-configuration', 'Debug',
  '-destination', 'generic/platform=iOS Simulator',
  '-derivedDataPath', derivedData, 'CODE_SIGNING_ALLOWED=NO',
  `SIGN_ANALYSIS_BASE_URL=${endpoint}`, 'build'
], { cwd: root, env: { ...process.env, DEVELOPER_DIR: developerDir }, stdio: 'inherit' });
if (build.status !== 0) process.exit(build.status || 1);
process.stdout.write(`Simulator app built at ${join(derivedData, 'Build/Products/Debug-iphonesimulator/SignBySign.app')}\n`);
