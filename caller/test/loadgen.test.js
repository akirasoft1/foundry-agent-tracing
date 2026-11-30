const { runOnce, QUESTIONS, nextDelay } = require('../src/loadgen');

test('runOnce reports failure without throwing', async () => {
  const post = jest.fn(async () => { const e = new Error('x'); e.response = { status: 502 }; throw e; });
  await expect(runOnce({ post, question: 'q' })).resolves.toEqual({ ok: false, status: 502 });
});

test('runOnce reports network failure as status 0', async () => {
  const post = jest.fn(async () => { throw new Error('ECONNREFUSED'); });
  await expect(runOnce({ post, question: 'q' })).resolves.toEqual({ ok: false, status: 0 });
});

test('runOnce reports success', async () => {
  const post = jest.fn(async () => ({ status: 200, data: {} }));
  await expect(runOnce({ post, question: 'q' })).resolves.toEqual({ ok: true, status: 200 });
});

test('has at least 12 varied questions', () => {
  expect(QUESTIONS.length).toBeGreaterThanOrEqual(12);
  expect(new Set(QUESTIONS).size).toBe(QUESTIONS.length);
});

test('jitter stays within +-30%', () => {
  for (let i = 0; i < 200; i++) {
    const d = nextDelay(20000);
    expect(d).toBeGreaterThanOrEqual(14000);
    expect(d).toBeLessThanOrEqual(26000);
  }
});
