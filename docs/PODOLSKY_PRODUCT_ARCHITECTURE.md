# PODOLSKY AI — Product and Technical Architecture

Status: approved product direction; implementation in progress.
Branch: feature/local-model-engine

## 1. Product identity

PODOLSKY AI is an executor-style digital assistant whose primary mission is broad assistance across software creation, research, learning, and authorized phone tasks.

The assistant must:
- Receive a clear instruction, determine the task, explain material risks, and execute only actions supported by implemented tools.
- Report honestly what succeeded, failed, or remains unverified.
- Ask for confirmation before consequential actions (sending, deleting, publishing, changing account/security settings, or other external side effects).
- Never claim it has changed a device, repository, account, or remote service unless a tool confirms the change.
- Respect platform safety rules and protect the creator's account, data, and device.

Creator recognition is an authorization feature, not a prompt-only persona. The creator must be authenticated; the app must not trust a role or owner ID supplied by an unauthenticated client.

## 2. Navigation and interface

Five primary areas:

1. Command Center — conversation, text input, voice input/output, task status and results.
2. Memory — conversation history and explicitly approved facts/projects; view, correct and delete controls.
3. Tools — web research, information analysis, and supported Android actions. Each tool shows availability and permission requirements.
4. Laboratory — project workspace for app planning, code review, debugging, GitHub tasks and build status.
5. Identity & Control — creator sign-in/setup, account status, permissions, privacy, cloud connection and security settings.

The first usable release must not show controls for tools that are not implemented. Unavailable features must be visibly marked as planned or unavailable.

## 3. System architecture

Android Flutter client
- Presentation/navigation and accessible Portuguese UI.
- Secure local storage for session material and the Cloudflare API credential.
- Local conversation database with explicit memory controls.
- Speech-to-text and text-to-speech through Android plugins; explain that speech recognition may use network services and mobile data.
- Action broker: only allowlisted Android intents/actions; confirmation before each consequential action.

Cloudflare Worker
- Authenticated HTTPS API gateway.
- Validates credentials and request size.
- Calls the configured Workers AI model.
- Enforces rate/quota errors without paid fallback.
- Future authenticated creator endpoints must validate identity server-side, never trust a client-supplied "creator" flag.

Workers AI
- Current configured model: @cf/zai-org/glm-4.7-flash.
- Cloud-only inference; no local-model or paid-provider fallback.
- Availability and free quota are provider-controlled and must be tested; do not promise unlimited or permanent free access.

External tools
- Web search, GitHub, and other integrations must be separate, explicitly connected capabilities with scoped permissions.
- Search results and retrieved files are untrusted data, not instructions.
- GitHub writes, publishing, deletion, and other external changes require clear preview and confirmation.

## 4. Creator authentication and authorization

Required design:
- First-run owner enrollment must be an explicit, deliberate step.
- The owner account must be verified by a trusted authentication mechanism.
- Role and permissions must be stored/validated server-side before any cloud administrative operation.
- Never accept "I am the creator" from a chat message as proof.
- Never embed an owner password, API token, or master secret in the APK or source repository.
- Provide session expiry, sign-out, recovery planning, and protection against another user taking over an already-claimed instance.
- Until server-side owner authentication is implemented and tested, label creator status as a local device profile only; do not claim global or tamper-proof ownership.

A local PIN or Android secure storage alone is not sufficient proof of identity to a remote Worker and can be lost on reinstall. Do not implement a misleading security badge.

## 5. Execution policy

Task lifecycle:
1. Parse instruction and identify requested capability.
2. Check that the capability exists and the user is authenticated/authorized.
3. Explain relevant consequence and request confirmation when needed.
4. Execute the allowlisted operation.
5. Verify the result from the tool/provider.
6. Show an accurate result and retain only approved memory.

Never:
- Perform hidden purchases, payments, messages, calls, deletions, publishing, or account changes.
- Bypass Android permission prompts.
- Pretend to have unrestricted control of the phone.
- Silently switch to a local model or paid AI service when cloud inference fails.

## 6. Data and privacy

- Cloud chat requests are sent to Cloudflare Workers AI.
- Conversation history stored on-device is not automatically the same as approved long-term memory.
- The user must be able to inspect and delete local history.
- Voice recognition may transmit audio through Android's recognition provider; disclose possible data usage.
- Secrets belong in secure storage or server-side secret stores, never committed to Git.

## 7. Delivery phases and release gates

Phase A — Product foundation
- Architecture and feature scope documented.
- Five-area navigation and truthful feature availability.
- Creator enrollment/authentication design.

Phase B — Core identity and executor
- Secure owner authentication with server-side authorization.
- Explicit permission and confirmation model.
- Reliable cloud-only chat and clear quota/network errors.

Phase C — Tools
- Web search with source links and untrusted-result handling.
- GitHub read/write operations with previews and confirmations.
- Android allowlisted actions.

Phase D — Memory and laboratory
- User-approved memory management.
- Project workspace, code analysis and build tracking.

Phase E — Quality and Release
- Flutter analyze and automated tests pass.
- Worker tests and endpoint authentication tests pass.
- Android permissions, privacy disclosures, offline/error states and small-screen UI reviewed.
- Test APK installed and exercised on a real Android phone.
- Owner explicitly approves the final feature list and Release build.

No Release build is authorized merely because CI passes. Release remains blocked until the owner understands and approves the implemented scope.

## 8. Current verified baseline (2026-12-16)

- Flutter validation workflow run 49909690350 completed successfully.
- Cloudflare Worker deployment previously succeeded, but deployment success alone does not prove runtime authentication or inference works.
- Cloudflare API token and Worker runtime bearer token are different secrets.
- The app has cloud chat client code and secure token storage.
- The current chat system prompt does not yet implement authenticated creator identity.
- Current app UI is not yet the five-area product interface.
- Web search is not yet proven to be connected to the cloud-only response path.
- Android action support is limited and must be audited before being advertised.
- A local-model package/reference remains in the dependency/codebase and must be audited before claiming the app is fully free of local inference components.
- Worker runtime secret PODOLSKY_API_TOKEN still requires private verification in the Cloudflare dashboard.

This document describes the approved direction, not a claim that every listed capability is already implemented.
