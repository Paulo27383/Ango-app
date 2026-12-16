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
- `POST /v1/osint/reverse-image` with Bearer authentication, multipart field `file`, and explicit `consent=true`. Accepts JPEG, PNG, WEBP and GIF up to 8 MB.

Example endpoint: `https://SEU-DOMINIO/v1/osint/reverse-image` (the domain is supplied only after deploying the server behind HTTPS). The route returns JSON with match categories and public result URLs; it is not a direct Google URL.

## Optional reverse-image search

The Android app asks for consent every time before uploading a selected image. The API validates the consent field, media type, file signature and size, then calls Google Cloud Vision Web Detection. It returns exact/partial image matches, visually similar images, pages containing matches and web entities. A match is a lead for manual verification, not proof of identity, ownership, date or location.

To enable the provider:
1. Enable the Cloud Vision API in a Google Cloud project and configure billing.
2. Create a service account with the minimum permissions needed for Vision and download its JSON key securely.
3. Keep the key outside Git, for example at `server/secrets/google-vision.json`.
4. Start with the optional compose overlay: `docker compose -f docker-compose.yml -f docker-compose.vision.yml up -d --build`.

The overlay mounts that JSON file read-only at `/run/secrets/google-vision.json`. The API uses the `GOOGLE_APPLICATION_CREDENTIALS` environment variable. Never put the Google service-account key in the Android app or repository. The endpoint does not save uploads to application storage; multipart handling may temporarily buffer a file while the request is processed and it is discarded when processing ends. Google Cloud processes the image under the applicable Google Cloud terms.

This starter still lacks per-user authentication, quotas/rate limiting, persistent conversation storage, model fine-tuning and streaming responses. The shared build-time mobile token is only suitable for private testing and must not be used for a public release. Do not treat this server as production hardened.

## Validate locally

From the repository root, run `python3 -m py_compile server/app/main.py server/app/image_validation.py` and `PYTHONPATH=server python3 -m pytest -q server/tests` (install `pytest` first). The GitHub validation workflow runs the same checks.
