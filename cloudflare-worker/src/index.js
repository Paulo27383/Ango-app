const MODEL = "@cf/zai-org/glm-4.7-flash";
const VISION_MODEL = "@cf/google/gemma-4-26b-a4b-it";
const MAX_MESSAGES = 16;
const MAX_MESSAGE_CHARS = 12000;
const MAX_TOTAL_CHARS = 24000;
const MAX_OUTPUT_TOKENS = 256;
const MAX_IMAGE_DATA_URL_CHARS = 5_200_000;
const MAX_VISION_PROMPT_CHARS = 1600;

function json(data, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { "content-type": "application/json; charset=utf-8", "cache-control": "no-store" },
  });
}

function safeEqual(left, right) {
  if (typeof left !== "string" || typeof right !== "string" || left.length !== right.length) return false;
  let mismatch = 0;
  for (let i = 0; i < left.length; i += 1) mismatch |= left.charCodeAt(i) ^ right.charCodeAt(i);
  return mismatch === 0;
}

function validMessages(messages) {
  if (!Array.isArray(messages) || messages.length < 1 || messages.length > MAX_MESSAGES) return false;
  let total = 0;
  for (const message of messages) {
    if (!message || !["system", "user", "assistant"].includes(message.role)) return false;
    if (typeof message.content !== "string" || message.content.trim().length === 0) return false;
    if (message.content.length > MAX_MESSAGE_CHARS) return false;
    total += message.content.length;
    if (total > MAX_TOTAL_CHARS) return false;
  }
  return true;
}

function validImageDataUrl(value) {
  if (typeof value !== "string" || value.length > MAX_IMAGE_DATA_URL_CHARS) return false;
  return /^data:image\/(jpeg|png|webp);base64,[A-Za-z0-9+/]+={0,2}$/.test(value);
}

function unauthorized(request, env) {
  if (typeof env.PODOLSKY_API_TOKEN !== "string" || env.PODOLSKY_API_TOKEN.length < 32) {
    return json({ error: { message: "PODOLSKY server authentication is not configured." } }, 503);
  }
  const authorization = request.headers.get("authorization") || "";
  const suppliedToken = authorization.startsWith("Bearer ") ? authorization.slice(7) : "";
  if (!safeEqual(suppliedToken, env.PODOLSKY_API_TOKEN)) {
    return json({ error: { message: "Invalid API token." } }, 401);
  }
  return null;
}

async function handleChat(request, env) {
  let body;
  try { body = await request.json(); }
  catch { return json({ error: { message: "Invalid JSON body." } }, 400); }
  if (!validMessages(body.messages)) {
    return json({ error: { message: "Messages must contain 1–16 valid entries and stay within the request size limit." } }, 400);
  }

  const requestedTokens = Number.isInteger(body.max_tokens) ? body.max_tokens : 128;
  const maxTokens = Math.max(1, Math.min(requestedTokens, MAX_OUTPUT_TOKENS));
  const requestedTemperature = typeof body.temperature === "number" && Number.isFinite(body.temperature) ? body.temperature : 0.5;
  const temperature = Math.max(0, Math.min(requestedTemperature, 2));
  try {
    const result = await env.AI.run(MODEL, { messages: body.messages, max_tokens: maxTokens, temperature });
    const answer = result && typeof result.response === "string" ? result.response : "";
    if (!answer.trim()) return json({ error: { message: "The free inference service returned no text." } }, 503);
    return json({ id: "podolsky-cloud-completion", object: "chat.completion", model: MODEL, choices: [{ index: 0, message: { role: "assistant", content: answer }, finish_reason: "stop" }] });
  } catch {
    return json({ error: { message: "Free cloud inference is temporarily unavailable or its daily quota was reached. Try again after the quota resets." } }, 503);
  }
}

async function handleVision(request, env) {
  let body;
  try { body = await request.json(); }
  catch { return json({ error: { message: "Invalid JSON body." } }, 400); }
  if (typeof body.prompt !== "string" || !body.prompt.trim() || body.prompt.length > MAX_VISION_PROMPT_CHARS) {
    return json({ error: { message: "A short image-analysis prompt is required." } }, 400);
  }
  if (!validImageDataUrl(body.image)) {
    return json({ error: { message: "Image must be a valid JPEG, PNG, or WebP data URL within the size limit." } }, 400);
  }

  try {
    const result = await env.AI.run(VISION_MODEL, {
      messages: [{
        role: "user",
        content: [
          { type: "text", text: body.prompt.trim() },
          { type: "image_url", image_url: { url: body.image } },
        ],
      }],
      max_tokens: 384,
      temperature: 0.2,
    });
    const answer = result && typeof result.response === "string" ? result.response : "";
    if (!answer.trim()) return json({ error: { message: "The free vision service returned no analysis." } }, 503);
    return json({
      id: "podolsky-vision-completion",
      model: VISION_MODEL,
      choices: [{ index: 0, message: { role: "assistant", content: answer }, finish_reason: "stop" }],
    });
  } catch {
    return json({ error: { message: "Free image analysis is temporarily unavailable or the daily Workers AI quota was reached. No paid fallback is configured." } }, 503);
  }
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (url.pathname === "/health" && request.method === "GET") {
      return json({
        api_status: "ok",
        brain_status: "configured",
        provider: "cloudflare-workers-ai",
        model: MODEL,
        vision_model: VISION_MODEL,
        persistence: "disabled",
        billing_mode: "Workers Free plan only; no paid fallback",
      });
    }
    if (url.pathname !== "/v1/chat/completions" && url.pathname !== "/v1/vision/analyze") {
      return json({ error: { message: "Endpoint not found." } }, 404);
    }
    if (request.method !== "POST") return json({ error: { message: "Method not allowed." } }, 405);
    const authError = unauthorized(request, env);
    if (authError) return authError;

    if (url.pathname === "/v1/vision/analyze") return handleVision(request, env);
    return handleChat(request, env);
  },
};
