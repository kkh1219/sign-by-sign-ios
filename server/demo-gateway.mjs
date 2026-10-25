import { createServer } from 'node:http';
import { timingSafeEqual } from 'node:crypto';

const MAX_BODY_BYTES = 6_016_384;

function tokenMatches(actual, expected) {
  if (typeof actual !== 'string' || typeof expected !== 'string') return false;
  const a = Buffer.from(actual);
  const b = Buffer.from(expected);
  return a.length === b.length && timingSafeEqual(a, b);
}

// This short-lived gateway is only for a private device demo. Its URL carries
// an ephemeral bearer in its query; the backend credential stays on Mac.
export function createDemoGateway({ demoToken, backendToken, backendPort,
  allowedClientIP = null, samplePhoto = null, fetchImpl = fetch }) {
  if (!/^[a-f0-9]{64}$/.test(demoToken || '') || !backendToken || !Number.isInteger(backendPort)) {
    throw new Error('Demo gateway requires separate temporary credentials and a backend port.');
  }
  const server = createServer(async (req, res) => {
    const send = status => { res.writeHead(status, { 'Cache-Control': 'no-store', 'Content-Type': 'application/json' }); res.end(JSON.stringify({ error: status })); };
    if (allowedClientIP && req.socket.remoteAddress !== allowedClientIP) return send(403);
    let url;
    try { url = new URL(req.url || '', 'http://localhost'); }
    catch { return send(404); }
    if (samplePhoto && req.method === 'GET' && url.pathname === '/demo-sample.jpg') {
      res.writeHead(200, { 'Cache-Control': 'no-store', 'Content-Type': 'image/jpeg' });
      return res.end(samplePhoto);
    }
    if (url.pathname !== '/v1/sign-analyses') return send(404);
    if (req.method !== 'POST') return send(405);
    if (url.searchParams.size !== 1 || !tokenMatches(url.searchParams.get('demo'), demoToken)) return send(401);
    const declared = Number(req.headers['content-length']);
    if (req.headers['content-length'] && (!Number.isSafeInteger(declared) || declared > MAX_BODY_BYTES)) return send(413);
    let size = 0;
    const chunks = [];
    try {
      for await (const chunk of req) {
        size += chunk.length;
        if (size > MAX_BODY_BYTES) return send(413);
        chunks.push(chunk);
      }
      const upstream = await fetchImpl(`http://127.0.0.1:${backendPort}/v1/sign-analyses`, {
        method: 'POST',
        headers: { authorization: `Bearer ${backendToken}`, 'content-type': req.headers['content-type'] || '' },
        body: Buffer.concat(chunks),
        signal: AbortSignal.timeout(100_000)
      });
      const body = Buffer.from(await upstream.arrayBuffer());
      res.writeHead(upstream.status, { 'Cache-Control': 'no-store', 'Content-Type': 'application/json' });
      res.end(body);
    } catch {
      if (!res.headersSent) send(502);
    }
  });
  server.requestTimeout = 15_000;
  server.headersTimeout = 10_000;
  return server;
}
