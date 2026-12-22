import test from "node:test";
import assert from "node:assert/strict";
import { museumServer } from "./server.mjs";
import { createCoach, geminiAdapter } from "./coach.mjs";
import { localCoach, predict, version } from "./local-coach.mjs";

const p = {
  v: 1,
  scene: "museum.permission.v1",
  run: "a".repeat(32),
  next: "flash",
  revision: 1,
  branch: "direct_permission",
  hintUsed: false,
};
const q = {
  sceneId: p.scene,
  turnId: "photo",
  sampleId: "request",
  requestId: p.run,
};
test("USB handoff isolates runs, enforces expiry, single claim, cancel and input fields", async (t) => {
  let now = 0;
  const server = museumServer({ clock: () => now });
  await new Promise((r) => server.listen(0, "127.0.0.1", r));
  t.after(() => server.close());
  const url = "http://127.0.0.1:" + server.address().port;
  const post = async (path, data, origin = url) => {
    const r = await fetch(url + "/" + path, {
      method: "POST",
      headers: { origin, "content-type": "application/json" },
      body: JSON.stringify(data),
    });
    return [r.status, await r.text()];
  };
  for (const extra of [
    { v: 2 },
    { text: "private" },
    { next: "photo" },
    { revision: 2 },
  ]) {
    assert.equal((await post("publish", { ...p, ...extra }))[0], 400);
  }
  assert.equal((await post("publish", p, "https://invalid.example"))[0], 403);
  assert.equal((await fetch(url + "/.env")).status, 404);
  const logo = await fetch(url + "/bunly.png");
  assert.equal(logo.status, 200);
  assert.equal(logo.headers.get("content-type"), "image/png");
  assert.equal((await fetch(url + "/assets/data/grammar.json")).status, 404);
  const [status, code] = await post("publish", p);
  assert.equal(status, 200);
  assert.equal((await post("publish", p))[1], code);
  assert.equal((await post("status", { code }))[1], "waiting");
  const b = {
    ...p,
    run: "b".repeat(32),
    branch: "repaired_request",
    revision: 2,
  };
  const [, other] = await post("publish", b);
  assert.notEqual(code, other);
  assert.deepEqual(JSON.parse((await post("claim", { code: other }))[1]), b);
  assert.equal((await post("claim", { code: other }))[0], 409);
  assert.equal((await post("status", { code: other }))[1], "received");
  assert.equal((await post("cancel", { code: other }))[0], 409);
  now = 120001;
  assert.equal((await post("claim", { code }))[1], "expired");
  const [, fresh] = await post("publish", p);
  assert.equal((await post("cancel", { code: fresh }))[1], "cancelled");
  assert.equal((await post("claim", { code: fresh }))[1], "expired");
  assert.equal((await post("coach", { ...q, text: "private" }))[0], 400);
  assert.equal(JSON.parse((await post("coach", q))[1]).source, "reference");
  const progress = {
    ...p, run: "c".repeat(32), v: 2, flashHelp: true, flashRetry: true,
  };
  for (const extra of [
    { v: 1 }, { flashHelp: "true" }, { flashRetry: null },
    { flashHelp: false, flashRetry: false }, { draft: "private" },
  ]) {
    assert.equal((await post("publish", { ...progress, ...extra }))[0], 400);
  }
  const [, resume] = await post("publish", progress);
  const claim = { code: resume, claimId: "d".repeat(32) };
  assert.equal((await post("claim", { ...claim, claimId: "bad" }))[0], 400);
  assert.equal((await post("claim", { ...claim, text: "private" }))[0], 400);
  assert.equal((await post("claim", claim))[0], 200); // Simulate lost body.
  assert.equal((await post("status", { code: resume }))[1], "waiting");
  assert.equal((await post("cancel", { code: resume }))[0], 409);
  const receipt = { claimId: claim.claimId };
  assert.equal((await post("confirm", claim))[0], 400);
  assert.equal((await post("confirm", receipt, "https://invalid.example"))[0], 403);
  assert.equal((await post("confirm", { claimId: "e".repeat(32) }))[0], 410);
  now += 90000;
  assert.deepEqual(JSON.parse((await post("claim", claim))[1]), progress);
  assert.equal((await post("confirm", receipt))[1], "received");
  assert.equal((await post("confirm", receipt))[1], "received");
  assert.equal((await post("status", { code: resume }))[1], "received");
  assert.equal((await post("claim", claim))[0], 409);
  assert.equal((await post("claim", { ...claim, claimId: "e".repeat(32) }))[0], 409);
  assert.equal((await post("claim", { code: resume }))[0], 409);
  assert.equal((await post("cancel", claim))[0], 400);
  now += 30001;
  assert.equal((await post("claim", claim))[1], "expired");
  assert.equal((await post("confirm", receipt))[0], 410);
});

