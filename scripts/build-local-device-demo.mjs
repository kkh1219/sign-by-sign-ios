import { readFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';
import { spawnSync } from 'node:child_process';

const root = resolve(import.meta.dirname, '..');
const state = JSON.parse(readFileSync(join(tmpdir(), 'signbysign-local-demo-session.json'), 'utf8'));
if (!/^[a-f0-9]{64}$/.test(state.demoToken) || state.port !== 8787 ||
    !/^10\.|^172\.(1[6-9]|2\d|3[01])\.|^192\.168\.|^169\.254\./.test(state.bindHost || '')) {
  throw new Error('Start the demo gateway on a private Mac LAN address first.');
}
const endpoint = `http://${state.bindHost}:${state.port}/v1/sign-analyses?demo=${state.demoToken}`;
const derivedData = join(tmpdir(), 'signbysign-local-device');
const build = spawnSync('xcodebuild', [
  '-quiet', '-project', join(root, 'native/SignBySign.xcodeproj'),
  '-scheme', 'SignBySign', '-configuration', 'Debug',
  '-destination', 'platform=iOS,id=00008130-000464613C30001C',
  '-derivedDataPath', derivedData, '-allowProvisioningUpdates',
  `SIGN_ANALYSIS_BASE_URL=${endpoint}`, 'build'
], { cwd: root, env: { ...process.env, DEVELOPER_DIR: '/Applications/Xcode.app/Contents/Developer' },
  stdio: 'inherit' });
if (build.status !== 0) process.exit(build.status || 1);
process.stdout.write(`Signed iPhone app built at ${join(derivedData, 'Build/Products/Debug-iphoneos/SignBySign.app')}\n`);
