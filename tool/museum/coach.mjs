// Only reviewed fixture IDs may select a prompt. No client text reaches transport.
const samples = new Map([
  ["permission", ["写真を撮ってもいいですか。", "none", "advance"]],
  ["request", ["写真を撮ってください。", "wrong_actor", "retry"]],
  ["form", ["写真を撮るもいいですか。", "te_form", "retry"]],
]);
export function createCoach({
  infer,
  approved = [],
  reserve = () => false,
  record = () => {},
  model = "unspecified",
  prompt = "museum.v1",
  timeoutMs = 4000,
} = {}) {
  const jobs = new Map();
  let running = false;
  return async (input) => {
    const { sampleId, requestId, sceneId, turnId } = input;
    if (
      Object.keys(input).sort().join(",") !==
        "requestId,sampleId,sceneId,turnId" ||
      sceneId !== "museum.permission.v1" ||
      turnId !== "photo" ||
      !samples.has(sampleId) ||
      typeof requestId !== "string" ||
      !/^[a-f0-9]{32}$/.test(requestId)
    )
      throw Error("invalid");
    const existing = jobs.get(requestId);
    if (existing) {
      if (existing.id !== sampleId) throw Error("conflict");
      return existing.job;
    }
    const [sentence, issue, move] = samples.get(sampleId);
    const fallback = { source: "reference", issue, move };
    if (
      !infer ||
      !approved.includes(sampleId) ||
      running ||
      jobs.size >= 12 ||
      reserve() !== true
    )
      return fallback;
    running = true;
    const start = performance.now();
    let outcome = "invalid_result";
    let prediction = null;
    const signal = AbortSignal.timeout(Math.min(4000, timeoutMs));
    const job = (async () => {
      try {
        const answer = await Promise.race([
          infer(sentence, signal),
          new Promise((_, reject) =>
            signal.addEventListener("abort", () => reject(Error("timeout")), {
              once: true,
            }),
          ),
        ]);
        if (["none", "wrong_actor", "te_form", "uncertain", "polarity"].includes(answer?.issue) &&
            ["advance", "retry", "show_example"].includes(answer?.move)) {
          prediction = { issue: answer.issue, move: answer.move };
        }
        if (
          Object.keys(answer).sort().join(",") !== "evidence,issue,move" ||
          answer.issue !== issue ||
          answer.move !== move ||
          (issue === "none"
            ? answer.evidence !== null
            : typeof answer.evidence !== "string" ||
              !answer.evidence ||
              answer.evidence.length > 32 ||
              !sentence.includes(answer.evidence) ||
              !answer.evidence.includes(
                issue === "wrong_actor" ? "ください" : "撮る",
              ))
        )
          return fallback;
        outcome = "accepted";
        return { source: "model", issue, move };
      } catch (err) {
        outcome = signal.aborted
          ? "timeout"
          : err?.status === 429
            ? "quota"
            : err instanceof SyntaxError
              ? "invalid_json"
              : "provider_error";
        return fallback;
      } finally {
        running = false;
        record({
          request: requestId.slice(0, 8),
          model, prompt, prediction,
          durationMs: Number((performance.now() - start).toFixed(3)),
          outcome,
          source: outcome === "accepted" ? "model" : "reference",
        });
      }
    })();
    jobs.set(requestId, { id: sampleId, job });
    return job;
  };
}

// Opt-in injection only after owner verifies eligibility, quota and a persistent budget.
export function geminiAdapter(key, transport = fetch) {
  return async (sentence, signal) => {
    const response = await transport(
      "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent",
      {
        method: "POST",
        redirect: "error",
        signal,
        headers: { "x-goog-api-key": key, "content-type": "application/json" },
        body: JSON.stringify({
          contents: [
            {
              parts: [
                {
                  text:
                    "A museum visitor wants permission to take their own photo. Classify this Japanese answer. Return only JSON with issue (wrong_actor, te_form or none), move (retry or advance), evidence (exact problematic substring or null if correct). Answer: " +
                    sentence,
                },
              ],
            },
          ],
          generationConfig: {
            temperature: 0,
            responseMimeType: "application/json",
            maxOutputTokens: 512,
          },
        }),
      },
    );
    if (!response.ok)
      throw Object.assign(Error("provider"), { status: response.status });
    const result = await response.json();
    const candidate = result.candidates?.[0];
    if (candidate?.finishReason !== "STOP") throw Error("incomplete");
    return JSON.parse(candidate.content.parts.at(-1).text);
  };
}
