# PODOLSKY cloud brain — Cloudflare Workers AI

This Worker implements the OpenAI-compatible `POST /v1/chat/completions` endpoint expected by the Android app. It uses the Cloudflare Workers AI binding and the fixed model `@cf/zai-org/glm-4.7-flash`.

## Free-only setup

1. Create or use a Cloudflare account and remain on the **Workers Free** plan. Cloudflare advertises Workers AI with a daily free allocation of 10,000 Neurons. Usage beyond the free allocation is not served on Workers Free; do not upgrade to Workers Paid or add billing details.
2. In Cloudflare Dashboard, create a Worker from the GitHub repository `Paulo27383/Ango-app`, branch `feature/podolsky-cloud-brain-v1`, using this directory as the Worker root. Ensure the deployment reads `wrangler.toml`.
3. In the Worker settings, add a secret named `PODOLSKY_API_TOKEN`. Use a newly generated random secret of at least 32 characters. Do not commit it, paste it into source files, or share it in chat.
4. Deploy the Worker. The public URL should look like `https://podolsky-cloud-brain.<your-subdomain>.workers.dev`.
5. Check `GET /health`. Then configure the Android app with that HTTPS URL and the same secret in its remote-server settings.

If using Wrangler instead of the dashboard, deploy from this directory with `npx wrangler deploy` and set the secret with `npx wrangler secret put PODOLSKY_API_TOKEN`. Wrangler authentication is only for deployment; the Worker itself uses the built-in AI binding.

## Cost and quota safeguards

- No payment method or billing account is needed for the intended Workers Free setup.
- The model ID is fixed in source; the client cannot choose a different or paid model.
- Output is capped at 256 tokens and request size is bounded.
- There are no retries, paid-provider fallbacks, billing activation, or automatic upgrades.
- Cloudflare documents 10,000 free Neurons per day. When the free allocation or service capacity is exhausted, requests return HTTP 503 and can be retried after reset/availability returns.
- Never switch the Cloudflare account to Workers Paid for this project.

## Privacy

The Worker does not write prompts or responses to a database. Requests are processed by Cloudflare Workers AI. Do not send passwords, private keys, sensitive personal information, or data you do not have permission to share. The app's explicit memory-consent flow remains separate.

## Local tests

Run `npm test` from this directory. Tests use a mocked AI binding and do not contact Cloudflare or consume inference quota.
