import { createServer } from 'node:http';
import { createServer as createHttpsServer } from 'node:https';
import { timingSafeEqual } from 'node:crypto';

const MAX_IMAGE_BYTES = 6_000_000;
const MAX_BODY_BYTES = MAX_IMAGE_BYTES + 16_384;
const CATEGORIES = new Set(['transport', 'restroom', 'safety', 'medical', 'amenities', 'restaurant', 'cafe', 'shopping', 'sights', 'stay', 'unknown']);
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
const MESSAGES = {
  unauthorized: 'Authentication required.', rate_limited: 'Try again later.',
  invalid_request: 'Invalid analysis request.', unsupported_image: 'A JPEG photo is required.',
  image_too_large: 'Photo is too large.', analysis_unavailable: 'Analysis is temporarily unavailable.',
  analysis_rate_limited: 'Analysis is busy. Try again later.',
  analysis_timeout: 'Analysis timed out. Try again.',
  invalid_analysis: 'Analysis is temporarily unavailable.', analysis_failed: 'Analysis is temporarily unavailable.',
  not_found: 'Endpoint not found.', method_not_allowed: 'Method not allowed.'
};

class ApiError extends Error {
  constructor(status, code) { super(code); this.status = status; this.code = code; }
}

function isString(value, max, allowEmpty = false) {
  return typeof value === 'string' && value.length <= max && (allowEmpty || value.trim().length > 0);
}

function validResult(value, languages) {
  if (!value || typeof value !== 'object' || typeof value.found !== 'boolean' ||
      !isString(value.korean, 80, !value.found) || !CATEGORIES.has(value.categoryID) ||
      (value.businessName !== undefined && !isString(value.businessName, 80, true)) ||
      !Array.isArray(value.alternatives) || value.alternatives.length > 5 ||
      !value.alternatives.every(item => isString(item, 80)) ||
      typeof value.uncertain !== 'boolean' || !isString(value.uncertaintyReason, 180, true) ||
      !value.localized || typeof value.localized !== 'object') return false;
  if (value.found && value.categoryID === 'unknown' && !value.uncertain) return false;
  if (!value.found && (value.korean || value.businessName || value.categoryID !== 'unknown')) return false;
  if (value.businessName && !/[\p{L}\p{N}]/u.test(value.businessName)) return false;
  const keys = Object.keys(value.localized);
  if (keys.length !== languages.length || keys.some(key => !languages.includes(key))) return false;
  return languages.every(language => {
    const item = value.localized[language];
    return item && isString(item.meaning, 120, !value.found) && isString(item.context, 240, true) &&
      (item.placeType === undefined || isString(item.placeType, 100, true)) &&
      (item.evidence === undefined || isString(item.evidence, 240, true));
  });
}

function authorized(header, secret) {
  if (typeof header !== 'string' || !header.startsWith('Bearer ')) return false;
  const supplied = Buffer.from(header.slice(7));
  const expected = Buffer.from(secret);
  return supplied.length === expected.length && timingSafeEqual(supplied, expected);
}

function isJpeg(bytes) {
  if (bytes.length < 12 || bytes.readUInt16BE(0) !== 0xffd8 ||
      bytes.readUInt16BE(bytes.length - 2) !== 0xffd9) return false;
  let offset = 2;
  let hasFrame = false;
  while (offset + 4 <= bytes.length) {
    if (bytes[offset++] !== 0xff) return false;
    while (bytes[offset] === 0xff) offset++;
    const marker = bytes[offset++];
    if (marker === 0xda) {
      if (offset + 2 > bytes.length) return false;
      const scanLength = bytes.readUInt16BE(offset);
      return hasFrame && scanLength >= 6 && offset + scanLength < bytes.length - 2;
    }
    if (marker === 0xd9 || marker === 0xd8 || marker === 0x00 ||
        (marker >= 0xd0 && marker <= 0xd7)) return false;
    if (offset + 2 > bytes.length) return false;
    const length = bytes.readUInt16BE(offset);
    if (length < 2 || offset + length > bytes.length - 2) return false;
    if ([0xc0, 0xc1, 0xc2, 0xc3, 0xc5, 0xc6, 0xc7, 0xc9, 0xca, 0xcb, 0xcd, 0xce, 0xcf].includes(marker)) {
      if (length < 8) return false;
      const height = bytes.readUInt16BE(offset + 3);
      const width = bytes.readUInt16BE(offset + 5);
      if (!width || !height || width * height > 40_000_000) return false;
      hasFrame = true;
    }
    offset += length;
  }
  return false;
}

