# PODOLSKY AI — Cloud Brain Architecture (draft)

## Current decision

The Transformer training stage is intentionally skipped. The randomly initialized
Transformer is not a usable conversational model, so the API must not silently
route user messages to it or present random output as intelligence.

This phase is design and local-code preparation only:
- no cloud deployment;
- no paid provider, billing account, or external service activation;
- no public release or publication;
- no model download or pretrained model;
- no persistent storage of conversation content until retention and consent are implemented.

## Target request flow

Android app -> HTTPS API gateway -> brain-provider interface -> approved inference engine

The Android app must never contain a server secret. Production authentication should
use per-user credentials or short-lived tokens issued by a gateway, not one shared
secret embedded in the APK.

## Provider contract

The backend should expose a provider-neutral interface with:
- `health()`: readiness and capability status, without exposing secrets;
- `generate(messages, options)`: validated chat request and generated response;
- explicit unavailable status when no engine is configured.

A provider is not considered ready merely because the API process is running.
The health response must distinguish API availability from brain readiness.

## Memory design — not enabled yet

When implemented, memory should be opt-in and user-scoped:
- store only information the user explicitly chooses to retain;
- separate short-lived conversation history from durable memory;
- record creation time, source, consent state, and expiry;
- provide export and deletion operations;
- enforce per-user access checks on every read and write;
- never use public OSINT results as personal memory automatically.

Do not persist raw uploaded images, access tokens, passwords, or sensitive identifiers.
Set a documented retention period before enabling any database writes.

## Learning design — not enabled yet

"Learning over time" must not mean silently changing model weights from every chat.
Use a review queue of user-approved, non-sensitive examples with provenance,
deduplication, quality checks, and an evaluation gate. A candidate update must be
tested against fixed held-out evaluations and be reversible before deployment.

## Web and OSINT boundary

Future search features may retrieve public pages and cite source URLs and retrieval
times. Respect site terms, rate limits, robots/access controls, and applicable law.
Do not bypass logins, scrape private profiles, infer a person's identity from a face,
or expose private addresses, routines, or real-time location. Similar images or
matching usernames are leads, not proof that accounts belong to the same person.

## Implementation sequence

1. Keep the existing API health endpoint honest: API up is not the same as brain ready.
2. Introduce a provider interface and a disabled-by-default provider state.
3. Define authenticated, user-scoped session and opt-in memory data models.
4. Add tests for authorization, isolation, deletion, retention, and unavailable-provider behavior.
5. Only after local validation, discuss a hosting option and costs. Deployment requires
   a separate explicit approval.

## Present limitations

No trained PODOLSKY model or configured inference provider is available in this branch.
Until a real provider is configured, chat generation must return a clear unavailable
response (503) rather than fabricated answers. The current image reverse-search route
also requires Google Cloud Vision credentials and explicit per-upload consent; it is
not active merely because the endpoint exists.
