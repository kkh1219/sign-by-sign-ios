import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { createSignAnalysisServer } from './sign-analyses.mjs';
import { createVisionAnalyzer, createOpenAIResponseClient } from './vision-analyzer.mjs';
import { createGroundedVisionAnalyzer } from './grounded-vision-analyzer.mjs';

export function serverConfig(env = process.env) {
  const production = env.NODE_ENV === 'production';
  const authToken = env.SIGN_ANALYSIS_GATEWAY_TOKEN;
  if (!authToken || authToken.length < 32) throw new Error('SIGN_ANALYSIS_GATEWAY_TOKEN must contain at least 32 characters.');
  const port = Number(env.SIGN_ANALYSIS_PORT || 8443);
  if (!Number.isInteger(port) || port < 1 || port > 65535) throw new Error('Invalid SIGN_ANALYSIS_PORT.');
  const host = env.SIGN_ANALYSIS_HOST || '127.0.0.1';
  const hasCert = Boolean(env.SIGN_ANALYSIS_TLS_CERT_PATH);
  const hasKey = Boolean(env.SIGN_ANALYSIS_TLS_KEY_PATH);
  if (hasCert !== hasKey || (production && !hasCert)) throw new Error('Production requires TLS certificate and key paths.');
  if (production && !env.AI_PROVIDER_API_KEY) throw new Error('Production requires server-only AI_PROVIDER_API_KEY.');
  if (!hasCert && host !== '127.0.0.1' && host !== '::1') throw new Error('Plain HTTP is limited to loopback.');
  return { authToken, port, host, tls: hasCert ? {
    cert: readFileSync(env.SIGN_ANALYSIS_TLS_CERT_PATH), key: readFileSync(env.SIGN_ANALYSIS_TLS_KEY_PATH)
  } : null };
}

export function createConfiguredServer(env = process.env, { fetchImpl = fetch, logger = () => {} } = {}) {
  const config = serverConfig(env);
  const analyzer = env.AI_PROVIDER_API_KEY ? (() => {
    const client = createOpenAIResponseClient({ apiKey: env.AI_PROVIDER_API_KEY, fetchImpl });
    const model = env.AI_PROVIDER_MODEL || 'gpt-5.6-terra';
    return createGroundedVisionAnalyzer({
      baseAnalyzer: createVisionAnalyzer({ client, model }), client, model
    });
  })() : undefined;
  return createSignAnalysisServer({ ...config, analyzer, logger });
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const config = serverConfig();
  const server = createConfiguredServer(process.env, { logger: line => process.stdout.write(`${line}\n`) });
  server.listen(config.port, config.host, () => {
    process.stdout.write(JSON.stringify({ event: 'server_started', port: config.port, tls: Boolean(config.tls) }) + '\n');
  });
}
