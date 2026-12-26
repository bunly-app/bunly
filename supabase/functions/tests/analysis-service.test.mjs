import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createAnalysisHandler } from '../_shared/analysis-service.mjs';
import { createFallbackProvider } from '../_shared/fallback-provider.mjs';
import { createGeminiFreeProvider, GEMINI_MODEL } from '../_shared/gemini-free.mjs';
import { createOpenAiCompatibleProvider } from '../_shared/openai-compatible.mjs';
import { AnalysisContractError } from '../_shared/analysis-contract.mjs';

const id = '30000000-0000-0000-0000-000000000001';
const grammar = '10000000-0000-0000-0000-000000000001';
const input = { request_id: id, text: '日本へ行ったことがあります。', locale: 'vi' };
const request = (payload = input) => new Request('http://localhost/analyze-grammar', { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify(payload) });
function harness(overrides = {}) {
  const calls = [];
  const deps = {
    authenticate: async () => { calls.push('auth'); return { id: 'verified-owner' }; },
    catalog: async () => { calls.push('catalog'); return [{ id: grammar }]; },
    ledger: {
      begin: async () => { calls.push('begin'); return { status: 'claimed', generation: 1 }; },
      finish: async (...args) => { calls.push(['finish', ...args]); return { status: args[4] ? 'failed' : 'succeeded', result: args[3], error_code: args[4], remaining_quota: 4 }; },
    },
    provider: { model: GEMINI_MODEL, ready: () => true, analyze: async () => { calls.push('provider'); return { matches: [{ grammar_id: grammar }] }; } },
    ...overrides,
  };
  return { calls, deps, handle: createAnalysisHandler(deps) };
}

test('auth failure rejects before body validation and any provider/quota work', async () => {
  const h = harness({ authenticate: async () => null });
  const response = await h.handle(request({ secret: 'malicious' }));
  assert.equal(response.status, 401);
  assert.deepEqual(h.calls, []);
});
test('authenticated input errors do not reserve quota', async () => {
  const h = harness();
  assert.equal((await h.handle(request({ ...input, user_id: 'forged' }))).status, 400);
  assert.deepEqual(h.calls, ['auth']);
});
test('provider readiness and empty catalog fail closed before reservation', async () => {
  for (const overrides of [{ provider: { ready: () => false } }, { catalog: async () => [] }]) {
    const h = harness(overrides);
    assert.equal((await h.handle(request())).status, 503);
    assert.equal(h.calls.includes('begin'), false);
  }
});
test('valid result is committed with verified owner/generation before returning success', async () => {
  const h = harness();
  const response = await h.handle(request());
  assert.equal(response.status, 200);
  assert.equal((await response.json()).remaining_quota, 4);
  assert.deepEqual(h.calls.slice(0, 4), ['auth', 'catalog', 'begin', 'provider']);
  assert.deepEqual(h.calls[4], ['finish', 'verified-owner', id, 1, { matches: [{ grammar_id: grammar }] }, null]);
});
test('invalid provider ID is sanitized and refunded through the current generation', async () => {
  const h = harness({ provider: { model: GEMINI_MODEL, ready: () => true, analyze: async () => ({ matches: [{ grammar_id: 'forged' }] }) } });
  const response = await h.handle(request());
  assert.equal(response.status, 502);
  assert.deepEqual(h.calls.at(-1), ['finish', 'verified-owner', id, 1, null, 'invalid_output']);
});
test('provider timeout/unavailability use sanitized errors and one finalize', async () => {
  for (const code of ['timeout', 'unavailable']) {
    const h = harness({ provider: { model: GEMINI_MODEL, ready: () => true, analyze: async () => { throw new AnalysisContractError(code); } } });
    const response = await h.handle(request());
    assert.equal(response.status, code === 'timeout' ? 504 : 503);
    assert.deepEqual((await response.json()).error, { code, retryable: true });
    assert.equal(h.calls.filter((call) => Array.isArray(call)).length, 1);
  }
});
test('finalize DB failure never sends a compensating refund or exposes provider details', async () => {
  let finishes = 0;
  const h = harness({ ledger: { begin: async () => ({ status: 'claimed', generation: 4 }), finish: async () => { finishes++; throw new Error('private database/provider details'); } } });
  const response = await h.handle(request());
  assert.equal(response.status, 503);
  assert.equal(finishes, 1);
  assert.doesNotMatch(await response.text(), /private/);
});
test('processing/replay/conflict/quota do not call provider', async () => {
  for (const [claim, status] of [
    [{ status: 'processing' }, 202], [{ status: 'succeeded', result: { matches: [] }, remaining_quota: 1 }, 200],
    [{ status: 'request_conflict' }, 409], [{ status: 'quota_exceeded' }, 429],
  ]) {
    const h = harness({ ledger: { begin: async () => claim } });
    const response = await h.handle(request());
    assert.equal(response.status, status);
    assert.equal(h.calls.includes('provider'), false);
    if (status === 200) assert.equal((await response.json()).remaining_quota, 1);
  }
});
test('replay does not return grammar IDs that are no longer approved', async () => {
  const h = harness({ ledger: { begin: async () => ({ status: 'succeeded', result: { matches: [{ grammar_id: 'revoked' }] }, remaining_quota: 4 }) } });
  assert.equal((await h.handle(request())).status, 502);
});

