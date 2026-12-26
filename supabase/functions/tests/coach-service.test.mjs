import { test } from 'node:test';
import assert from 'node:assert/strict';
import { AnalysisContractError } from '../_shared/analysis-contract.mjs';
import { validateCoachInput, validateCoachOutput } from '../_shared/coach-contract.mjs';
import { createCoachHandler } from '../_shared/coach-service.mjs';

const reqId = '40000000-0000-0000-0000-000000000001';
const grammarId = '10000000-0000-0000-0000-000000000001';

const writingInput = {
  request_id: reqId,
  mode: 'evaluate_writing',
  locale: 'vi',
  payload: {
    grammar_id: grammarId,
    pattern: '〜たことがある',
    meaning_vi: 'Đã từng làm việc gì',
    formula: 'Vた + ことがある',
    prompt_vi: 'Tôi đã từng đi Nhật.',
    learner_sentence: '日本へ行くことがあります。',
    reference_ja: '日本に行ったことがあります。',
    is_voice: false,
  },
};

const writingOutput = {
  meaning_ok: true,
  grammar_ok: false,
  naturalness_label: 'Cần chỉnh nhẹ',
  feedback_vi: 'Bạn đã truyền đạt đúng ý nhưng cần chia 行く sang thể た (行った) khi nói về trải nghiệm quá khứ.',
  issues_vi: ['行く → 行った để diễn tả trải nghiệm đã từng làm.'],
  improved_sentence_ja: '日本に行ったことがあります。',
  improved_note_vi: 'Có thể dùng へ hoặc に đều tự nhiên.',
};

const qaInput = {
  request_id: reqId,
  mode: 'grammar_qa',
  locale: 'vi',
  payload: {
    grammar_id: grammarId,
    pattern: '〜たことがある',
    meaning_vi: 'Đã từng làm việc gì',
    formula: 'Vた + ことがある',
    question_vi: 'Khác gì 〜た?',
  },
};

const qaOutput = {
  answer_vi: '〜た chỉ kể lại việc đã xảy ra ở quá khứ, còn 〜たことがある nhấn mạnh trải nghiệm đã từng thử ít nhất một lần.',
  examples: [{ ja: '寿司を食べたことがあります。', vi: 'Tôi đã từng ăn sushi.' }],
  tip_vi: 'Gặp từ chỉ trải nghiệm như いちど / ぜんぜん hãy nghĩ đến 〜たことがある.',
};

const post = (body) =>
  new Request('http://localhost/ai-coach', {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify(body),
  });

test('coach contract rejects unknown keys, invalid mode and bad outputs', () => {
  assert.throws(() => validateCoachInput({ ...writingInput, extra: 1 }), (e) => e.code === 'invalid_input');
  assert.throws(() => validateCoachInput({ ...writingInput, mode: 'other' }), (e) => e.code === 'invalid_input');
  assert.throws(
    () => validateCoachInput({ ...writingInput, payload: { ...writingInput.payload, learner_sentence: '   ' } }),
    (e) => e.code === 'invalid_input',
  );
  assert.throws(() => validateCoachOutput('evaluate_writing', { ...writingOutput, extra: true }), (e) => e.code === 'invalid_output');
  assert.throws(() => validateCoachOutput('grammar_qa', { ...qaOutput, examples: [{ ja: 'ok' }] }), (e) => e.code === 'invalid_output');
  assert.equal(validateCoachOutput('grammar_qa', qaOutput).examples.length, 1);
});

