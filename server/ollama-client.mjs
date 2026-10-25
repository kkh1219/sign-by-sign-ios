import { AnalysisError } from './vision-analyzer.mjs';

// Adapts the existing sign-analysis prompt and schema to Ollama's local vision API.
// Only a loopback Ollama service is allowed; photos never go to Ollama Cloud.
export function createOllamaResponseClient({ fetchImpl = fetch, endpoint = 'http://127.0.0.1:11434/api/chat', timeoutMs = 90_000 } = {}) {
  const url = new URL(endpoint);
  if (url.protocol !== 'http:' || !['localhost', '127.0.0.1', '[::1]'].includes(url.hostname) || url.pathname !== '/api/chat') {
    throw new Error('Ollama must use a loopback /api/chat endpoint.');
  }
  return {
    async createResponse(payload) {
      const content = payload?.input?.[0]?.content;
      const prompt = content?.find(item => item.type === 'input_text')?.text;
      const image = content?.find(item => item.type === 'input_image')?.image_url;
      const match = /^data:image\/jpeg;base64,([A-Za-z0-9+/=]+)$/.exec(image || '');
      if (!prompt || !match || !payload?.text?.format?.schema) throw new AnalysisError('invalid_analysis');
      const signal = AbortSignal.timeout(timeoutMs);
      let response;
      try {
        response = await fetchImpl(url, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({
            model: payload.model,
            messages: [
              { role: 'system', content: payload.instructions },
              { role: 'user', content: `${prompt}\nReturn only JSON matching this schema: ${JSON.stringify(payload.text.format.schema)}`, images: [match[1]] }
            ],
            format: payload.text.format.schema,
            options: { num_predict: payload.max_output_tokens, temperature: 0 },
            stream: false,
            think: false
          }),
          signal
        });
      } catch (error) {
        throw new AnalysisError(signal.aborted || error?.name === 'TimeoutError' ? 'provider_timeout' : 'provider_unavailable');
      }
      if (!response.ok) throw new AnalysisError(response.status === 429 ? 'provider_rate_limited' : 'provider_unavailable');
      let body;
      try { body = await response.json(); }
      catch { throw new AnalysisError('invalid_analysis'); }
      if (!body?.done || typeof body?.message?.content !== 'string' || !body.message.content.trim()) {
        throw new AnalysisError('invalid_analysis');
      }
      return { status: 'completed', output: [{ content: [{ type: 'output_text', text: body.message.content }] }] };
    }
  };
}
