import { AnalysisContractError } from './analysis-contract.mjs';

export const MAX_COACH_REQUEST_BYTES = 16384;
export const COACH_MODES = Object.freeze([
  'evaluate_writing',
  'grammar_qa',
  'explain_mistake',
  'dialogue_hint',
]);

const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const encoder = new TextEncoder();

function reject(code) {
  throw new AnalysisContractError(code);
}

function record(value) {
  return value !== null && typeof value === 'object' && !Array.isArray(value)
    && (Object.getPrototypeOf(value) === Object.prototype || Object.getPrototypeOf(value) === null);
}

function keysAre(value, required, optional = []) {
  return record(value) && required.every((key) => Object.hasOwn(value, key))
    && Object.keys(value).every((key) => required.includes(key) || optional.includes(key));
}

function validUnicode(text) {
  for (let i = 0; i < text.length; i++) {
    const unit = text.charCodeAt(i);
    if (unit >= 0xd800 && unit <= 0xdbff) {
      const next = text.charCodeAt(++i);
      if (!(next >= 0xdc00 && next <= 0xdfff)) return false;
    } else if (unit >= 0xdc00 && unit <= 0xdfff) return false;
  }
  return true;
}

function cleanString(value, minLen, maxLen, errorCode) {
  if (typeof value !== 'string' || !validUnicode(value)) reject(errorCode);
  const trimmed = value.replaceAll('\r\n', '\n').trim();
  const len = [...trimmed].length;
  if (len < minLen || len > maxLen) reject(errorCode);
  return trimmed;
}

function optionalString(obj, key, maxLen, errorCode) {
  if (!Object.hasOwn(obj, key) || obj[key] === undefined || obj[key] === null) return '';
  return cleanString(obj[key], 0, maxLen, errorCode);
}