test('coach handler serves unlimited OpenAI requests without touching quota ledger', async () => {
  const calls = [];
  const handle = createCoachHandler({
    authenticate: async () => { calls.push('auth'); return { id: 'owner-1' }; },
    ledger: {
      begin: async () => { calls.push('begin'); return { status: 'claimed', generation: 1 }; },
      finish: async () => { calls.push('finish'); return { status: 'succeeded' }; },
    },
    providers: [
      { model: 'jpt/gpt-6.2-sol', quotaExempt: true, ready: () => true, coach: async () => writingOutput },
    ],
  });
  const res = await handle(post(writingInput));
  assert.equal(res.status, 200);
  const body = await res.json();
  assert.equal(body.remaining_quota, null);
  assert.equal(body.data.grammar_ok, false);
  assert.equal(body.data.improved_sentence_ja, '日本に行ったことがあります。');
  assert.deepEqual(calls, ['auth']);
});

test('coach handler falls back from OpenAI primary -> secondary -> metered Gemini with ledger wrapping', async () => {
  const calls = [];
  let finishedPayload = null;
  const handle = createCoachHandler({
    authenticate: async () => { calls.push('auth'); return { id: 'owner-1' }; },
    ledger: {
      begin: async () => { calls.push('begin'); return { status: 'claimed', generation: 3 }; },
      finish: async (_u, _r, _g, result, err) => {
        calls.push('finish');
        finishedPayload = result;
        return { status: err ? 'failed' : 'succeeded', result, error_code: err, remaining_quota: 4 };
      },
    },
    providers: [
      { model: 'jpt/gpt-6.2-sol', quotaExempt: true, ready: () => true, coach: async () => { calls.push('openai-1'); throw new AnalysisContractError('unavailable'); } },
      { model: 'tinb/gpt-6.2-sol', quotaExempt: true, ready: () => true, coach: async () => { calls.push('openai-2'); return { bad: 'shape' }; } },
      { model: 'gemini-3.5-flash-lite', quotaExempt: false, ready: () => true, coach: async () => { calls.push('gemini'); return qaOutput; } },
    ],
  });
  const res = await handle(post(qaInput));
  assert.equal(res.status, 200);
  const body = await res.json();
  assert.equal(body.remaining_quota, 4);
  assert.equal(body.data.answer_vi, qaOutput.answer_vi);
  assert.deepEqual(Object.keys(finishedPayload), ['matches']);
  assert.equal(Array.isArray(finishedPayload.matches), true);
  assert.deepEqual(finishedPayload.matches[0].coach_v1, qaOutput);
  assert.deepEqual(calls, ['auth', 'openai-1', 'openai-2', 'begin', 'gemini', 'finish']);
});

test('coach handler unwraps succeeded replay from ledger without invoking providers', async () => {
  const handle = createCoachHandler({
    authenticate: async () => ({ id: 'owner-1' }),
    ledger: {
      begin: async () => ({ status: 'succeeded', result: { matches: [{ coach_v1: qaOutput }] }, remaining_quota: 2 }),
      finish: async () => { throw new Error('should not finish'); },
    },
    providers: [
      { model: 'gemini-3.5-flash-lite', quotaExempt: false, ready: () => true, coach: async () => { throw new Error('should not call'); } },
    ],
  });
  const res = await handle(post(qaInput));
  assert.equal(res.status, 200);
  const body = await res.json();
  assert.equal(body.remaining_quota, 2);
  assert.equal(body.data.tip_vi, qaOutput.tip_vi);
});

const mistakeInput = {
  request_id: reqId,
  mode: 'explain_mistake',
  locale: 'vi',
  payload: {
    grammar_id: grammarId,
    pattern: '〜たことがある',
    meaning_vi: 'Đã từng làm việc gì',
    formula: 'Vた + ことがある',
    prompt: '日本へ（　）ことがあります。',
    chosen_answer: '行く',
    correct_answer: '行った',
    base_explanation_vi: 'Dùng thể た.',
  },
};

const mistakeOutput = {
  why_wrong_vi: '「〜たことがある」 luôn đi với động từ thể た để chỉ trải nghiệm đã xảy ra, còn 行く là thể từ điển.',
  remember_tip_vi: 'Thấy ことがあります mang nghĩa "đã từng" thì chuyển động từ sang quá khứ た/だ.',
};

