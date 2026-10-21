import test from 'node:test';
import assert from 'node:assert/strict';
import { auditReleaseInputs } from './release-audit.mjs';

const localized = value => ({ localizations: {
  en: { stringUnit: { state: 'translated', value } },
  ja: { stringUnit: { state: 'translated', value } }
} });

const strings = {
  strings: {
    'settings.privacyAnalysis': localized('A photo is sent to OpenAI only with consent.'),
    'capture.analysisDisclosure': localized('A photo is sent to OpenAI only with consent.'),
    'capture.analysisConsent': localized('I agree to AI analysis.')
  }
};

const iconBytes = Buffer.alloc(26);
Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]).copy(iconBytes);
iconBytes.writeUInt32BE(13, 8);
Buffer.from('IHDR').copy(iconBytes, 12);
iconBytes.writeUInt32BE(1024, 16);
iconBytes.writeUInt32BE(1024, 20);
iconBytes[25] = 2;
const icon = { manifest: { images: [{ filename: 'AppIcon.png', idiom: 'universal',
  platform: 'ios', size: '1024x1024' }] }, bytes: iconBytes };

const valid = { endpoint: 'https://signs.signbysign.app/v1/sign-analyses', strings,
  bundledEndpoint: 'https://signs.signbysign.app/v1/sign-analyses', bundledIconName: 'AppIcon',
  trackedPaths: ['native/SignBySign/SignBySignApp.swift'], sourceFiles: [], icon };

test('release audit accepts a configured HTTPS gateway and localized disclosure', () => {
  assert.deepEqual(auditReleaseInputs(valid), []);
});

test('release audit fails closed without an operational gateway', () => {
  for (const endpoint of [undefined, '', 'http://signs.example.org/v1/sign-analyses',
    'https://localhost/v1/sign-analyses', 'https://user:pass@signs.example.org/v1/sign-analyses',
    'https://signs.example.org/v1/sign-analyses?key=secret', 'https://signs.example.org/other']) {
    assert.ok(auditReleaseInputs({ ...valid, endpoint }).includes('analysis_endpoint_invalid'));
  }
});

test('release audit catches missing privacy copy in either language', () => {
  const missing = structuredClone(strings);
  delete missing.strings['capture.analysisConsent'].localizations.ja;
  assert.ok(auditReleaseInputs({ ...valid, strings: missing }).includes('privacy_copy_incomplete'));
});

test('release audit rejects a missing or stale built app configuration', () => {
  for (const bundledEndpoint of [null, '', 'https://old.signbysign.app/v1/sign-analyses']) {
    assert.ok(auditReleaseInputs({ ...valid, bundledEndpoint }).includes('built_endpoint_mismatch'));
  }
  assert.ok(auditReleaseInputs({ ...valid, bundledIconName: null }).includes('built_app_icon_missing'));
});

test('release audit catches tracked credentials without printing their value', () => {
  const issues = auditReleaseInputs({ ...valid,
    trackedPaths: ['.env', 'server/private.key'],
    sourceFiles: [{ path: 'native/SignBySign/Config.swift', text: 'let key = "sk-proj-thisisatestonlycredential"' }]
  });
  assert.ok(issues.includes('tracked_secret_file'));
  assert.ok(issues.includes('client_secret_literal'));
  assert.equal(issues.join(' ').includes('thisisatestonlycredential'), false);
});

test('release audit rejects a missing or undersized app icon', () => {
  assert.ok(auditReleaseInputs({ ...valid, icon: null }).includes('app_icon_invalid'));
  const undersized = Buffer.from(iconBytes);
  undersized.writeUInt32BE(512, 16);
  assert.ok(auditReleaseInputs({ ...valid, icon: { ...icon, bytes: undersized } }).includes('app_icon_invalid'));
});
