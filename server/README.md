# PODOLSKY inference server

This is a self-hosted, OpenAI-compatible starter server for the selected initial candidate, Qwen2.5-0.5B-Instruct. It runs on a server, not on the Android phone. It is a CPU-first reference deployment; generation may be slow and 6 GB RAM is a starting allocation, not a guarantee for every host.

## Run

1. Provision a Linux server with Docker and enough RAM/storage.
2. Create a strong random token on that server and export it as `PODOLSKY_API_TOKEN`.
3. Run `docker compose up -d --build`.
4. Wait for the model to download on the server; check `/health`.
5. Configure the Android release secret `PODOLSKY_API_BASE_URL` with the public HTTPS base URL of this service (reverse proxy with TLS required) and the matching `PODOLSKY_API_KEY` only for private testing.

Do not expose port 8000 directly to the public Internet. Put it behind HTTPS, rate limiting and a firewall. For a public Android release, do not embed a shared API token in the APK; add per-user authentication and a token-issuing gateway first. The app currently reads build-time constants, so a public client cannot keep a shared token secret.

## API

- `GET /health`
- `POST /v1/chat/completions` with Bearer authentication.

This starter does not include multi-user quotas, persistent conversation storage, model fine-tuning, streaming responses or vision/image input. Do not treat it as production hardened.
