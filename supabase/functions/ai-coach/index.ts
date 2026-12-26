import { createGeminiCoachProvider, createOpenAiCoachProvider } from '../_shared/coach-provider.mjs';
import { createCoachHandler } from '../_shared/coach-service.mjs';
import { createSupabaseAnalysisPorts } from '../_shared/supabase-analysis.mjs';

const ports = createSupabaseAnalysisPorts({
  url: Deno.env.get('SUPABASE_URL') ?? 'http://127.0.0.1:54321',
  anonKey: Deno.env.get('SUPABASE_ANON_KEY') ?? '',
  serviceKey: Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '',
  approvedIds: [],
});
const openAiBaseUrl = Deno.env.get('OPENAI_BASE_URL') ?? '';
const openAiApiKey = Deno.env.get('OPENAI_API_KEY') ?? '';
const openaiPrimary = createOpenAiCoachProvider({
  baseUrl: openAiBaseUrl,
  apiKey: openAiApiKey,
  model: Deno.env.get('OPENAI_MODEL') ?? '',
});
const openaiSecondary = createOpenAiCoachProvider({
  baseUrl: openAiBaseUrl,
  apiKey: openAiApiKey,
  model: Deno.env.get('OPENAI_FALLBACK_MODEL') ?? '',
});
const geminiCoach = createGeminiCoachProvider({
  apiKey: Deno.env.get('GEMINI_API_KEY') ?? '',
  freeTierConfirmed: Deno.env.get('GEMINI_FREE_TIER_CONFIRMED') === 'true',
});

Deno.serve(createCoachHandler({
  authenticate: ports.authenticate,
  ledger: ports.ledger,
  providers: [openaiPrimary, openaiSecondary, geminiCoach],
}));
