const request = require('supertest');
const { createApp } = require('../src/app');

function make(httpPost, getToken = jest.fn(async () => 'tok')) {
  return { app: createApp({ getToken, httpPost, agentUrl: 'https://agent/responses' }), getToken };
}

test('returns answer and responseId on completed run', async () => {
  const httpPost = jest.fn(async () => ({ status: 200, data: { id: 'r1', status: 'completed', output_text: 'hi' } }));
  const { app } = make(httpPost);
  const res = await request(app).post('/ask').send({ question: 'q' });
  expect(res.status).toBe(200);
  expect(res.body).toEqual({ answer: 'hi', responseId: 'r1' });
  expect(httpPost).toHaveBeenCalledWith('https://agent/responses', { input: 'q', store: false },
    expect.objectContaining({ headers: expect.objectContaining({ Authorization: 'Bearer tok' }), timeout: 110000 }));
});

test('falls back to output[].content[].text when output_text missing', async () => {
  const data = { id: 'r2', status: 'completed', output: [{ type: 'message', content: [{ type: 'output_text', text: 'a' }, { type: 'output_text', text: 'b' }] }] };
  const { app } = make(jest.fn(async () => ({ status: 200, data })));
  const res = await request(app).post('/ask').send({ question: 'q' });
  expect(res.body.answer).toBe('ab');
});

test('missing question -> 400', async () => {
  const { app } = make(jest.fn());
  const res = await request(app).post('/ask').send({});
  expect(res.status).toBe(400);
  expect(res.body.error).toBeDefined();
});

test('agent HTTP error -> 502', async () => {
  const { app } = make(jest.fn(async () => { const e = new Error('x'); e.response = { status: 500 }; throw e; }));
  const res = await request(app).post('/ask').send({ question: 'q' });
  expect(res.status).toBe(502);
  expect(res.body.error).toBeDefined();
});

test('HTTP 200 with run status failed -> 502', async () => {
  const data = { id: 'r3', status: 'failed', error: { code: 'server_error', message: 'An internal server error occurred.' } };
  const { app } = make(jest.fn(async () => ({ status: 200, data })));
  const res = await request(app).post('/ask').send({ question: 'q' });
  expect(res.status).toBe(502);
  expect(res.body.error).toMatch(/server_error/);
});

test('timeout -> 504', async () => {
  const { app } = make(jest.fn(async () => { const e = new Error('timeout'); e.code = 'ECONNABORTED'; throw e; }));
  const res = await request(app).post('/ask').send({ question: 'q' });
  expect(res.status).toBe(504);
});

test('token failure -> 502, not a crash', async () => {
  const { app } = make(jest.fn(), jest.fn(async () => { throw new Error('no identity'); }));
  const res = await request(app).post('/ask').send({ question: 'q' });
  expect(res.status).toBe(502);
});

test('gets a token per request', async () => {
  const httpPost = jest.fn(async () => ({ status: 200, data: { id: 'r', status: 'completed', output_text: 'x' } }));
  const { app, getToken } = make(httpPost);
  await request(app).post('/ask').send({ question: 'q' });
  await request(app).post('/ask').send({ question: 'q' });
  expect(getToken).toHaveBeenCalledTimes(2);
});

test('healthz', async () => {
  const { app } = make(jest.fn());
  expect((await request(app).get('/healthz')).status).toBe(200);
});

test('non-JSON 200 body (gateway interstitial) -> 502', async () => {
  const { app } = make(jest.fn(async () => ({ status: 200, data: '<html>gateway</html>' })));
  const res = await request(app).post('/ask').send({ question: 'q' });
  expect(res.status).toBe(502);
});

test('200 body without run status -> 502', async () => {
  const { app } = make(jest.fn(async () => ({ status: 200, data: { id: 'r', output_text: 'x' } })));
  const res = await request(app).post('/ask').send({ question: 'q' });
  expect(res.status).toBe(502);
});

test('failures are logged with status, never the token', async () => {
  const spy = jest.spyOn(console, 'error').mockImplementation(() => {});
  const { app } = make(jest.fn(async () => { const e = new Error('x'); e.response = { status: 500 }; throw e; }), jest.fn(async () => 'SECRET-TOKEN'));
  await request(app).post('/ask').send({ question: 'q' });
  expect(spy).toHaveBeenCalled();
  const logged = spy.mock.calls.flat().join(' ');
  expect(logged).toMatch(/502/);
  expect(logged).not.toMatch(/SECRET-TOKEN/);
  spy.mockRestore();
});

test('sends store:false so the runtime skips the response-storage write', async () => {
  const httpPost = jest.fn(async () => ({ status: 200, data: { id: 'r', status: 'completed', output_text: 'x' } }));
  const { app } = make(httpPost);
  await request(app).post('/ask').send({ question: 'q' });
  expect(httpPost.mock.calls[0][1].store).toBe(false);
});

test('HTTP error log carries Azure request-id headers for support', async () => {
  const spy = jest.spyOn(console, 'error').mockImplementation(() => {});
  const headers = { 'apim-request-id': 'apim-1', 'x-ms-request-id': 'ms-1', 'x-request-id': 'req-1', 'set-cookie': 'nope' };
  const { app } = make(jest.fn(async () => { const e = new Error('x'); e.response = { status: 500, headers }; throw e; }));
  await request(app).post('/ask').send({ question: 'q' });
  const line = JSON.parse(spy.mock.calls[0][0]);
  spy.mockRestore();
  expect(line.requestIds).toEqual({ 'apim-request-id': 'apim-1', 'x-ms-request-id': 'ms-1', 'x-request-id': 'req-1' });
});

test('failed-run (HTTP 200) log also carries request-id headers', async () => {
  const spy = jest.spyOn(console, 'error').mockImplementation(() => {});
  const data = { id: 'r9', status: 'failed', error: { code: 'server_error', message: 'boom' } };
  const { app } = make(jest.fn(async () => ({ status: 200, data, headers: { 'apim-request-id': 'apim-2' } })));
  await request(app).post('/ask').send({ question: 'q' });
  const line = JSON.parse(spy.mock.calls[0][0]);
  spy.mockRestore();
  expect(line.requestIds).toEqual({ 'apim-request-id': 'apim-2' });
  expect(line.responseId).toBe('r9');
});
