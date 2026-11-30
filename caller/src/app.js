'use strict';
const express = require('express');

function extractAnswer(data) {
  if (data && typeof data.output_text === 'string' && data.output_text) return data.output_text;
  return ((data && data.output) || [])
    .flatMap((o) => o.content || [])
    .filter((c) => c && c.type === 'output_text' && c.text)
    .map((c) => c.text)
    .join('');
}

// Azure correlation headers worth quoting to Microsoft support (allowlist: nothing else is logged).
const REQUEST_ID_HEADERS = ['apim-request-id', 'x-ms-request-id', 'x-request-id', 'x-ms-client-request-id'];
function requestIds(headers) {
  const out = {};
  for (const h of REQUEST_ID_HEADERS) if (headers && headers[h]) out[h] = String(headers[h]);
  return Object.keys(out).length ? out : undefined;
}

// One log line per failed /ask (status, reason, request ids; never auth headers or tokens).
function fail(res, status, error, responseId, ids) {
  console.error(JSON.stringify({ ts: new Date().toISOString(), status, error, responseId, requestIds: ids }));
  return res.status(status).json(responseId ? { error, responseId } : { error });
}

/**
 * @param {{getToken: () => Promise<string>, httpPost: Function, agentUrl: string}} deps
 */
function createApp({ getToken, httpPost, agentUrl }) {
  const app = express();
  app.use(express.json());

  app.get('/healthz', (_req, res) => res.status(200).json({ ok: true }));

  app.post('/ask', async (req, res) => {
    const question = req.body && req.body.question;
    if (!question || typeof question !== 'string') {
      return res.status(400).json({ error: 'question (string) is required' });
    }
    try {
      const token = await getToken();
      // store:false: a stateless caller doesn't need the runtime's response-storage write, whose
      // hangs were the main source of background HTTP 500s.
      const resp = await httpPost(agentUrl, { input: question, store: false }, {
        headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
        timeout: 110000,
      });
      const data = resp.data;
      if (!data || typeof data !== 'object' || data.status !== 'completed') {
        const err = (data && typeof data === 'object' && data.error) || {};
        const state = data && typeof data === 'object' ? data.status || 'missing-status' : 'non-json-body';
        return fail(res, 502, `agent run ${state}: ${err.code || 'unknown'} ${err.message || ''}`.trim(),
          data && data.id, requestIds(resp.headers));
      }
      return res.status(200).json({ answer: extractAnswer(data), responseId: data.id });
    } catch (e) {
      if (e && e.code === 'ECONNABORTED') return fail(res, 504, 'agent timeout');
      const status = e && e.response && e.response.status;
      const ids = requestIds(e && e.response && e.response.headers);
      return fail(res, 502, status ? `agent HTTP ${status}` : `agent call failed: ${e && e.message}`, undefined, ids);
    }
  });
  return app;
}

module.exports = { createApp, extractAnswer };
