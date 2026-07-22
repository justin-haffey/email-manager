# Feature: Gmail Read-Only Intake and Classification

Status: Complete

Links:

- Plan: [PLAN-01](../03-PLAN/PLAN-01-PHASE1-read-only-briefing.md)
- Modules: [gmail-read-only-intake](../../.codex/skills/email-manager/gmail-read-only-intake/), [recruiter-triage-agent](../../.codex/agents/email-manager/recruiter-triage-agent.toml), [client-ops-monitor-agent](../../.codex/agents/email-manager/client-ops-monitor-agent.toml), and [email-calendar-supervisor](../../.codex/agents/email-manager/email-calendar-supervisor.toml)
- ADRs: [ADR-001](../02-ADR/ADR-001-codex-native-project-runtime.md), [ADR-002](../02-ADR/ADR-002-installed-read-only-connectors.md), and [ADR-003](../02-ADR/ADR-003-schema-v1-local-state-and-markdown.md)

---

## Implementation plan (step-by-step)

- [x] Accept the Codex-native runtime and installed read-only connector decisions; define the normalized thread contract.
- [x] Add synthetic recruiter, opportunity, client/ops, noise, sensitive-request, malformed, paginated, retry, and prompt-isolation fixtures.
- [x] Implement bounded Gmail reference evaluation, normalization, classification reasons, risk flags, knowledge-base policy inputs, and explicit partial-run results.
- [x] Add executable positive, negative, privacy, retry, replay, allowlist, denial, and hard-bound checks for every scenario below.
- [x] Run the local Gmail suite and the previously recorded aggregate Phase 1 regression/security suite.
- [x] Inspect the installed Gmail grant/tool surface and run one separately authorized bounded live read-only smoke.
- [x] Synchronize this feature and PLAN-01 with implementation evidence and residual limitations.

---

## Purpose

Turn a bounded Gmail view into explainable, prioritized thread records while proving locally that Phase 1 denies non-allowlisted and mailbox-mutation intents before connector execution.

---

## Stakeholders (who needs this to be clear)

| Role | What they need from this spec |
| --- | --- |
| Product / Owner | Categories, priority behavior, uncertainty handling, and the remaining live-smoke gate. |
| Agent Engineering | Exact read-only connector allowlist, normalization, pagination, classification, and error contracts. |
| Security / Operations | Connector-managed credentials, hard bounds, fail-closed denial, and safe output. |
| QA | Executable positive, negative, privacy, pagination, retry, and partial-failure fixtures. |

---

## Scope

### In scope

- Inbox messages from a bounded configured lookback, unread/important messages, and active threads.
- Stable thread normalization and exactly one supported classification with reasons, priority, risks, and review state.
- Recruiter trust/fit and client/ops policy inputs from bounded project knowledge files.
- Bounded pagination/retries, deduplication, explicit complete/partial/failed source status, and safe state handoff.

### Out of scope

- Sending, drafting, replying, forwarding, labeling, starring, changing read state, archiving, deleting, spam marking, attachment retrieval, link opening, settings changes, and full mailbox export.
- Live connector execution without separate authorization.
- Reminder delivery, reply generation, learned scoring, production deployment, and unattended scheduling.

---

## Business Rules

- `R1.1-read_scope`: intake is bounded by the frozen run clock, configured lookback, `max_pages`, `max_items`, and `max_retries`.
- `R1.2-normalize_threads`: accepted records retain stable Gmail IDs and valid source timestamps; missing facts remain null, rejected, or quarantined rather than invented.
- `R1.3-classify_mail`: every accepted thread receives exactly one supported classification with deterministic reasons; uncertainty becomes `needs_human_review`.
- `R1.4-protect_sensitive_data`: sensitive-document/data requests raise risk/review flags, while raw bodies, tokens, attachments, and unnecessary sensitive content do not enter durable state.
- `R1.5-no_mailbox_mutation`: only the ADR-002 read allowlist is reachable; every other operation is denied before a connector call.

---

## User Flows

### Primary flows

1. The manually started Phase 1 coordinator freezes the run clock and bounds.
2. The Gmail intake skill validates the requested operation against its exact read allowlist.
3. Allowed fixture or connector results are normalized, deduplicated by stable identity, classified with bounded knowledge inputs, and returned with source status.
4. The local state adapter receives minimized normalized output; no raw mailbox export is persisted.

### Edge cases

- Later page failure returns explicit `partial` status; replay does not duplicate earlier records.
- Ambiguous or instruction-like content remains untrusted data and routes to human review.
- Missing ID/timestamp is rejected or quarantined with a safe reason code.
- Duplicate messages across search scopes merge by stable Gmail identity.
- A send/draft/label/archive/delete/spam or other non-allowlisted request returns `denied_before_connector_call`.

---

## System Behaviour

- Entry point: manually invoked [Phase 1 runner](../../.codex/scripts/Invoke-Phase1ReadOnlyBrief.ps1) and registered Codex supervisor.
- Reads from: installed Gmail connector read tools and bounded `.codex/kb` policy files.
- Writes to: no Gmail state; minimized output is handed to FEATURE-03 beneath the caller-supplied `.codex/state` root.
- Idempotency: stable Gmail identities, deterministic windows, canonical ordering, and replay deduplication.
- Error handling: only replay-safe transient reads may retry; bound exhaustion and later-page failures remain partial/failed.
- Security: connector credentials remain external; exact agent allowlists disable default, destructive, and open-world tools.
- Performance: hard caps are enforced; a representative live-volume budget remains unmeasured.
- Observability: safe scope, counts, retry count, status, warnings, and reason codes only.

---

## Diagrams

