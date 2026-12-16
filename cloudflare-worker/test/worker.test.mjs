import test from "node:test";
import assert from "node:assert/strict";
import worker from "../src/index.js";

const token = "test-token-that-is-at-least-thirty-two-characters";

function makeRequest(path, { method = "GET", body, auth = token } = {}) {
  const headers = {};
  if (auth !== null) headers.authorization = `Bearer ${auth}`;
  if (body !== undefined) headers["content-type"] = "application/json";
  return new Request(`https://podolsky.example${path}`, {
    method,
    headers,
    body: body === undefined ? undefined : JSON.stringify(body),
  });
}

test("health reports the configured free-plan model without exposing secrets", async () => {
  const response = await worker.fetch(makeRequest("/health"), {
    PODOLSKY_API_TOKEN: token,
    AI: { run: async () => ({ response: "unused" }) },
  });
  const data = await response.json();
  assert.equal(response.status, 200);
  assert.equal(data.provider, "cloudflare-workers-ai");
  assert.equal(data.model, "@cf/zai-org/glm-4.7-flash");
  assert.equal(JSON.stringify(data).includes(token), false);
});

test("chat rejects missing or invalid bearer tokens", async () => {
  const env = { PODOLSKY_API_TOKEN: token, AI: { run: async () => ({ response: "unused" }) } };
  const missing = await worker.fetch(makeRequest("/v1/chat/completions", { method: "POST", body: { messages: [{ role: "user", content: "Olá" }] }, auth: null }), env);
  const invalid = await worker.fetch(makeRequest("/v1/chat/completions", { method: "POST", body: { messages: [{ role: "user", content: "Olá" }] }, auth: "wrong-token" }), env);
  assert.equal(missing.status, 401);
  assert.equal(invalid.status, 401);
});

test("chat calls only the allowlisted model and returns OpenAI-compatible output", async () => {
  let calledModel;
  let calledOptions;
  const env = {
    PODOLSKY_API_TOKEN: token,
    AI: { run: async (model, options) => {
      calledModel = model;
      calledOptions = options;
      return { response: "Olá! Sou a PODOLSKY." };
    } },
  };
  const response = await worker.fetch(makeRequest("/v1/chat/completions", {
    method: "POST",
    body: { model: "ignored-client-model", messages: [{ role: "user", content: "Olá" }], max_tokens: 999 },
  }), env);
  const data = await response.json();
  assert.equal(response.status, 200);
  assert.equal(calledModel, "@cf/zai-org/glm-4.7-flash");
  assert.equal(calledOptions.max_tokens, 256);
  assert.equal(data.choices[0].message.content, "Olá! Sou a PODOLSKY.");
});

test("chat rejects malformed or oversized message lists before inference", async () => {
  let called = false;
  const env = { PODOLSKY_API_TOKEN: token, AI: { run: async () => { called = true; return { response: "no" }; } } };
  const response = await worker.fetch(makeRequest("/v1/chat/completions", {
    method: "POST",
    body: { messages: [{ role: "system", content: "x".repeat(12001) }] },
  }), env);
  assert.equal(response.status, 400);
  assert.equal(called, false);
});

test("free quota or provider errors fail closed without paid fallback", async () => {
  let calls = 0;
  const env = {
    PODOLSKY_API_TOKEN: token,
    AI: { run: async () => { calls += 1; throw new Error("quota"); } },
  };
  const response = await worker.fetch(makeRequest("/v1/chat/completions", {
    method: "POST",
    body: { messages: [{ role: "user", content: "Teste" }] },
  }), env);
  const data = await response.json();
  assert.equal(response.status, 503);
  assert.equal(calls, 1);
  assert.match(data.error.message, /daily quota/);
});

test("unknown routes are not exposed", async () => {
  const response = await worker.fetch(makeRequest("/admin"), {});
  assert.equal(response.status, 404);
});
