# PODOLSKY cloud brain — Cloudflare Workers AI

This Worker implements the OpenAI-compatible `POST /v1/chat/completions` endpoint expected by the Android app. It uses the Cloudflare Workers AI binding and the fixed model `@cf/zai-org/glm-4.7-flash`.

## Free-only setup

1. Keep the Cloudflare account on the Workers Free plan. Do not upgrade or add billing details.
2. Deploy this directory as the Worker root and ensure `wrangler.toml` is used.
3. In Cloudflare Worker settings, create a secret named `PODOLSKY_API_TOKEN` with a random value of at least 32 characters. Never commit or share it.
4. Deploy the Worker and check `GET /health`.
5. Configure the Android app with the HTTPS Worker URL and the same secret in its secure remote-server settings.

## Safeguards

- Fixed model; client cannot select another model.
- Output capped at 256 tokens and bounded request size.
- No retries, paid-provider fallback, billing activation, or automatic upgrades.
- Free quota exhaustion returns HTTP 503.
- Prompts and responses are not written to a database by this Worker.

## Tests

Run `npm test` from this directory. Tests mock the AI binding and do not consume inference quota.
