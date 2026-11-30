'use strict';
const axios = require('axios');

const QUESTIONS = [
  'What is ETRD trading at right now?',
  'Give me a quote for DTRC.',
  'What is in account acct-1?',
  'Summarize the holdings in account acct-7 and their current value.',
  'Any news on AZUR today?',
  'Should I be worried about FNDR? Check the price and the news.',
  'Compare OTEL and GRAL prices.',
  'What are the latest market headlines?',
  'How much cash does account acct-42 have?',
  'What is the price of ETRD and is there news about it?',
  'Show me the portfolio for acct-3 and quote its largest holding.',
  'Is GRAL up or down today?',
  'What is AZUR trading at, and what does account acct-9 hold?',
  'Give me a quick market briefing for DTRC and OTEL.',
];

function nextDelay(base) {
  return Math.round(base * (0.7 + Math.random() * 0.6));
}

async function runOnce({ post, question }) {
  try {
    const r = await post(question);
    return { ok: true, status: r.status };
  } catch (e) {
    return { ok: false, status: (e && e.response && e.response.status) || 0 };
  }
}

async function main() {
  const url = process.env.CALLER_URL || 'http://agent-caller.agent-demo.svc/ask';
  const base = Number(process.env.INTERVAL_MS || 20000);
  const post = (question) => axios.post(url, { question }, { timeout: 120000 });
  for (;;) {
    const question = QUESTIONS[Math.floor(Math.random() * QUESTIONS.length)];
    const t0 = Date.now();
    const r = await runOnce({ post, question });
    console.log(JSON.stringify({ ts: new Date().toISOString(), ...r, ms: Date.now() - t0, question }));
    await new Promise((res) => setTimeout(res, nextDelay(base)));
  }
}

if (require.main === module) main();
module.exports = { runOnce, QUESTIONS, nextDelay };
