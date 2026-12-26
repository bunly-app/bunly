import { AnalysisContractError, validateAnalysisOutput } from './analysis-contract.mjs';

export function createFallbackProvider({ providers, primary, fallback } = {}) {
  const chain = Array.isArray(providers)
    ? providers.filter(Boolean)
    : [primary, fallback].filter(Boolean);
  const readyProviders = () => chain.filter((provider) => Boolean(provider?.ready?.()));
  const unmeteredProviders = () => readyProviders().filter((provider) => provider.quotaExempt === true);
  const meteredProviders = () => readyProviders().filter((provider) => provider.quotaExempt !== true);

  return {
    get model() {
      const ready = readyProviders();
      if (!ready.length) return 'unconfigured';
      return ready.map((provider) => provider.model).join('|fallback:');
    },
    ready: () => readyProviders().length > 0,
    unmeteredProviders,
    meteredProviders,
    async analyze(input, candidates) {
      const ready = readyProviders();
      if (!ready.length) throw new AnalysisContractError('unavailable');
      const candidateSet = new Set(candidates.map((item) => item.id));
      for (let index = 0; index < ready.length; index++) {
        const provider = ready[index];
        const isLast = index === ready.length - 1;
        if (isLast) return provider.analyze(input, candidates);
        try {
          return validateAnalysisOutput(await provider.analyze(input, candidates), input, candidateSet);
        } catch {
          // Fall through to the next configured provider in the chain.
        }
      }
      throw new AnalysisContractError('unavailable');
    },
  };
}