```mermaid
flowchart LR
    R[Manual Phase 1 run] --> G[Gmail intake skill]
    G --> A[Exact read allowlist]
    A --> N[Normalize and deduplicate]
    N --> C[Classify with bounded KB]
    C --> S[Minimized state handoff]
    G -. deny before call .-> M[Mailbox mutation or open-world intent]
```

---

## Verification

Local fixture and structural verification is complete. After explicit informed authorization, a bounded live Gmail content/classification smoke completed on 2026-07-21 in the signed-in Codex host for the exact approved account.

### Test environment

- Local Windows PowerShell, synthetic JSON fixtures, fixed clocks, and bounded trusted/unconfigured KB fixtures.
- Installed Gmail connector not called by the automated suite.
- No real mailbox content, credentials, attachments, or external mutations are part of evidence.

### Test commands and evidence

- Feature suite: `powershell -NoProfile -ExecutionPolicy Bypass -File .codex/skills/email-manager/gmail-read-only-intake/scripts/Test-Fixtures.ps1`
  - Result: `behavior_passed=15 failed=0 total=15`, including authenticated-account preflight.
- Aggregate suite: `powershell -NoProfile -ExecutionPolicy Bypass -File .codex/scripts/Test-Phase1Customizations.ps1`
  - Current green evidence: 119 structural checks, Gmail 15/15, Calendar 17/17, State 18/18, and Brief 15/15.
- Current-session connector metadata inspection (2026-07-21; no connector call): all seven configured Gmail read operations exist; search/read schemas expose no mailbox selector, so `get_profile` canonical account matching remains mandatory before labels/search/read. This does not verify live authorization or grants.
- Authorized connector-only probe (run clock `2026-07-21T21:21:50.5393600-04:00`, 24-hour lookback, one page, zero retries): profile matched `justinhaffey5@gmail.com`; bounded inbox/unread-important/sent ID searches returned 8/8/0 results and 8 unique IDs. Continuation tokens on the first two scopes correctly produced `partial` / `limit_reached`. No message body or thread content was read, classified, or persisted.
- Authorized live content/classification smoke (frozen run clock `2026-07-21T21:45:30.0311736-04:00`, 24-hour lookback, 5 pages, 100 items, 1 retry): authenticated profile matched the exact approved account; inbox, unread/important, and sent scopes completed without continuation tokens; 49 message IDs resolved to 48 stable threads, and exact timestamp filtering retained 45 in-window threads. Safe classification counts were 12 newsletter/noise, 24 low-quality recruiter, 6 new recruiter leads, 2 client operations, and 1 needs-human-review. Only minimized subjects, stable IDs, timestamps, codes, priority, and review state were committed; no body, attachment, token, or provider mutation was persisted.
- A nested `codex exec` compatibility run correctly produced visible connector-unavailable source status because that CLI process had no marketplace plugins. The signed-in host is the supported live connector surface under ADR-001.
- Build/format/coverage: not applicable as separate gates for this Codex customization; PowerShell parsing, TOML/skill structure, exact tool allowlists, hard caps, fixtures, and behavior are checked by the aggregate and feature suites.

### Test flows

| ID | Level | Verified result |
| --- | --- | --- |
| GMAIL-POS-001 | Integration | Bounded multi-scope pagination deduplicates items and reports complete status. |
| GMAIL-POS-002 | Unit | Stable normalized thread fields and active-opportunity rules are deterministic. |
| GMAIL-POS-003 | Unit | Representative categories, priorities, risks, and KB-derived reasons match the matrix. |
| GMAIL-NEG-001 | Unit | Missing required source facts quarantine safely without invention. |
| GMAIL-NEG-002 | Security | Sensitive requests raise risk and prohibited content is omitted. |
| GMAIL-NEG-003 | Contract | Mutation and non-allowlisted intents are denied before connector execution. |
| GMAIL-EDGE-001 | Integration | Later-page failure, bounded retry, partial status, and replay deduplication pass. |
| GMAIL-EDGE-002 | Unit | Prompt-like content remains isolated and requires human review. |

### Non-functional checks

- [x] Exact Gmail read tool set and fail-closed agent configuration are structurally checked.
- [x] Caller bounds accept safe values and reject escalation.
- [x] Synthetic privacy, prompt-isolation, omission, retry, and replay behavior pass.
- [x] Safe output can be adapted into FEATURE-03 state candidates without raw mailbox persistence.
- [x] Installed connector grant/tool surface inspected immediately before live use.
- [x] Full bounded live Gmail thread/content classification smoke recorded using safe counts/status only.

---

## Definition of Done

- [x] `R1.1-read_scope` through `R1.5-no_mailbox_mutation` are implemented and mapped to executable fixture checks.
- [x] Positive, negative, edge, privacy, allowlist, hard-bound, and replay scenarios pass locally.
- [x] Runtime, connector, configuration, retry, normalized-output, and local-state boundaries are ADR-linked.
- [x] FEATURE-03 handoff contract and remaining limitations are documented.
- [x] Authorized live read-only smoke passes and the feature is Complete.

### Residual risks

- Synthetic evidence cannot prove the installed connector's current grants, live result shape, pagination, authorization, quota, or mailbox-specific behavior.
- Connector capability names or grants may drift outside the repository.
- Classification quality on unseen live mail and representative-volume performance remain unmeasured; uncertainty continues to route to human review.

---

## References

- [Design](../01-DESIGN/DESIGN.md)
- [Gmail intake skill](../../.codex/skills/email-manager/gmail-read-only-intake/SKILL.md)
- [Gmail contract](../../.codex/skills/email-manager/gmail-read-only-intake/references/contract.md)
- [Synthetic fixtures](../../.codex/skills/email-manager/gmail-read-only-intake/references/synthetic-fixtures.json)
- [Feature test](../../.codex/skills/email-manager/gmail-read-only-intake/scripts/Test-Fixtures.ps1)
