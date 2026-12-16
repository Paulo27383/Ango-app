import test from "node:test";
import assert from "node:assert/strict";
import worker from "../src/index.js";

const token = "test-token-that-is-at-least-thirty-two-characters";
function makeRequest(path, { method = "GET", body, auth = token } = {}) {
  const headers = {};
  if (auth !== null) headers.authorization = `Bearer ${auth}`;
  if (body !== undefined) headers["content-type"] = "application/json";
  return new Request(`https://podolsky.example${path}`, { method, headers, body: body === undefined ? undefined : JSON.stringify(body) });
}

test("health reports configured free-plan text and vision models without exposing secrets", async () => {
  const response = await worker.fetch(makeRequest("/health"), { PODOLSKY_API_TOKEN: token, AI: { run: async () => ({ response: "unused" }) } });
  const data = await response.json();
  assert.equal(response.status, 200);
  assert.equal(data.provider, "cloudflare-workers-ai");
  assert.equal(data.model, "@cf/zai-org/glm-4.7-flash");
  assert.equal(data.vision_model, "@cf/google/gemma-4-26b-a4b-it");
  assert.equal(JSON.stringify(data).includes(token), false);
});

test("chat rejects missing or invalid bearer tokens", async () => {
  const env = { PODOLSKY_API_TOKEN: token, AI: { run: async () => ({ response: "unused" }) } };
  const missing = await worker.fetch(makeRequest("/v1/chat/completions", { method: "POST", body: { messages: [{ role: "user", content: "Olá" }] }, auth: null }), env);
  const invalid = await worker.fetch(makeRequest("/v1/chat/completions", { method: "POST", body: { messages: [{ role: "user", content: "Olá" }] }, auth: "wrong-token" }), env);
  assert.equal(missing.status, 401);
  assert.equal(invalid.status, 401);
});

test("chat calls only the allowlisted text model and returns OpenAI-compatible output", async () => {
  let calledModel;
  let calledOptions;
  const env = { PODOLSKY_API_TOKEN: token, AI: { run: async (model, options) => { calledModel = model; calledOptions = options; return { response: "Olá! Sou a PODOLSKY." }; } } };
  const response = await worker.fetch(makeRequest("/v1/chat/completions", { method: "POST", body: { model: "ignored-client-model", messages: [{ role: "user", content: "Olá" }], max_tokens: 999 } }), env);
  const data = await response.json();
  assert.equal(response.status, 200);
  assert.equal(calledModel, "@cf/zai-org/glm-4.7-flash");
  assert.equal(calledOptions.max_tokens, 256);
  assert.equal(data.choices[0].message.content, "Olá! Sou a PODOLSKY.");
});

test("vision endpoint sends an image only to the allowlisted vision model", async () => {
  let calledModel;
  let calledOptions;
  const env = { PODOLSKY_API_TOKEN: token, AI: { run: async (model, options) => { calledModel = model; calledOptions = options; return { response: "A imagem mostra uma paisagem." }; } } };
  const image = "data:image/jpeg;base64,/9j/4AAQSkZJRgABAQAAAQABAAD/";
  const response = await worker.fetch(makeRequest("/v1/vision/analyze", { method: "POST", body: { prompt: "Descreve a imagem", image } }), env);
  const data = await response.json();
  assert.equal(response.status, 200);
  assert.equal(calledModel, "@cf/google/gemma-4-26b-a4b-it");
  assert.equal(calledOptions.messages[0].content[0].text, "Descreve a imagem");
  assert.equal(calledOptions.messages[0].content[1].image_url.url, image);
  assert.match(data.choices[0].message.content, /paisagem/);
});

test("vision endpoint rejects invalid image formats and oversized payloads before inference", async () => {
  let called = false;
  const env = { PODOLSKY_API_TOKEN: token, AI: { run: async () => { called = true; return { response: "unused" }; } } };
  const badFormat = await worker.fetch(makeRequest("/v1/vision/analyze", { method: "POST", body: { prompt: "Analisa", image: "data:image/svg+xml;base64,PHN2Zz4=" } }), env);
  const oversized = await worker.fetch(makeRequest("/v1/vision/analyze", { method: "POST", body: { prompt: "Analisa", image: `data:image/jpeg;base64,${"A".repeat(5_200_001)}` } }), env);
  assert.equal(badFormat.status, 400);
  assert.equal(oversized.status, 400);
  assert.equal(called, false);
});

test("vision endpoint requires authentication and valid prompt", async () => {
  const env = { PODOLSKY_API_TOKEN: token, AI: { run: async () => ({ response: "unused" }) } };
  const noAuth = await worker.fetch(makeRequest("/v1/vision/analyze", { method: "POST", body: { prompt: "Analisa", image: "data:image/jpeg;base64,/9j/" }, auth: null }), env);
  const noPrompt = await worker.fetch(makeRequest("/v1/vision/analyze", { method: "POST", body: { prompt: "", image: "data:image/jpeg;base64,/9j/" } }), env);
  assert.equal(noAuth.status, 401);
  assert.equal(noPrompt.status, 400);
});

test("free quota or provider errors fail closed without paid fallback", async () => {
  let calls = 0;
  const env = { PODOLSKY_API_TOKEN: token, AI: { run: async () => { calls += 1; throw new Error("quota"); } } };
  const response = await worker.fetch(makeRequest("/v1/chat/completions", { method: "POST", body: { messages: [{ role: "user", content: "Teste" }] } }), env);
  const data = await response.json();
  assert.equal(response.status, 503);
  assert.equal(calls, 1);
  assert.match(data.error.message, /daily quota/);
});

test("vision quota errors fail closed without paid fallback", async () => {
  const env = { PODOLSKY_API_TOKEN: token, AI: { run: async () => { throw new Error("quota"); } } };
  const response = await worker.fetch(makeRequest("/v1/vision/analyze", { method: "POST", body: { prompt: "Analisa", image: "data:image/jpeg;base64,/9j/" } }), env);
  assert.equal(response.status, 503);
});

test("chat rejects malformed or oversized message lists before inference", async () => {
  let called = false;
  const env = { PODOLSKY_API_TOKEN: token, AI: { run: async () => { called = true; return { response: "no" }; } } };
  const response = await worker.fetch(makeRequest("/v1/chat/completions", { method: "POST", body: { messages: [{ role: "system", content: "x".repeat(12001) }] } }), env);
  assert.equal(response.status, 400);
  assert.equal(called, false);
});

test("unknown routes are not exposed", async () => {
  const response = await worker.fetch(makeRequest("/admin"), {});
  assert.equal(response.status, 404);
});
