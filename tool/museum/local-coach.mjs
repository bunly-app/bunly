// Small offline classifier. Training uses unrelated verbs, never the museum
// sentences. No provider, network, user text, expected issue or ID at inference.
import { createCoach } from "./coach.mjs";

export const version = "bunly-museum-knn-v1";
const verbs = [
  ["入る", "入って", "入ります", "入らない"],
  ["座る", "座って", "座ります", "座らない"],
  ["借りる", "借りて", "借ります", "借りない"],
  ["待つ", "待って", "待ちます", "待たない"],
  ["買う", "買って", "買います", "買わない"],
  ["飲む", "飲んで", "飲みます", "飲まない"],
  ["書く", "書いて", "書きます", "書かない"],
  ["開ける", "開けて", "開けます", "開けない"],
];
const examples = new Map([
  ["none", []],
  ["wrong_actor", []],
  ["te_form", []],
  ["polarity", []],
]);
for (const [plain, te, polite, negative] of verbs) {
  examples.get("none").push(te + "もいいですか", te + "もよろしいですか", te + "いいですか");
  for (const ending of ["ください", "いただけますか", "くれますか", "もらえますか"])
    examples.get("wrong_actor").push(te + ending);
  examples.get("te_form").push(plain + "もいいですか", polite + "もいいですか");
  examples.get("polarity").push(negative.slice(0, -1) + "くてもいいですか");
}

// Compare suffixes from the end so unrelated nouns and adverbs do not
// overwhelm the inflection at the verb boundary.
function vector(text) {
  const features = new Set();
  for (let end = text.length; end > 0; end--) {
    for (let n = 2; n <= Math.min(end, 4); n++) {
      features.add((text.length - end) + ":" + text.slice(end - n, end));
    }
  }
  return features;
}
const training = Array.from(examples, ([issue, phrases]) => [
  issue, phrases.map(vector),
]);
function similarity(a, b) {
  let matches = 0;
  for (const feature of b) if (a.has(feature)) matches++;
  return matches / Math.sqrt(a.size * b.size);
}

export function predict(sentence) {
  const text = sentence.replace(/[。?？]+$/u, "");
  const features = vector(text);
  const scores = training.map(([issue, rows]) => ({
    issue,
    score: Math.max(...rows.map((row) => similarity(features, row))),
  })).sort((a, b) => b.score - a.score);
  if (!features.size || scores[0].score < 0.4 ||
      scores[0].score - scores[1].score < 0.025)
    return { issue: "uncertain", move: "show_example", evidence: null };
  const issue = scores[0].issue;
  const evidence = issue === "none" ? null : text.slice(text.lastIndexOf("を") + 1);
  return { issue, move: issue === "none" ? "advance" : "retry", evidence };
}

export function localCoach(record) {
  return createCoach({
    infer: predict,
    approved: ["request", "permission", "form"],
    reserve: () => true, // Zero paid calls. The session cap still applies.
    record,
    model: version,
    prompt: "photo-suffix.v1",
  });
}
