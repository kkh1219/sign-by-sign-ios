import { readFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';
import { spawnSync } from 'node:child_process';

const root = resolve(import.meta.dirname, '..');
const state = JSON.parse(readFileSync(join(tmpdir(), 'signbysign-local-demo-session.json'), 'utf8'));
if (!/^[a-f0-9]{64}$/.test(state.demoToken) || state.port !== 8787) {
  throw new Error('Start the local demo server before running the live simulator test.');
}
const endpoint = `http://127.0.0.1:${state.port}/v1/sign-analyses?demo=${state.demoToken}`;
const build = spawnSync('xcodebuild', [
  '-quiet', '-project', join(root, 'native/SignBySign.xcodeproj'),
  '-scheme', 'SignBySign', '-configuration', 'Debug',
  '-destination', process.env.SIGNBYSIGN_SIMULATOR_DESTINATION ||
    'platform=iOS Simulator,name=Sign by Sign iPhone 16',
  '-derivedDataPath', join(tmpdir(), 'signbysign-live-demo-ui'),
  '-only-testing:SignBySignUITests/SignBySignLaunchUITests/testLiveLocalPhotoAnalysisShowsBusinessType',
  'ARCHS=arm64', 'CODE_SIGNING_ALLOWED=NO',
  'SWIFT_ACTIVE_COMPILATION_CONDITIONS=DEBUG LIVE_DEMO',
  `SIGN_ANALYSIS_BASE_URL=${endpoint}`, 'test'
], { cwd: root, env: { ...process.env, DEVELOPER_DIR: '/Applications/Xcode.app/Contents/Developer' },
  stdio: 'inherit' });
if (build.status !== 0) process.exit(build.status || 1);