const candidate = [{ id: grammar, pattern: 'ことがある', meaning_vi: 'đã từng' }];
const success = () => Response.json({ candidates: [{ finishReason: 'STOP', content: { parts: [{ text: JSON.stringify({ matches: [{ grammar_id: grammar }] }) }] } }] });
test('Gemini adapter requires explicit free-tier confirmation, key and exact allowed model', async () => {
  let network = 0;
  for (const options of [{}, { apiKey: 'test' }, { apiKey: 'test', freeTierConfirmed: true, model: 'paid-other' }]) {
    const provider = createGeminiFreeProvider({ ...options, transport: async () => { network++; return success(); } });
    assert.equal(provider.ready(), false);
    await assert.rejects(provider.analyze(input, candidate), (error) => error.code === 'unavailable');
  }
  assert.equal(network, 0);
});
test('Gemini transport has fixed origin, header key, bounded output, no tools or paid fallback', async () => {
  let requests = 0;
  const provider = createGeminiFreeProvider({ apiKey: 'fake-test-key', freeTierConfirmed: true, transport: async (url, init) => {
    requests++;
    assert.equal(url, `https://generativelanguage.googleapis.com/v1beta/models/${GEMINI_MODEL}:generateContent`);
    assert.doesNotMatch(url, /fake-test-key/);
    assert.equal(init.headers['x-goog-api-key'], 'fake-test-key');
    const payload = JSON.parse(init.body);
    assert.equal(payload.generationConfig.maxOutputTokens, 1024);
    assert.equal(payload.generationConfig.responseMimeType, 'application/json');
    assert.equal(payload.tools, undefined);
    assert.equal(payload.contents[0].role, 'user');
    return success();
  } });
  assert.deepEqual(await provider.analyze(input, candidate), { matches: [{ grammar_id: grammar }] });
  assert.equal(requests, 1);
});
test('Gemini 429 does not auto-retry and provider body never leaks', async () => {
  let requests = 0;
  const provider = createGeminiFreeProvider({ apiKey: 'fake', freeTierConfirmed: true, transport: async () => { requests++; return new Response('secret-provider-body', { status: 429 }); } });
  await assert.rejects(provider.analyze(input, candidate), (error) => error.message === 'unavailable');
  assert.equal(requests, 1);
});
test('Gemini oversized candidate context fails before any network request', async () => {
  let requests = 0;
  const provider = createGeminiFreeProvider({ apiKey: 'fake', freeTierConfirmed: true, transport: async () => { requests++; return success(); } });
  await assert.rejects(provider.analyze(input, [{ ...candidate[0], meaning_vi: 'x'.repeat(65537) }]), (error) => error.code === 'unavailable');
  assert.equal(requests, 0);
});
test('Gemini timeout aborts transport and returns timeout', async () => {
  const provider = createGeminiFreeProvider({ apiKey: 'fake', freeTierConfirmed: true, timeoutMs: 5, transport: (_url, init) => new Promise((_resolve, reject) => {
    init.signal.addEventListener('abort', () => reject(new Error('aborted')), { once: true });
  }) });
  await assert.rejects(provider.analyze(input, candidate), (error) => error.code === 'timeout');
});
test('Gemini rejects truncated/blocked/malformed/oversize output', async () => {
  for (const response of [Response.json({ candidates: [{ finishReason: 'MAX_TOKENS' }] }),
    Response.json({ candidates: [] }), Response.json({ candidates: [{ finishReason: 'STOP', content: { parts: [{ text: 'not json' }] } }] }),
    new Response('x'.repeat(65537))]) {
    const provider = createGeminiFreeProvider({ apiKey: 'fake', freeTierConfirmed: true, transport: async () => response });
    await assert.rejects(provider.analyze(input, candidate), (error) => error.code === 'invalid_output');
  }
});

