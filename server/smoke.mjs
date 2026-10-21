import { randomUUID } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

export async function runBackendSmoke({ endpoint, token, image, fetchImpl = fetch }) {
  let url;
  try { url = new URL(endpoint); } catch { throw new Error('smoke_endpoint_invalid'); }
  if (url.protocol !== 'https:' || url.pathname !== '/v1/sign-analyses' ||
      url.username || url.password || url.search || url.hash ||
      typeof token !== 'string' || !token.trim() || !image?.length || image.length > 6_000_000) {
    throw new Error('smoke_configuration_invalid');
  }
  const requestId = randomUUID();
  const form = new FormData();
  form.set('requestId', requestId);
  form.set('targetLanguages', JSON.stringify(['en', 'ja']));
  form.set('image', new Blob([image], { type: 'image/jpeg' }), 'sign.jpg');

  const unauthorized = await fetchImpl(url, { method: 'POST', body: form, redirect: 'error',
    signal: AbortSignal.timeout(10_000) });
  if (unauthorized.status !== 401) throw new Error('smoke_auth_gate_failed');

  const malformed = await fetchImpl(url, { method: 'POST', headers: {
    authorization: `Bearer ${token}`, 'content-type': 'text/plain'
  }, body: 'not multipart', redirect: 'error', signal: AbortSignal.timeout(10_000) });
  if (malformed.status !== 415) throw new Error('smoke_error_contract_failed');

  const success = await fetchImpl(url, { method: 'POST', headers: {
    authorization: `Bearer ${token}`
  }, body: form, redirect: 'error', signal: AbortSignal.timeout(45_000) });
  if (success.status !== 200) throw new Error(`smoke_analysis_status_${success.status}`);
  const result = await success.json();
  if (result.schemaVersion !== 1 || result.requestId !== requestId ||
      typeof result.found !== 'boolean' ||
      !['en', 'ja'].every(language => typeof result.localized?.[language]?.meaning === 'string')) {
    throw new Error('smoke_analysis_contract_failed');
  }
  return { status: 200, found: result.found };
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  try {
    const imagePath = process.env.SIGN_ANALYSIS_SMOKE_IMAGE;
    if (!imagePath) throw new Error('smoke_image_missing');
    const result = await runBackendSmoke({
      endpoint: process.env.SIGN_ANALYSIS_SMOKE_URL,
      token: process.env.SIGN_ANALYSIS_GATEWAY_TOKEN,
      image: readFileSync(imagePath)
    });
    process.stdout.write(`Backend smoke passed: status ${result.status}, found ${result.found}.\n`);
  } catch (error) {
    process.stderr.write(`Backend smoke failed: ${error.message}\n`);
    process.exitCode = 1;
  }
}