export function validateCoachInput(payload) {
  if (!keysAre(payload, ['request_id', 'mode', 'locale', 'payload'])
    || typeof payload.request_id !== 'string' || !uuid.test(payload.request_id)
    || !COACH_MODES.includes(payload.mode)
    || payload.locale !== 'vi'
    || !record(payload.payload)) {
    reject('invalid_input');
  }

  const raw = payload.payload;
  let normalizedPayload;
  if (payload.mode === 'evaluate_writing') {
    if (!keysAre(
      raw,
      ['pattern', 'meaning_vi', 'prompt_vi', 'learner_sentence'],
      ['grammar_id', 'formula', 'reference_ja', 'is_voice'],
    )) {
      reject('invalid_input');
    }
    const grammarId = Object.hasOwn(raw, 'grammar_id') && raw.grammar_id !== undefined && raw.grammar_id !== null
      ? (() => {
          if (typeof raw.grammar_id !== 'string' || !uuid.test(raw.grammar_id)) reject('invalid_input');
          return raw.grammar_id.toLowerCase();
        })()
      : null;
    const isVoice = Object.hasOwn(raw, 'is_voice') && raw.is_voice !== undefined && raw.is_voice !== null
      ? (() => {
          if (typeof raw.is_voice !== 'boolean') reject('invalid_input');
          return raw.is_voice;
        })()
      : false;
    normalizedPayload = Object.freeze({
      ...(grammarId ? { grammar_id: grammarId } : {}),
      pattern: cleanString(raw.pattern, 1, 120, 'invalid_input'),
      meaning_vi: cleanString(raw.meaning_vi, 1, 300, 'invalid_input'),
      formula: optionalString(raw, 'formula', 300, 'invalid_input'),
      prompt_vi: cleanString(raw.prompt_vi, 1, 500, 'invalid_input'),
      learner_sentence: cleanString(raw.learner_sentence, 1, 1000, 'invalid_input'),
      reference_ja: optionalString(raw, 'reference_ja', 500, 'invalid_input'),
      is_voice: isVoice,
    });
  } else if (payload.mode === 'grammar_qa') {
    if (!keysAre(
      raw,
      ['pattern', 'meaning_vi', 'formula', 'question_vi'],
      ['grammar_id', 'usage_vi', 'learner_sentence'],
    )) {
      reject('invalid_input');
    }
    const grammarId = Object.hasOwn(raw, 'grammar_id') && raw.grammar_id !== undefined && raw.grammar_id !== null
      ? (() => {
          if (typeof raw.grammar_id !== 'string' || !uuid.test(raw.grammar_id)) reject('invalid_input');
          return raw.grammar_id.toLowerCase();
        })()
      : null;
    normalizedPayload = Object.freeze({
      ...(grammarId ? { grammar_id: grammarId } : {}),
      pattern: cleanString(raw.pattern, 1, 120, 'invalid_input'),
      meaning_vi: cleanString(raw.meaning_vi, 1, 300, 'invalid_input'),
      formula: cleanString(raw.formula, 1, 300, 'invalid_input'),
      usage_vi: optionalString(raw, 'usage_vi', 800, 'invalid_input'),
      question_vi: cleanString(raw.question_vi, 1, 500, 'invalid_input'),
      learner_sentence: optionalString(raw, 'learner_sentence', 1000, 'invalid_input'),
    });
  } else if (payload.mode === 'explain_mistake') {
    if (!keysAre(
      raw,
      ['pattern', 'prompt', 'chosen_answer', 'correct_answer'],
      ['grammar_id', 'meaning_vi', 'formula', 'base_explanation_vi'],
    )) {
      reject('invalid_input');
    }
    const grammarId = Object.hasOwn(raw, 'grammar_id') && raw.grammar_id !== undefined && raw.grammar_id !== null
      ? (() => {
          if (typeof raw.grammar_id !== 'string' || !uuid.test(raw.grammar_id)) reject('invalid_input');
          return raw.grammar_id.toLowerCase();
        })()
      : null;
    normalizedPayload = Object.freeze({
      ...(grammarId ? { grammar_id: grammarId } : {}),
      pattern: cleanString(raw.pattern, 1, 120, 'invalid_input'),
      meaning_vi: optionalString(raw, 'meaning_vi', 300, 'invalid_input'),
      formula: optionalString(raw, 'formula', 300, 'invalid_input'),
      prompt: cleanString(raw.prompt, 1, 1000, 'invalid_input'),
      chosen_answer: cleanString(raw.chosen_answer, 1, 500, 'invalid_input'),
      correct_answer: cleanString(raw.correct_answer, 1, 500, 'invalid_input'),
      base_explanation_vi: optionalString(raw, 'base_explanation_vi', 2000, 'invalid_input'),
    });
  } else {
    if (!keysAre(
      raw,
      ['scene_title', 'goal_vi', 'prompt_ja', 'sample_ja'],
      ['prompt_vi', 'learner_attempt'],
    )) {
      reject('invalid_input');
    }
    normalizedPayload = Object.freeze({
      scene_title: cleanString(raw.scene_title, 1, 120, 'invalid_input'),
      goal_vi: cleanString(raw.goal_vi, 1, 300, 'invalid_input'),
      prompt_ja: cleanString(raw.prompt_ja, 1, 500, 'invalid_input'),
      prompt_vi: optionalString(raw, 'prompt_vi', 500, 'invalid_input'),
      sample_ja: cleanString(raw.sample_ja, 1, 500, 'invalid_input'),
      learner_attempt: optionalString(raw, 'learner_attempt', 500, 'invalid_input'),
    });
  }

  return Object.freeze({
    request_id: payload.request_id.toLowerCase(),
    mode: payload.mode,
    locale: 'vi',
    payload: normalizedPayload,
  });
}

export async function readCoachInput(request) {
  const mediaType = request.headers.get('content-type')?.split(';', 1)[0].trim().toLowerCase();
  if (mediaType !== 'application/json' || !request.body) reject('invalid_input');
  const reader = request.body.getReader();
  const decoder = new TextDecoder('utf-8', { fatal: true });
  let bytes = 0;
  let json = '';
  try {
    while (true) {
      const chunk = await reader.read();
      if (chunk.done) break;
      bytes += chunk.value.byteLength;
      if (bytes > MAX_COACH_REQUEST_BYTES) reject('invalid_input');
      json += decoder.decode(chunk.value, { stream: true });
    }
    json += decoder.decode();
    return validateCoachInput(JSON.parse(json));
  } catch {
    try { await reader.cancel(); } catch { /* Preserve sanitized contract error. */ }
    reject('invalid_input');
  } finally {
    reader.releaseLock();
  }
}