const openAiSuccess = (content = JSON.stringify({ matches: [{ grammar_id: grammar }] }), finishReason = 'stop') =>
  Response.json({ choices: [{ finish_reason: finishReason, message: { content } }] });

test('OpenAI-compatible adapter requires valid http(s) baseUrl without credentials, apiKey and model', async () => {
  let network = 0;
  const transport = async () => { network++; return openAiSuccess(); };
  for (const options of [
    {},
    { baseUrl: 'ftp://host/v1', apiKey: 'k', model: 'm' },
    { baseUrl: 'https://user:pass@host/v1', apiKey: 'k', model: 'm' },
    { baseUrl: 'https://host/v1?x=1', apiKey: 'k', model: 'm' },
    { baseUrl: 'https://host/v1', apiKey: '  ', model: 'm' },
    { baseUrl: 'https://host/v1', apiKey: 'k', model: '' },
  ]) {
    const provider = createOpenAiCompatibleProvider({ ...options, transport });
    assert.equal(provider.ready(), false);
    await assert.rejects(provider.analyze(input, candidate), (error) => error.code === 'unavailable');
  }
  assert.equal(network, 0);
});

test('OpenAI-compatible adapter normalizes URL variants, sends Bearer auth and strips code fences', async () => {
  const seenUrls = [];
  for (const [baseUrl, expectedUrl] of [
    ['https://llm.example.com/v1', 'https://llm.example.com/v1/chat/completions'],
    ['https://llm.example.com/v1/', 'https://llm.example.com/v1/chat/completions'],
    ['https://llm.example.com/v1/chat/completions', 'https://llm.example.com/v1/chat/completions'],
  ]) {
    const provider = createOpenAiCompatibleProvider({
      baseUrl,
      apiKey: 'secret-openai-key',
      model: 'custom-model',
      transport: async (url, init) => {
        seenUrls.push(url);
        assert.equal(url, expectedUrl);
        assert.equal(init.headers.authorization, 'Bearer secret-openai-key');
        assert.doesNotMatch(url, /secret-openai-key/);
        const payload = JSON.parse(init.body);
        assert.equal(payload.model, 'custom-model');
        assert.equal(payload.temperature, 0);
        assert.equal(payload.max_tokens, 2048);
        assert.deepEqual(payload.response_format, { type: 'json_object' });
        assert.equal(payload.messages[0].role, 'system');
        assert.equal(payload.messages[1].role, 'user');
        return openAiSuccess('```json\n{"matches":[{"grammar_id":"' + grammar + '"}]}\n```');
      },
    });
    assert.equal(provider.ready(), true);
    assert.deepEqual(await provider.analyze(input, candidate), { matches: [{ grammar_id: grammar }] });
  }
  assert.equal(seenUrls.length, 3);
});

