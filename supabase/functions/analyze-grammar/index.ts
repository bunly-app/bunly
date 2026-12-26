import { createAnalysisHandler } from '../_shared/analysis-service.mjs';
import { createFallbackProvider } from '../_shared/fallback-provider.mjs';
import { createGeminiFreeProvider } from '../_shared/gemini-free.mjs';
import { createOpenAiCompatibleProvider } from '../_shared/openai-compatible.mjs';
import { createSupabaseAnalysisPorts } from '../_shared/supabase-analysis.mjs';

// Supabase supplies its local server credentials. Provider keys stay server-side.
const ports = createSupabaseAnalysisPorts({
  url: Deno.env.get('SUPABASE_URL') ?? 'http://127.0.0.1:54321',
  anonKey: Deno.env.get('SUPABASE_ANON_KEY') ?? '',
  serviceKey: Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '',
  approvedIds: JSON.parse(Deno.env.get('BUNLY_APPROVED_GRAMMAR_IDS') ?? '[]'),
});
const openAiBaseUrl = Deno.env.get('OPENAI_BASE_URL') ?? '';
const openAiApiKey = Deno.env.get('OPENAI_API_KEY') ?? '';
const openaiPrimary = createOpenAiCompatibleProvider({
  baseUrl: openAiBaseUrl,
  apiKey: openAiApiKey,
  model: Deno.env.get('OPENAI_MODEL') ?? '',
});
const openaiSecondary = createOpenAiCompatibleProvider({
  baseUrl: openAiBaseUrl,
  apiKey: openAiApiKey,
  model: Deno.env.get('OPENAI_FALLBACK_MODEL') ?? '',
});
const geminiProvider = createGeminiFreeProvider({
  apiKey: Deno.env.get('GEMINI_API_KEY') ?? '',
  freeTierConfirmed: Deno.env.get('GEMINI_FREE_TIER_CONFIRMED') === 'true',
});
const provider = createFallbackProvider({
  providers: [openaiPrimary, openaiSecondary, geminiProvider],
});
Deno.serve(createAnalysisHandler({ ...ports, provider }));
