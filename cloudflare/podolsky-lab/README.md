# PODOLSKY Social Phishing Lab — Cloudflare deployment

This is an explicitly labelled awareness-training environment. It does not imitate an official login page, authenticate users, collect form values, or store passwords. It records only page-open, interaction, and simulated-submit events.

## 1. Create the KV namespace

In the Cloudflare dashboard, open **Workers & Pages → KV → Create namespace**. Name it `PODOLSKY_EVENTS`. Copy the namespace ID.

Edit `cloudflare/podolsky-lab/wrangler.toml` and replace `REPLACE_WITH_CLOUDFLARE_KV_NAMESPACE_ID` with that exact ID.

## 2. Create GitHub Actions secrets

In the repository settings, open **Secrets and variables → Actions** and add:

- `CLOUDFLARE_API_TOKEN`: a Cloudflare API token with permission to edit/deploy Workers and manage Worker secrets.
- `CLOUDFLARE_ACCOUNT_ID`: the Cloudflare account ID.
- `PODOLSKY_LAB_ADMIN_TOKEN`: a long random private token used only to read the event dashboard. Do not put it in the app or share it.

## 3. Deploy

Open **Actions → Deploy PODOLSKY Social Phishing Lab → Run workflow** on branch `feature/podolsky-osint-only`.

After a successful deployment, Cloudflare assigns a `workers.dev` address. The training pages are:

- `https://YOUR-WORKER.workers.dev/lab/facebook`
- `https://YOUR-WORKER.workers.dev/lab/instagram`
- `https://YOUR-WORKER.workers.dev/health`

The event API is `POST /api/events`. The private event list is `GET /api/events` with header `Authorization: Bearer YOUR_ADMIN_TOKEN`.

Events expire after 14 days. No IP address, password, email, phone number, or typed field content is stored. Share training links only with participants who have been informed that this is an exercise.