test('OpenAI-compatible adapter supports array message content, sanitizes non-2xx and handles timeout/bounds', async () => {
  const arrayProvider = createOpenAiCompatibleProvider({
    baseUrl: 'https://llm.example.com/v1',
    apiKey: 'k',
    model: 'm',
    transport: async () => openAiSuccess([{ type: 'text', text: JSON.stringify({ matches: [{ grammar_id: grammar }] }) }]),
  });
  assert.deepEqual(await arrayProvider.analyze(input, candidate), { matches: [{ grammar_id: grammar }] });

  const errProvider = createOpenAiCompatibleProvider({
    baseUrl: 'https://llm.example.com/v1',
    apiKey: 'k',
    model: 'm',
    transport: async () => new Response('sensitive upstream detail', { status: 500 }),
  });
  await assert.rejects(errProvider.analyze(input, candidate), (error) => error.message === 'unavailable');

  const timeoutProvider = createOpenAiCompatibleProvider({
    baseUrl: 'https://llm.example.com/v1',
    apiKey: 'k',
    model: 'm',
    timeoutMs: 5,
    transport: (_url, init) => new Promise((_resolve, reject) => {
      init.signal.addEventListener('abort', () => reject(new Error('aborted')), { once: true });
    }),
  });
  await assert.rejects(timeoutProvider.analyze(input, candidate), (error) => error.code === 'timeout');

  for (const response of [
    openAiSuccess(JSON.stringify({ matches: [] }), 'length'),
    openAiSuccess(JSON.stringify({ matches: [] }), 'content_filter'),
    openAiSuccess('not json'),
    new Response('x'.repeat(65537)),
  ]) {
    const badProvider = createOpenAiCompatibleProvider({
      baseUrl: 'https://llm.example.com/v1',
      apiKey: 'k',
      model: 'm',
      transport: async () => response,
    });
    await assert.rejects(badProvider.analyze(input, candidate), (error) => error.code === 'invalid_output');
  }
});

test('fallback provider switches from OpenAI failure or invalid ID to Gemini fallback', async () => {
  for (const primaryAnalyze of [
    async () => { throw new AnalysisContractError('unavailable'); },
    async () => { throw new AnalysisContractError('timeout'); },
    async () => ({ matches: [{ grammar_id: 'forged-not-uuid' }] }),
  ]) {
    let fallbackCalls = 0;
    const provider = createFallbackProvider({
      primary: { model: 'custom-gpt', ready: () => true, analyze: primaryAnalyze },
      fallback: { model: GEMINI_MODEL, ready: () => true, analyze: async () => { fallbackCalls++; return { matches: [{ grammar_id: grammar }] }; } },
    });
    assert.equal(provider.ready(), true);
    assert.equal(provider.model, `custom-gpt|fallback:${GEMINI_MODEL}`);
    assert.deepEqual(await provider.analyze(input, candidate), { matches: [{ grammar_id: grammar }] });
    assert.equal(fallbackCalls, 1);
  }
});

test('fallback provider handles primary-only, fallback-only, and both unconfigured', async () => {
  const unconfigured = { model: '', ready: () => false, analyze: async () => { throw new Error('should not run'); } };

  const primaryOnly = createFallbackProvider({
    primary: { model: 'custom-gpt', ready: () => true, analyze: async () => ({ matches: [{ grammar_id: grammar }] }) },
    fallback: unconfigured,
  });
  assert.equal(primaryOnly.ready(), true);
  assert.equal(primaryOnly.model, 'custom-gpt');
  assert.deepEqual(await primaryOnly.analyze(input, candidate), { matches: [{ grammar_id: grammar }] });

  const fallbackOnly = createFallbackProvider({
    primary: unconfigured,
    fallback: { model: GEMINI_MODEL, ready: () => true, analyze: async () => ({ matches: [{ grammar_id: grammar }] }) },
  });
  assert.equal(fallbackOnly.ready(), true);
  assert.equal(fallbackOnly.model, GEMINI_MODEL);
  assert.deepEqual(await fallbackOnly.analyze(input, candidate), { matches: [{ grammar_id: grammar }] });

  const neither = createFallbackProvider({ primary: unconfigured, fallback: unconfigured });
  assert.equal(neither.ready(), false);
  const h = harness({ provider: neither });
  assert.equal((await h.handle(request())).status, 503);
  assert.equal(h.calls.includes('begin'), false);
});