function readLimited(req, limit) {
  return new Promise((resolve, reject) => {
    const chunks = [];
    let size = 0;
    const cleanup = () => { req.off('data', onData); req.off('end', onEnd); req.off('error', onError); req.off('aborted', onAbort); };
    const fail = error => { cleanup(); req.pause(); reject(error); };
    const onData = chunk => {
      size += chunk.length;
      if (size > limit) return fail(new ApiError(413, 'image_too_large'));
      chunks.push(chunk);
    };
    const onEnd = () => { cleanup(); resolve(Buffer.concat(chunks)); };
    const onError = () => fail(new ApiError(400, 'invalid_request'));
    const onAbort = () => fail(new ApiError(400, 'invalid_request'));
    req.on('data', onData); req.once('end', onEnd); req.once('error', onError); req.once('aborted', onAbort);
  });
}

async function parseRequest(req, body, maxImageBytes) {
  let data;
  try {
    const request = new Request('http://localhost/v1/sign-analyses', {
      method: 'POST', headers: { 'content-type': req.headers['content-type'] }, body
    });
    data = await request.formData();
  } catch { throw new ApiError(400, 'invalid_request'); }
  const keys = [...data.keys()];
  if (keys.length < 3 || keys.length > 5 || new Set(keys).size !== keys.length ||
      keys.some(key => !['requestId', 'image', 'targetLanguages', 'focusKorean', 'visibleTexts'].includes(key))) {
    throw new ApiError(400, 'invalid_request');
  }
  const requestId = data.get('requestId');
  const image = data.get('image');
  const rawLanguages = data.get('targetLanguages');
  const focusKorean = data.get('focusKorean') ?? '';
  const rawVisibleTexts = data.get('visibleTexts');
  let languages;
  try { languages = JSON.parse(rawLanguages); } catch { throw new ApiError(400, 'invalid_request'); }
  let visibleTexts = [];
  if (rawVisibleTexts !== null) {
    try { visibleTexts = JSON.parse(rawVisibleTexts); }
    catch { throw new ApiError(400, 'invalid_request'); }
  }
  if (typeof requestId !== 'string' || !UUID.test(requestId) ||
      !Array.isArray(languages) || languages.length < 1 || languages.length > 2 ||
      new Set(languages).size !== languages.length || languages.some(v => !['en', 'ja'].includes(v)) ||
      !Array.isArray(visibleTexts) || visibleTexts.length > 5 ||
      visibleTexts.some(text => !isString(text, 80) || !/[\p{L}\p{N}]/u.test(text)) ||
      !isString(focusKorean, 80, true) || typeof image === 'string' || !image ||
      image.type !== 'image/jpeg' || !/\.jpe?g$/i.test(image.name || '')) {
    throw new ApiError(400, 'invalid_request');
  }
  if (image.size > maxImageBytes) throw new ApiError(413, 'image_too_large');
  const bytes = Buffer.from(await image.arrayBuffer());
  if (!isJpeg(bytes)) {
    throw new ApiError(415, 'unsupported_image');
  }
  return { requestId, image: bytes, targetLanguages: languages, focusKorean, visibleTexts };
}

