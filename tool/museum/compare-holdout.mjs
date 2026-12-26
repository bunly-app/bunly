// Run after evaluate_cases.dart. Only project fixtures are model input.
// Neither the expected label nor the rule result is passed to predict().
import { readFileSync } from "node:fs";
import { predict, version } from "./local-coach.mjs";

const rules = new Map(readFileSync(0, "utf8").trim().split(/\r?\n/).map((line) => {
  const [id, move, issue] = line.trim().split(/\s+/);
  return [id, { move, issue }];
}));
const rows = readFileSync(new URL("../../documents/planning/bunly-72h/cases.csv", import.meta.url), "utf8")
  .trim().split(/\r?\n/).map((line) => line.split(","))
  .filter((row) => row[1] === "holdout" && row[2] === "coach");
if (rows.length !== 12 || rows.some(([id]) => !rules.has(id)))
  throw Error("Pipe the output of evaluate_cases.dart to compare-holdout.mjs");
console.log("id,version,engine,predicted_move,predicted_issue,latency_ms,valid_json,fallback_reason,human_accept,rule_move,rule_issue,expected_move,expected_issue");
for (const [id, , , , input, move, issue] of rows) {
  const start = performance.now();
  const prediction = predict(input);
  const ms = (performance.now() - start).toFixed(3);
  const raw = JSON.parse(JSON.stringify(prediction));
  const valid = ["advance", "retry", "show_example"].includes(raw.move) &&
    ["none", "wrong_actor", "te_form", "polarity", "uncertain"].includes(raw.issue) &&
    (raw.evidence === null || (raw.evidence.length <= 32 && input.includes(raw.evidence)));
  const reason = !valid ? "invalid" : raw.issue === "uncertain" ? "abstain"
    : raw.issue !== issue || raw.move !== move ? "mismatch" : "";
  const rule = rules.get(id);
  console.log([id, version, "local", raw.move, raw.issue, ms, valid, reason, "",
    rule.move, rule.issue, move, issue].join(","));
}