test('fallback provider supports 3-tier chain (primary -> secondary -> gemini)', async () => {
  const geminiFallback = {
    model: GEMINI_MODEL,
    ready: () => true,
    analyze: async () => ({ matches: [{ grammar_id: grammar }] }),
  };

  let calls1 = [];
  const toSecondary = createFallbackProvider({
    providers: [
      { model: 'jpt/gpt-6.2-sol', ready: () => true, analyze: async () => { calls1.push('primary'); throw new AnalysisContractError('unavailable'); } },
      { model: 'tinb/gpt-6.2-sol', ready: () => true, analyze: async () => { calls1.push('secondary'); return { matches: [{ grammar_id: grammar }] }; } },
      { ...geminiFallback, analyze: async () => { calls1.push('gemini'); return { matches: [{ grammar_id: grammar }] }; } },
    ],
  });
  assert.equal(toSecondary.ready(), true);
  assert.equal(toSecondary.model, `jpt/gpt-6.2-sol|fallback:tinb/gpt-6.2-sol|fallback:${GEMINI_MODEL}`);
  assert.deepEqual(await toSecondary.analyze(input, candidate), { matches: [{ grammar_id: grammar }] });
  assert.deepEqual(calls1, ['primary', 'secondary']);

  let calls2 = [];
  const toGemini = createFallbackProvider({
    providers: [
      { model: 'jpt/gpt-6.2-sol', ready: () => true, analyze: async () => { calls2.push('primary'); throw new AnalysisContractError('timeout'); } },
      { model: 'tinb/gpt-6.2-sol', ready: () => true, analyze: async () => { calls2.push('secondary'); return { matches: [{ grammar_id: 'forged' }] }; } },
      { ...geminiFallback, analyze: async () => { calls2.push('gemini'); return { matches: [{ grammar_id: grammar }] }; } },
    ],
  });
  assert.deepEqual(await toGemini.analyze(input, candidate), { matches: [{ grammar_id: grammar }] });
  assert.deepEqual(calls2, ['primary', 'secondary', 'gemini']);
});

test('unmetered OpenAI provider skips ledger quota, falls back to metered Gemini with ledger on failure', async () => {
  const unmeteredOk = {
    model: 'jpt/gpt-6.2-sol',
    quotaExempt: true,
    ready: () => true,
    analyze: async () => ({ matches: [{ grammar_id: grammar, context_note_vi: 'Trải nghiệm quá khứ', translation_vi: 'Tôi đã từng đến Nhật.' }] }),
  };
  const h1 = harness({ provider: unmeteredOk });
  const r1 = await h1.handle(request());
  assert.equal(r1.status, 200);
  const body1 = await r1.json();
  assert.equal(body1.remaining_quota, null);
  assert.equal(body1.matches[0].context_note_vi, 'Trải nghiệm quá khứ');
  assert.equal(h1.calls.includes('begin'), false);
  assert.equal(h1.calls.some((c) => Array.isArray(c)), false);

  const unmeteredFail = {
    model: 'jpt/gpt-6.2-sol',
    quotaExempt: true,
    ready: () => true,
    analyze: async () => { throw new AnalysisContractError('unavailable'); },
  };
  const meteredGemini = {
    model: GEMINI_MODEL,
    quotaExempt: false,
    ready: () => true,
    analyze: async () => ({ matches: [{ grammar_id: grammar }] }),
  };
  const chain = createFallbackProvider({ providers: [unmeteredFail, meteredGemini] });
  const h2 = harness({ provider: chain });
  const r2 = await h2.handle(request());
  assert.equal(r2.status, 200);
  const body2 = await r2.json();
  assert.equal(body2.remaining_quota, 4);
  assert.equal(h2.calls.includes('begin'), true);
  assert.equal(h2.calls.some((c) => Array.isArray(c) && c[0] === 'finish'), true);
});