const dialogueInput = {
  request_id: reqId,
  mode: 'dialogue_hint',
  locale: 'vi',
  payload: {
    scene_title: 'Phú Sĩ',
    goal_vi: 'Nói bạn đã từng leo núi Phú Sĩ',
    prompt_ja: '富士山に登りましたか。',
    prompt_vi: 'Bạn đã leo núi Phú Sĩ chưa?',
    sample_ja: '富士山に登ったことがあります。',
    learner_attempt: '富士山を登った。',
  },
};

const dialogueOutput = {
  feedback_vi: 'Bạn đã chia đúng 登った nhưng trong câu lịch sự nên dùng trợ từ に/へ và mẫu 〜たことがあります。',
  suggested_ja: 'はい、富士山に登ったことがあります。',
  reading_note_vi: 'ふじさんに のぼった ことが あります。',
};

test('coach contract validates explain_mistake and dialogue_hint inputs and outputs', () => {
  assert.equal(validateCoachOutput('explain_mistake', mistakeOutput).why_wrong_vi, mistakeOutput.why_wrong_vi);
  assert.equal(validateCoachOutput('dialogue_hint', dialogueOutput).suggested_ja, dialogueOutput.suggested_ja);
  assert.throws(() => validateCoachInput({ ...mistakeInput, payload: { ...mistakeInput.payload, chosen_answer: '' } }), (e) => e.code === 'invalid_input');
  assert.throws(() => validateCoachOutput('explain_mistake', { ...mistakeOutput, extra: 1 }), (e) => e.code === 'invalid_output');
  assert.throws(() => validateCoachInput({ ...dialogueInput, payload: { ...dialogueInput.payload, scene_title: '' } }), (e) => e.code === 'invalid_input');
  assert.throws(() => validateCoachOutput('dialogue_hint', { feedback_vi: 'ok' }), (e) => e.code === 'invalid_output');
});

test('coach handler supports explain_mistake (unlimited OpenAI) and dialogue_hint (metered Gemini fallback)', async () => {
  let ledgerCalled = false;
  const h1 = createCoachHandler({
    authenticate: async () => ({ id: 'owner-1' }),
    ledger: {
      begin: async () => { ledgerCalled = true; return { status: 'claimed', generation: 1 }; },
      finish: async () => { ledgerCalled = true; return { status: 'succeeded' }; },
    },
    providers: [{ model: 'jpt/gpt-6.2-sol', quotaExempt: true, ready: () => true, coach: async () => mistakeOutput }],
  });
  const r1 = await h1(post(mistakeInput));
  assert.equal(r1.status, 200);
  const b1 = await r1.json();
  assert.equal(b1.remaining_quota, null);
  assert.equal(b1.data.remember_tip_vi, mistakeOutput.remember_tip_vi);
  assert.equal(ledgerCalled, false);

  let wrapped = null;
  const h2 = createCoachHandler({
    authenticate: async () => ({ id: 'owner-1' }),
    ledger: {
      begin: async () => ({ status: 'claimed', generation: 2 }),
      finish: async (_u, _r, _g, result) => { wrapped = result; return { status: 'succeeded', result, remaining_quota: 3 }; },
    },
    providers: [
      { model: 'jpt/gpt-6.2-sol', quotaExempt: true, ready: () => true, coach: async () => { throw new AnalysisContractError('timeout'); } },
      { model: 'gemini-3.5-flash-lite', quotaExempt: false, ready: () => true, coach: async () => dialogueOutput },
    ],
  });
  const r2 = await h2(post(dialogueInput));
  assert.equal(r2.status, 200);
  const b2 = await r2.json();
  assert.equal(b2.remaining_quota, 3);
  assert.equal(b2.data.suggested_ja, dialogueOutput.suggested_ja);
  assert.deepEqual(wrapped.matches[0].coach_v1, dialogueOutput);
});
