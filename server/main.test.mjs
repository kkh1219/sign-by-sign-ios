import test from 'node:test';
import assert from 'node:assert/strict';
import { serverConfig } from './main.mjs';

const base = { SIGN_ANALYSIS_GATEWAY_TOKEN: 'test-credential-that-is-long-enough' };

test('local configuration stays on loopback', () => {
  assert.deepEqual(serverConfig(base), { authToken: base.SIGN_ANALYSIS_GATEWAY_TOKEN, port: 8443, host: '127.0.0.1', tls: null });
});

test('production cannot start without TLS and server secret', () => {
  assert.throws(() => serverConfig({ ...base, NODE_ENV: 'production' }), /TLS/);
  assert.throws(() => serverConfig({ ...base, SIGN_ANALYSIS_HOST: '0.0.0.0' }), /loopback/);
  assert.throws(() => serverConfig({ ...base, SIGN_ANALYSIS_PORT: '0' }), /PORT/);
  assert.throws(() => serverConfig({ ...base, SIGN_ANALYSIS_TLS_CERT_PATH: 'cert.pem' }), /TLS/);
  assert.throws(() => serverConfig({ ...base, SIGN_ANALYSIS_GATEWAY_TOKEN: 'short' }), /TOKEN/);
});