export function createSignAnalysisServer({ authToken, analyzer, logger = () => {}, rateLimit = 30,
  maxImageBytes = MAX_IMAGE_BYTES, now = () => Date.now(), tls = null } = {}) {
  if (!isString(authToken, 4096) || !Number.isSafeInteger(rateLimit) || rateLimit < 1) {
    throw new Error('Server authentication and rate limit must be configured.');
  }
  let windowStart = now();
  let count = 0;
  const handler = async (req, res) => {
    const started = now();
    let requestId = null;
    let status = 500;
    let code = 'analysis_failed';
    const send = (responseStatus, payload, retryAfter) => {
      status = responseStatus;
      code = payload.error?.code || 'ok';
      const headers = { 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store',
        'X-Content-Type-Options': 'nosniff', 'Connection': 'close' };
      if (retryAfter) headers['Retry-After'] = String(retryAfter);
      res.writeHead(responseStatus, headers);
      res.end(JSON.stringify(payload));
    };
    const error = (responseStatus, errorCode, retryAfter) => send(responseStatus, {
      schemaVersion: 1, requestId, error: { code: errorCode, message: MESSAGES[errorCode] }
    }, retryAfter);
    try {
      if (req.url !== '/v1/sign-analyses') return error(404, 'not_found');
      if (req.method !== 'POST') return error(405, 'method_not_allowed');
      if (!authorized(req.headers.authorization, authToken)) return error(401, 'unauthorized');
      const time = now();
      if (time - windowStart >= 60_000) { windowStart = time; count = 0; }
      if (++count > rateLimit) return error(429, 'rate_limited', Math.max(1, Math.ceil((60_000 - (time - windowStart)) / 1000)));
      if (!/^multipart\/form-data;\s*boundary=/i.test(req.headers['content-type'] || '')) return error(415, 'unsupported_image');
      const maxBodyBytes = maxImageBytes + 16_384;
      const declaredSize = Number(req.headers['content-length']);
      if (req.headers['content-length'] && (!Number.isSafeInteger(declaredSize) || declaredSize > maxBodyBytes)) return error(413, 'image_too_large');
      const body = await readLimited(req, maxBodyBytes);
      const input = await parseRequest(req, body, maxImageBytes);
      requestId = input.requestId;
      if (!analyzer?.analyze) return error(503, 'analysis_unavailable');
      let result;
      try { result = await analyzer.analyze(input); }
      catch (cause) {
        if (cause?.code === 'provider_rate_limited') return error(429, 'analysis_rate_limited', 60);
        if (cause?.code === 'provider_timeout') return error(504, 'analysis_timeout');
        if (cause?.code === 'invalid_analysis') return error(502, 'invalid_analysis');
        return error(502, 'analysis_failed');
      }
      if (!validResult(result, input.targetLanguages)) return error(502, 'invalid_analysis');
      const localized = Object.fromEntries(input.targetLanguages.map(language => [language, {
        meaning: result.localized[language].meaning, context: result.localized[language].context,
        placeType: result.localized[language].placeType ?? '',
        evidence: result.localized[language].evidence ?? ''
      }]));
      return send(200, { schemaVersion: 1, requestId, found: result.found,
        korean: result.korean, businessName: result.businessName ?? '', categoryID: result.categoryID,
        alternatives: result.alternatives, uncertain: result.uncertain,
        uncertaintyReason: result.uncertaintyReason, localized });
    } catch (cause) {
      if (cause instanceof ApiError) return error(cause.status, cause.code);
      return error(500, 'analysis_failed');
    } finally {
      // Deliberately log only fixed operational metadata. No body, text, token, image or IP.
      try { logger(JSON.stringify({ event: 'sign_analysis', requestId, status, code, durationMs: Math.max(0, now() - started) })); }
      catch { /* Logging must never alter the response. */ }
    }
  };
  const server = tls ? createHttpsServer(tls, handler) : createServer(handler);
  server.requestTimeout = 30_000;
  server.headersTimeout = 10_000;
  return server;
}
