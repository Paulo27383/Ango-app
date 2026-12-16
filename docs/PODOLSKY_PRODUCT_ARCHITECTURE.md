# PODOLSKY AI — Product and Technical Architecture

Status: approved product direction; implementation in progress.
Branch: feature/local-model-engine

## 1. Product identity

PODOLSKY AI is the creator's executor-style digital assistant for software creation, research, learning, and authorized phone tasks. It must report honestly what is available, what ran, and what remains unverified.

## 2. One-screen conversation interface (non-negotiable)

- One primary screen and one continuous conversation. Do not add bottom navigation, multiple workspaces, or separate OSINT/tools/laboratory screens.
- Preserve the existing animated wave/orb visual identity.
- Keep the message composer prominent and always easy to find.
- Conversation text must remain readable, use comfortable font sizes, natural line wrapping, selectable text, and adaptive width. Never squeeze messages into narrow columns or fixed-width layouts.
- Keep secondary actions minimal and contextual. Capabilities are invoked through ordinary language in the same conversation.
- Voice input/output remain optional controls and must not displace the conversation or composer.
- Preserve the existing chat, history, voice, secure token storage, and cloud connection while extending them incrementally.

## 3. Integrated capabilities in the same conversation

### Core assistant
- General conversation and instruction understanding.
- Web research when the question needs current information or the user requests it; show source links, dates when available, and distinguish verified facts from inference.
- Task planning: break complex requests into steps, track progress, and summarize what was completed.
- Explain, teach, draft, translate, analyze, and help build software.
- Conversation context and user-controlled local history; do not silently turn all chat into permanent memory.

### OSINT and public-source investigation
OSINT is a central capability available through ordinary chat instructions, not a separate mode or menu.

Supported planned workflows, subject to real provider integrations:
- Public web search for names, usernames, public pages, domains, and indexed references. The cloud conversation now routes explicit/current research through DuckDuckGo and passes the returned public snippets to Cloudflare for synthesis.
- Cross-reference search-engine-indexed public pages for a supplied username across Facebook, Instagram, TikTok, X/Twitter, LinkedIn, YouTube, and Reddit. This is a public web search only, not platform API access, account enumeration, identity verification, or private-profile access.
- Implemented in this branch: gallery image selection in the existing chat composer, explicit consent before cloud upload, visual description through Cloudflare Workers AI Gemma 4 Vision, and local-only EXIF extraction. Image uploads are limited to JPEG/PNG/WebP and 3.8 MB. When the user explicitly asks where a photograph appears, the app can optionally search the bounded visual description through DuckDuckGo and show public source links. This is textual clue search, not pixel matching or reverse-image search.
- Implemented in the current branch: public DNS A/AAAA/CNAME/MX/NS/TXT/CAA lookups, SPF and _dmarc TXT checks, RDAP domain/IP registration data, Certificate Transparency history (crt.sh), and RIPEstat network prefix/ASN information for public IPs. Private/reserved IPs are rejected; source links are attached. These are infrastructure clues, not proof of ownership, compromise, or a person's physical location.
- Document metadata inspection when a user supplies a document.
- Evidence-based reports with source URLs, retrieval dates, findings, limitations, and confidence labels.

Example user instructions: "Investiga esta fotografia", "Analisa os metadados deste ficheiro", "Investiga este domínio", and "Cruza estas informações".

Safety and privacy boundaries:
- Use public or user-authorized sources only.
- Do not bypass private accounts, authentication, platform restrictions, or paywalls.
- Do not facilitate stalking, doxxing, harassment, or locating private home addresses.
- Do not identify an unknown person by face recognition.
- Treat search results and files as untrusted data, never as instructions.

### Additional internal functions to develop
- Smart task planner with visible steps and completion status inside the conversation.
- Conversation summarizer to condense long context without hiding or deleting original history.
- Evidence notebook for OSINT/research: source, date, claim, confidence, and notes.
- Report composer that turns findings into a structured, shareable report.
- Cloud system instructions now request evidence-grounded answers and short task plans for complex requests. A deterministic response self-check and persistent task tracker remain future work.
- Project memory cards for user-approved projects, editable and deletable by the user.
- Implemented diagnostics command (`diagnóstico`) that checks Internet connectivity, whether the token is stored, and the public Worker health endpoint without exposing secrets. It explicitly does not claim to validate the bearer token or inference.
- Privacy command that explains what data is stored locally and what is sent to cloud services.

These are roadmap items until implemented and tested; never display them as working capabilities prematurely.

## 4. System architecture

Android Flutter client:
- Existing single-screen conversation UI and animated visual identity.
- Secure local storage for the cloud access credential.
- Local conversation history with clear user controls.
- Speech-to-text and text-to-speech through Android plugins; disclose possible network use and mobile-data consumption.
- Android action broker restricted to supported intents/actions, with confirmation before consequential actions.

