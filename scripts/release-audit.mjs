import { readFileSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import { resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const privacyKeys = ['settings.privacyAnalysis', 'capture.analysisDisclosure', 'capture.analysisConsent'];

function validEndpoint(value) {
  if (typeof value !== 'string' || !value.trim()) return false;
  try {
    const url = new URL(value);
    const host = url.hostname.toLowerCase();
    return url.protocol === 'https:' && url.port === '' &&
      url.pathname === '/v1/sign-analyses' && !url.username && !url.password &&
      !url.search && !url.hash &&
      host.includes('.') && !/^(localhost|127\.|10\.|192\.168\.|169\.254\.)/.test(host) &&
      !/\.(local|test|example|invalid)$/.test(host) &&
      !/\.example\.(com|net|org)$/.test(host);
  } catch { return false; }
}

function completePrivacyCopy(strings) {
  return privacyKeys.every(key => ['en', 'ja'].every(language => {
    const unit = strings?.strings?.[key]?.localizations?.[language]?.stringUnit;
    return unit?.state === 'translated' && typeof unit.value === 'string' &&
      unit.value.trim().length > 0 &&
      (key === 'capture.analysisConsent' || unit.value.includes('OpenAI'));
  }));
}

function validAppIcon(icon) {
  const image = icon?.manifest?.images?.find(item => item.filename === 'AppIcon.png' &&
    item.idiom === 'universal' && item.platform === 'ios' && item.size === '1024x1024');
  const bytes = icon?.bytes;
  return Boolean(image && Buffer.isBuffer(bytes) && bytes.length >= 26 &&
    bytes.subarray(0, 8).equals(Buffer.from([137, 80, 78, 71, 13, 10, 26, 10])) &&
    bytes.readUInt32BE(8) === 13 && bytes.toString('ascii', 12, 16) === 'IHDR' &&
    bytes.readUInt32BE(16) === 1024 && bytes.readUInt32BE(20) === 1024 &&
    bytes[25] === 2);
}

export function auditReleaseInputs({ endpoint, bundledEndpoint, bundledIconName,
  strings, trackedPaths = [], sourceFiles = [], icon }) {
  const issues = [];
  if (!validEndpoint(endpoint)) issues.push('analysis_endpoint_invalid');
  if (!validEndpoint(bundledEndpoint) || bundledEndpoint !== endpoint) issues.push('built_endpoint_mismatch');
  if (bundledIconName !== 'AppIcon') issues.push('built_app_icon_missing');
  if (!completePrivacyCopy(strings)) issues.push('privacy_copy_incomplete');
  if (!validAppIcon(icon)) issues.push('app_icon_invalid');
  if (trackedPaths.some(path => /(^|\/)\.env($|\.)|\.(p12|p8|pem|key)$/i.test(path) && path !== '.env.example')) {
    issues.push('tracked_secret_file');
  }
  if (sourceFiles.some(({ text }) => /\bsk-(?:proj-)?[A-Za-z0-9_-]{16,}/.test(text))) {
    issues.push('client_secret_literal');
  }
  return issues;
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const root = resolve(fileURLToPath(new URL('..', import.meta.url)));
  const paths = execFileSync('git', ['ls-files', '-z'], { cwd: root }).toString().split('\0').filter(Boolean);
  const sourceFiles = paths.filter(path =>
    path.startsWith('native/SignBySign/') || path.startsWith('native/SignBySignCore/Sources/')
  ).filter(path => /\.(swift|json|xcstrings|plist)$/.test(path))
    .map(path => ({ path, text: readFileSync(resolve(root, path), 'utf8') }));
  const strings = JSON.parse(readFileSync(resolve(root, 'native/SignBySign/Localizable.xcstrings'), 'utf8'));
  let icon = null;
  try {
    const directory = resolve(root, 'native/SignBySign/Assets.xcassets/AppIcon.appiconset');
    icon = { manifest: JSON.parse(readFileSync(resolve(directory, 'Contents.json'), 'utf8')),
      bytes: readFileSync(resolve(directory, 'AppIcon.png')) };
  } catch { /* A missing icon is reported by the audit result. */ }
  const appPath = process.env.SIGN_ANALYSIS_APP_PATH;
  const plist = appPath ? resolve(appPath, 'Info.plist') : null;
  const readPlistValue = key => {
    if (!plist) return null;
    try { return execFileSync('/usr/libexec/PlistBuddy', ['-c', `Print :${key}`, plist],
      { stdio: ['ignore', 'pipe', 'ignore'] }).toString().trim(); }
    catch { return null; }
  };
  const issues = auditReleaseInputs({
    endpoint: process.env.SIGN_ANALYSIS_BASE_URL,
    bundledEndpoint: readPlistValue('SIGN_ANALYSIS_BASE_URL'),
    bundledIconName: readPlistValue('CFBundleIcons:CFBundlePrimaryIcon:CFBundleIconName'),
    strings, trackedPaths: paths, sourceFiles, icon
  });
  if (issues.length) {
    process.stderr.write(`Release audit failed: ${issues.join(', ')}\n`);
    process.exitCode = 1;
  } else {
    process.stdout.write('Release static audit passed. Live gateway and device gates remain separate.\n');
  }
}
