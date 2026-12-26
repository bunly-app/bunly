import { AnalysisContractError } from './analysis-contract.mjs';
import { coachFingerprint, readCoachInput, validateCoachOutput } from './coach-contract.mjs';

export const COACH_PROMPT_VERSION = 'bunly-coach-v1';
const errors = {
  invalid_input: [400, false], unauthenticated: [401, false], request_conflict: [409, false],
  quota_exceeded: [429, false], invalid_output: [502, false], unavailable: [503, true], timeout: [504, true],
};

function reply(body, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store' },
  });
}

function fail(id, code) {
  const [status, retryable] = errors[code] ?? errors.unavailable;
  return reply({ request_id: id, error: { code: errors[code] ? code : 'unavailable', retryable } }, status);
}

function wrapForLedger(output) {
  return { matches: [{ coach_v1: output }] };
}

function unwrapFromLedger(result) {
  if (!result || typeof result !== 'object' || !Array.isArray(result.matches) || !result.matches.length) {
    throw new AnalysisContractError('invalid_output');
  }
  const inner = result.matches[0]?.coach_v1;
  if (!inner || typeof inner !== 'object') throw new AnalysisContractError('invalid_output');
  return inner;
}

export function createCoachHandler({ authenticate, ledger, providers = [] }) {
  return async (request) => {
    let id = null;
    if (request.method !== 'POST') return fail(id, 'invalid_input');
    let owner;
    try { owner = await authenticate(request); } catch { return fail(id, 'unavailable'); }
    if (!owner) return fail(id, 'unauthenticated');
    let input;
    try { input = await readCoachInput(request); id = input.request_id; }
    catch { return fail(id, 'invalid_input'); }

    const ready = providers.filter((p) => Boolean(p?.ready?.()));
    if (!ready.length) return fail(id, 'unavailable');

    const unmetered = ready.filter((p) => p.quotaExempt === true);
    const metered = ready.filter((p) => p.quotaExempt !== true);

    if (unmetered.length > 0) {
      let lastCode = 'unavailable';
      for (const provider of unmetered) {
        try {
          const validated = validateCoachOutput(input.mode, await provider.coach(input));
          return reply({ request_id: id, mode: input.mode, data: validated, remaining_quota: null });
        } catch (error) {
          lastCode = error instanceof AnalysisContractError && ['invalid_output', 'timeout', 'unavailable'].includes(error.code)
            ? error.code : 'unavailable';
        }
      }
      if (!metered.length) return fail(id, lastCode);
    }

    let claim;
    try {
      const modelKey = metered.map((p) => p.model).join('|fallback:');
      const fingerprint = await coachFingerprint(input, `${COACH_PROMPT_VERSION}:${modelKey}`);
      claim = await ledger.begin(owner.id, id, fingerprint);
    } catch { return fail(id, 'unavailable'); }
    if (claim.status === 'processing') return reply({ request_id: id, status: 'processing', retry_after_ms: 1000 }, 202);
    if (claim.status === 'succeeded') {
      try {
        const replay = validateCoachOutput(input.mode, unwrapFromLedger(claim.result));
        return reply({ request_id: id, mode: input.mode, data: replay, remaining_quota: claim.remaining_quota });
      } catch { return fail(id, 'invalid_output'); }
    }
    if (claim.status === 'failed') return fail(id, claim.error_code);
    if (claim.status !== 'claimed') return fail(id, claim.status);

    let output = null;
    let providerError = 'unavailable';
    for (const provider of metered) {
      try {
        output = validateCoachOutput(input.mode, await provider.coach(input));
        providerError = null;
        break;
      } catch (error) {
        providerError = error instanceof AnalysisContractError && ['invalid_output', 'timeout', 'unavailable'].includes(error.code)
          ? error.code : 'unavailable';
      }
    }

    let committed;
    try {
      committed = await ledger.finish(
        owner.id,
        id,
        claim.generation,
        providerError ? null : wrapForLedger(output),
        providerError,
      );
    } catch { return fail(id, 'unavailable'); }
    if (committed.status === 'succeeded') {
      try {
        const unwrapped = validateCoachOutput(input.mode, unwrapFromLedger(committed.result));
        return reply({ request_id: id, mode: input.mode, data: unwrapped, remaining_quota: committed.remaining_quota });
      } catch { return fail(id, 'invalid_output'); }
    }
    if (committed.status === 'failed') return fail(id, committed.error_code);
    return fail(id, 'unavailable');
  };
}