test("local inference selects only fixture IDs and records sanitized outcomes", async () => {
  const events = [];
  const coach = localCoach((e) => events.push(e));
  await assert.rejects(coach({ ...q, text: "private" }));
  await assert.rejects(coach({ ...q, sampleId: "other" }));
  assert.equal(predict("こんにちは。").issue, "uncertain");
  for (let i = 0; i < 13; i++) {
    const sampleId = ["permission", "request", "form"][i % 3];
    const input = { ...q, sampleId, requestId: i.toString(16).padStart(32, "0") };
    const r = await coach(input);
    assert.equal(r.source, i < 12 ? "model" : "reference");
    assert.equal(r.issue, ["none", "wrong_actor", "te_form"][i % 3]);
    assert.deepEqual(await coach(input), r);
  }
  assert.equal(events.length, 12);
  assert.ok(events.every((e) => e.model === version && e.outcome === "accepted" &&
    e.request.length === 8 && e.prediction.issue && e.durationMs >= 0));
  assert.doesNotMatch(JSON.stringify(events), /写真|private|evidence/);
});
test("provider disabled by default, strict sample IDs, idempotent retries", async () => {
  const result = { issue: "wrong_actor", move: "retry", evidence: "ください" };
  let calls = 0;
  const infer = async (s) => {
    assert.equal(s, "写真を撮ってください。");
    calls++;
    return result;
  };
  assert.equal((await createCoach({ infer })(q)).source, "reference");
  assert.equal(calls, 0);
  const evaluate = createCoach({
    infer,
    approved: ["request"],
    reserve: () => true,
  });
  await assert.rejects(evaluate({ ...q, text: "private" }));
  await assert.rejects(evaluate({ ...q, sampleId: "unknown" }));
  const a = await Promise.all([evaluate(q), evaluate(q)]);
  assert.equal(a[0].source, "model");
  assert.equal(calls, 1);
  await assert.rejects(evaluate({ ...q, sampleId: "form" }));
  for (const response of [
    { ...result, evidence: "invalid" },
    { ...result, move: "advance" },
    { ...result, extra: true },
    null,
  ]) {
    const checked = createCoach({
      infer: async () => response,
      approved: ["request"],
      reserve: () => true,
    });
    assert.equal((await checked(q)).source, "reference");
  }
});
test("provider 429, timeout and malformed JSON show reference only", async () => {
  for (const transport of [
    async () => new Response("", { status: 429 }),
    async () => {
      throw Error("timeout");
    },
    async () => new Response("bad"),
  ]) {
    const evaluate = createCoach({
      infer: geminiAdapter("fake", transport),
      approved: ["request"],
      reserve: () => true,
    });
    assert.equal((await evaluate(q)).source, "reference");
  }
});

test("late reply cannot replace fallback or trigger overlapping calls", async () => {
  const events = [];
  let calls = 0;
  const run = createCoach({
    infer: async () => {
      calls++;
      await new Promise((resolve) => setTimeout(resolve, 50));
      return { issue: "wrong_actor", move: "retry", evidence: "ください" };
    },
    approved: ["request"],
    reserve: () => true,
    record: (e) => events.push(e),
    timeoutMs: 5,
  });
  const first = run(q);
  assert.equal(
    (await run({ ...q, requestId: "b".repeat(32) })).source,
    "reference",
  );
  assert.equal((await first).source, "reference");
  await new Promise((resolve) => setTimeout(resolve, 65));
  assert.equal((await run(q)).source, "reference");
  assert.equal(calls, 1);
  assert.equal(events.length, 1);
  assert.equal(events[0].outcome, "timeout");
  assert.equal(events[0].request.length, 8);
  assert.ok(!JSON.stringify(events).includes("ください"));
});

test("foreign origin, extra fields and repeated guessing cannot consume a ticket", async (t) => {
  const server = museumServer();
  await new Promise((r) => server.listen(0, "127.0.0.1", r));
  t.after(() => server.close());
  const url = "http://127.0.0.1:" + server.address().port;
  const send = async (path, body, origin = url) =>
    fetch(url + "/" + path, {
      method: "POST",
      headers: { "content-type": "application/json", origin },
      body: JSON.stringify(body),
    });
  const code = await (await send("publish", p)).text();
  assert.equal(
    (await send("claim", { code }, "https://invalid.example")).status,
    403,
  );
  assert.equal((await send("claim", { code, text: "private" })).status, 400);
  for (let i = 0; i < 8; i++)
    assert.equal(
      await (await send("claim", { code: "00000000" })).text(),
      "expired",
    );
  assert.equal((await send("claim", { code })).status, 429);
});