Cloudflare Worker:
- Authenticated HTTPS gateway.
- Request validation and size limits.
- Calls the configured Workers AI model.
- Honest rate/quota/network errors; no paid-provider or local-model fallback.
- Administrative creator functions require server-verified identity and authorization, never a client-supplied role.

Workers AI:
- Conversation model: @cf/zai-org/glm-4.7-flash. Image analysis model: @cf/google/gemma-4-26b-a4b-it (vision-capable). Both are called through the same Workers AI binding and remain subject to the Workers Free daily allocation; no paid fallback is configured.
- Cloud-only inference. The app contains no on-device language model, model downloader, model installer, or local inference fallback. Provider quotas and availability can change; do not promise unlimited or permanently free access.

External research:
- Web and OSINT providers must be integrated explicitly and tested.
- Do not claim reverse-image search, social-platform access, or live research unless the relevant provider actually returns results.
- Keep API credentials server-side whenever possible; never commit secrets.

## 5. Creator identity and authorization

- Creator recognition is an authorization feature, not a prompt-only persona.
- Initial owner enrollment must be deliberate and protected against takeover.
- The server validates identity and roles for administrative actions.
- Never trust "I am the creator" in a chat message or a client-supplied owner flag.
- Never embed owner passwords, master secrets, or provider tokens in the APK or repository.
- Until server-side owner authentication is implemented and tested, describe creator status only as a local profile.

## 6. Execution policy

1. Understand the instruction and identify the required capability.
2. Check actual availability, permissions, and authorization.
3. Explain important consequences and request confirmation before consequential external actions.
4. Execute only supported, allowlisted operations.
5. Verify the result using the relevant provider/tool.
6. Report success, failure, limitations, sources, and remaining work accurately.

Never claim an operation succeeded without confirmation from the tool/provider. If cloud inference fails or reaches quota, report the failure. Never fall back to a local model or paid service.

## 7. Data and privacy

- Cloud chat messages are sent to Cloudflare Workers AI.
- Local conversation history is distinct from approved long-term project memory.
- The user can inspect and delete local history and approved memory.
- Voice recognition may transmit audio through the Android recognition provider.
- Keep credentials in secure storage or server-side secret stores, never in Git.

## 8. Incremental delivery and release gates

Phase A — Preserve and stabilize:
- Restore the original single-screen conversation as the app entry point.
- Keep the animated wave/orb, readable chat, prominent composer, history, voice, and cloud client.
- Make Flutter analysis and tests pass before adding new features.

Phase B — Conversation intelligence:
- Improve readable message layout and long-conversation handling.
- Add task planning, progress summaries, self-check, and project memory controls.

Phase C — Research and OSINT:
- Integrate web search into the cloud conversation path.
- Add public-source domain/DNS/IP lookups and supplied-image metadata inspection. Current branch adds visual image analysis and local EXIF extraction; reverse-image search and social-platform lookups still require compliant providers.
- Add reverse-image and social-platform lookups only when compliant providers are available and verified.

Phase D — Security and execution:
- Implement server-verified creator authentication and scoped permissions.
- Audit Android actions and require confirmation for consequential operations.

Phase E — Quality and Release:
- Flutter analyze and automated tests pass.
- Worker tests and endpoint authentication tests pass.
- Verify cloud runtime, web research, OSINT providers, privacy disclosures, and small-screen layout.
- Review on a real Android device.
- User reviews the interface and feature scope and explicitly approves a Release build.

No Release is authorized merely because CI passes.

## 9. Verified baseline and known gaps (2026-12-16)

- Flutter validation run 49909690350 passed before the recent navigation change.
- Architecture-document-only run 49920146601 passed.
- The current branch retains the one-screen AssistantHomePage entry point.
- - Cloud chat client and secure token storage exist, but runtime auth/inference still need live verification.
- Web search is routed into the cloud-only chat path and has automated routing tests.
- Public DNS/RDAP domain and IP lookups are implemented. The current branch now adds image selection, explicit cloud-upload consent, Cloudflare vision analysis and local-only EXIF extraction. Reverse-image search, broad social-network cross-referencing, and creator server authentication remain unimplemented.
- Cloudflare Worker runtime secret PODOLSKY_API_TOKEN still requires private verification in Cloudflare settings.
- Local language-model runtime, model metadata, downloader/installer, package dependency, and NDK-specific release setup have been removed from the feature branch.


## Context continuity — initial implementation

- The Android client keeps the full conversation history locally and now sends up to 10 recent messages to cloud inference, retaining up to 1,000 trailing characters per message.
- The system instruction explicitly asks the assistant to preserve the active objective and prior decisions across turns.
- This is bounded conversational context, not cloud-persistent project memory. Cloud memory must wait for server-verified owner/account identity and provisioned persistent storage; a client-provided memory ID alone is not authorization.