export async function coachFingerprint(input, versionKey) {
  if (typeof versionKey !== 'string' || !versionKey.length) throw new TypeError('versionKey required');
  const bytes = encoder.encode(JSON.stringify([input.mode, input.payload, input.locale, versionKey]));
  const digest = await crypto.subtle.digest('SHA-256', bytes);
  return [...new Uint8Array(digest)].map((byte) => byte.toString(16).padStart(2, '0')).join('');
}

export function validateCoachOutput(mode, raw) {
  if (mode === 'evaluate_writing') {
    if (!keysAre(
      raw,
      ['meaning_ok', 'grammar_ok', 'naturalness_label', 'feedback_vi', 'issues_vi', 'improved_sentence_ja', 'improved_note_vi'],
    )) {
      reject('invalid_output');
    }
    if (typeof raw.meaning_ok !== 'boolean' || typeof raw.grammar_ok !== 'boolean') {
      reject('invalid_output');
    }
    if (!Array.isArray(raw.issues_vi) || raw.issues_vi.length > 8) {
      reject('invalid_output');
    }
    const issues = Object.freeze(raw.issues_vi.map((item) => cleanString(item, 1, 300, 'invalid_output')));
    return Object.freeze({
      meaning_ok: raw.meaning_ok,
      grammar_ok: raw.grammar_ok,
      naturalness_label: cleanString(raw.naturalness_label, 1, 80, 'invalid_output'),
      feedback_vi: cleanString(raw.feedback_vi, 1, 2500, 'invalid_output'),
      issues_vi: issues,
      improved_sentence_ja: cleanString(raw.improved_sentence_ja, 0, 500, 'invalid_output'),
      improved_note_vi: cleanString(raw.improved_note_vi, 0, 800, 'invalid_output'),
    });
  }
  if (mode === 'grammar_qa') {
    if (!keysAre(raw, ['answer_vi', 'examples', 'tip_vi'])) {
      reject('invalid_output');
    }
    if (!Array.isArray(raw.examples) || raw.examples.length > 5) {
      reject('invalid_output');
    }
    const examples = Object.freeze(raw.examples.map((item) => {
      if (!keysAre(item, ['ja', 'vi'])) reject('invalid_output');
      return Object.freeze({
        ja: cleanString(item.ja, 1, 300, 'invalid_output'),
        vi: cleanString(item.vi, 1, 300, 'invalid_output'),
      });
    }));
    return Object.freeze({
      answer_vi: cleanString(raw.answer_vi, 1, 3000, 'invalid_output'),
      examples,
      tip_vi: cleanString(raw.tip_vi, 0, 1000, 'invalid_output'),
    });
  }
  if (mode === 'explain_mistake') {
    if (!keysAre(raw, ['why_wrong_vi', 'remember_tip_vi'])) {
      reject('invalid_output');
    }
    return Object.freeze({
      why_wrong_vi: cleanString(raw.why_wrong_vi, 1, 2500, 'invalid_output'),
      remember_tip_vi: cleanString(raw.remember_tip_vi, 0, 1000, 'invalid_output'),
    });
  }
  if (mode === 'dialogue_hint') {
    if (!keysAre(raw, ['feedback_vi', 'suggested_ja', 'reading_note_vi'])) {
      reject('invalid_output');
    }
    return Object.freeze({
      feedback_vi: cleanString(raw.feedback_vi, 1, 2000, 'invalid_output'),
      suggested_ja: cleanString(raw.suggested_ja, 1, 400, 'invalid_output'),
      reading_note_vi: cleanString(raw.reading_note_vi, 0, 800, 'invalid_output'),
    });
  }
  reject('invalid_output');
}
