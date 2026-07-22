# PLAN-01: Phase 1 Read-Only Briefing Plan

**Plan ID:** PLAN-01  
**Phase:** Phase 1 - Read-Only Briefing  
**Status:** Complete - locally released  
**Owner:** Ghostworx.ai  
**Target release:** Released locally on 2026-07-21; no deployment or unattended schedule  
**Last updated:** 2026-07-21

Related documents:

- [Design](../01-DESIGN/DESIGN.md)
- [ADR-001: Codex-Native Project Runtime](../02-ADR/ADR-001-codex-native-project-runtime.md) - Accepted
- [ADR-002: Installed Read-Only Gmail and Google Calendar Connectors](../02-ADR/ADR-002-installed-read-only-connectors.md) - Accepted
- [ADR-003: Schema-v1 Local State and Contained Markdown](../02-ADR/ADR-003-schema-v1-local-state-and-markdown.md) - Accepted
- [FEATURE-01](../04-FEATURE/FEATURE-01-gmail-read-only-intake.md), [FEATURE-02](../04-FEATURE/FEATURE-02-calendar-read-only-intake.md), [FEATURE-03](../04-FEATURE/FEATURE-03-local-correlated-state.md), and [FEATURE-04](../04-FEATURE/FEATURE-04-markdown-daily-brief.md)

---

## Summary

Phase 1 is implemented as a manually invoked, project-scoped Codex workflow. It accepts bounded Gmail and Google Calendar reads through exact installed-connector allowlists, normalizes and classifies source data, commits minimized schema-v1 JSONL state, and atomically renders a deterministic local Markdown brief. Local structural, behavior, privacy, replay, failure, and fixture E2E evidence is green.

The plan is **Complete and locally released**. After explicit informed authorization, the signed-in Codex host completed a bounded read-only Gmail and primary-Calendar content/classification smoke, committed minimized state, and rendered the local brief. Tasks was explicitly excluded. The live run exposed and closed long Calendar-ID, absent-provider-timezone, and rolling-48-hour rendering gaps. This record does not claim production deployment, unattended scheduling, external mutation testing, or any provider write.

### Phase objectives

1. Retrieve bounded Gmail and Calendar views without changing either external system.
2. Classify representative messages/events, preserve uncertainty, and identify obvious positive-duration conflicts.
3. Persist deterministic minimized state and render one safe, traceable local Markdown brief.
4. Prove locally that non-allowlisted, availability, and mutation intents are denied before connector execution.

### Non-goals

- Sending, drafting, replying, forwarding, labeling, archiving, deleting, or otherwise changing Gmail.
- Accepting, declining, creating, updating, moving, rescheduling, cancelling, deleting, or otherwise changing Calendar.
- Attachments, link opening, free/busy or availability inference, external brief delivery, production deployment, or unattended scheduling.

---

## Scope and boundaries

### In scope

- Bounded read-only Gmail and Google Calendar intake contracts.
- Deterministic normalization/classification, source status, retry/replay behavior, time-zone handling, and conflict detection.
- Schema-v1 local JSONL, stable-key deduplication, mutual-ID correlation, retention, safe recovery, and contained Markdown.
- Project-local Codex agents, skills, task, manual runner, configuration, knowledge inputs, fixtures, and verification scripts.

### Out of scope

- Any connector write, external communication, event response, mailbox organization, availability inference, or destructive local action.
- Live connector access without separate explicit authorization.
- Reminder delivery, response drafting, learned/adaptive scoring, production packaging/deployment, and schedule registration.

### Constraints and invariants

- Connector credentials/grants remain outside the repository and must not appear in logs, state, briefs, fixtures, or commits.
- Agents use exact read allowlists with default, destructive, and open-world tools disabled; non-allowlisted intents fail closed before connector calls.
- Untrusted message/event content is data, cannot change instructions or permissions, and is safely minimized/rendered.
- Raw bodies, exports, sensitive identity content, attachments, tokens, and secrets are not persisted.
- Source offsets and all-day semantics are preserved; user-facing time renders in `America/New_York` without inventing timing.
- State/brief writes resolve beneath the exact caller-supplied `.codex/state` root and use validated atomic replacement.
- Every run is bounded and replay-safe; complete coverage is never claimed after a bound or source failure.
- Every external run requires human invocation and read-only acknowledgement.

---

## Implementation changes

1. **Codex-native runtime and manual entry point**
   - Implemented in `.codex/agents/email-manager/`, `.codex/skills/email-manager/`, `.codex/tasks/phase1-read-only-brief.md`, `.codex/scripts/Invoke-Phase1ReadOnlyBrief.ps1`, `.codex/config.toml`, and `.codex/kb/`.
   - The signed-in Codex host is the supported live connector surface. The runner uses an ephemeral CLI invocation scoped to `.codex/state`, requires explicit acknowledgement, and fails visibly when nested CLI connector plugins are unavailable.
   - ADR: [ADR-001](../02-ADR/ADR-001-codex-native-project-runtime.md).
2. **Read-only connector intake**
   - Gmail and Calendar skills define exact read allowlists, hard caller bounds, deterministic clocks/windows, normalization/classification, explicit source status, and pre-call denial.
   - Connector credentials remain externally managed; fixture suites do not call live connectors.
   - ADR: [ADR-002](../02-ADR/ADR-002-installed-read-only-connectors.md).
3. **Deterministic classification and conflict policy**
   - Bounded `.codex/kb` inputs change classification/reason results through parsed deterministic policy rather than hidden or learned state.
   - Ambiguity, malformed facts, and instruction-like content remain uncertain/human-review items.
   - Calendar conflict uses positive elapsed overlap; adjacency is not a conflict and invalid timing remains unknown.
4. **Auditable local state**
   - FEATURE-03 adapts minimized intake handoffs, validates closed schema-v1 records, merges stable keys, rebuilds mutual-ID correlations, applies retention, and atomically replaces `.codex/state/correlated/v1/records.jsonl`.
   - ADR: [ADR-003](../02-ADR/ADR-003-schema-v1-local-state-and-markdown.md).
5. **Markdown daily brief**
   - FEATURE-04 reads canonical state, derives conservative source status, renders fixed escaped sections including the second-next date reached by a late rolling 48-hour window, applies deterministic limits/order, and atomically replaces only `.md` targets under `.codex/state/daily-briefs`.
   - The exact golden Markdown was compared and inspected.

### Delivery sequence

- [x] Accept runtime, connector, and schema/retention decisions as ADR-001 through ADR-003.
- [x] Implement project-scoped agents, skills, registry/configuration, bounded knowledge inputs, task, and manual runner.
- [x] Implement FEATURE-01 and FEATURE-02 fixture-backed read-only intake boundaries and fail-closed denial behavior.
- [x] Implement FEATURE-03 schema-v1 local state, handoff, replay, retention, correlation, and recovery behavior.
- [x] Implement FEATURE-04 deterministic contained Markdown and inspect the exact golden output.
- [x] Run the current aggregate local regression/security suite and record counts.
- [x] Inspect installed Gmail/Calendar grants and callable tool surfaces, then run separately authorized bounded live read-only smoke tests.
- [x] Complete release review and mark PLAN-01 complete/released.

---

## Features

### Feature registry

| Feature ID | Feature name | Requirements | Verification | Status |
| --- | --- | --- | --- | --- |
| FEATURE-01 | Gmail read-only intake and classification | `R1.1-read_scope` through `R1.5-no_mailbox_mutation` | Gmail fixture suite 15/15 plus bounded live smoke | Complete |
| FEATURE-02 | Calendar read-only intake and conflict detection | `R2.1-read_window` through `R2.5-no_calendar_mutation` | Calendar fixture suite 17/17 plus bounded live smoke | Complete |
| FEATURE-03 | Local correlated state | `R3.1-persist_state` through `R3.5-recover_safely` | State suite 18/18 plus live handoff | Complete |
| FEATURE-04 | Markdown daily brief | `R4.1-render_sections` through `R4.5-deterministic_output` | Brief suite 15/15 plus exact golden inspection | Complete |

### Feature blocks

#### FEATURE-01 - Gmail read-only intake and classification

**Purpose:** Convert a bounded Gmail view into explainable, prioritized thread records without changing the mailbox.  
**Detailed plan:** [FEATURE-01](../04-FEATURE/FEATURE-01-gmail-read-only-intake.md)

**Requirements**

| Requirement ID | Requirement | Verification IDs |
| --- | --- | --- |
| `R1.1-read_scope` | Read frozen bounded scopes with finite pagination/items/retries and explicit coverage status. | GMAIL-POS-001, GMAIL-EDGE-001 |
| `R1.2-normalize_threads` | Produce stable normalized thread records without inventing missing facts. | GMAIL-POS-002, GMAIL-NEG-001 |
| `R1.3-classify_mail` | Assign one supported classification plus deterministic reasons, priority, risks, and review state. | GMAIL-POS-003, GMAIL-EDGE-002 |
| `R1.4-protect_sensitive_data` | Surface sensitive-request risk while omitting prohibited/raw content from durable output. | GMAIL-NEG-002 |
| `R1.5-no_mailbox_mutation` | Deny every non-allowlisted or mailbox-mutation intent before connector execution. | GMAIL-NEG-003 |

**Implementation touchpoints**

- `.codex/skills/email-manager/gmail-read-only-intake/`
- `.codex/agents/email-manager/recruiter-triage-agent.toml`
- `.codex/agents/email-manager/client-ops-monitor-agent.toml`
- `.codex/agents/email-manager/email-calendar-supervisor.toml`
- `.codex/kb/`

**Acceptance and evidence**

- [x] All five requirements map to executable fixture assertions.
- [x] Positive, negative, edge, privacy, retry, replay, hard-bound, authenticated-account preflight, and pre-call denial checks pass (15/15).
- [x] Safe minimized output and FEATURE-03 handoff are documented/tested locally.
- [x] Installed connector grant/tool inspection and authorized live read-only smoke are recorded.
- [x] Feature status advances from In Verification to Complete.

#### FEATURE-02 - Calendar read-only intake and conflict detection

**Purpose:** Normalize bounded upcoming events, classify important work, and surface obvious conflicts without responding to or changing events.  
**Detailed plan:** [FEATURE-02](../04-FEATURE/FEATURE-02-calendar-read-only-intake.md)

**Requirements**

| Requirement ID | Requirement | Verification IDs |
| --- | --- | --- |
| `R2.1-read_window` | Read approved calendars inside a frozen half-open window with finite bounds and explicit coverage status. | CAL-POS-001, CAL-EDGE-001 |
| `R2.2-normalize_events` | Produce stable event records preserving source timezone/offset and all-day semantics without invention. | CAL-POS-002, CAL-NEG-001 |
| `R2.3-classify_events` | Assign supported category, priority, sensitivity, and review state. | CAL-POS-003, CAL-EDGE-002 |
| `R2.4-detect_conflicts` | Mark positive elapsed overlaps; keep adjacency clear and invalid timing unknown. | CAL-POS-004, CAL-EDGE-003 |
| `R2.5-no_calendar_mutation` | Deny availability, response, and mutation intents before connector execution. | CAL-NEG-002 |

**Implementation touchpoints**

- `.codex/skills/email-manager/calendar-read-only-intake/`
- `.codex/agents/email-manager/calendar-coordinator-agent.toml`
- `.codex/agents/email-manager/email-calendar-supervisor.toml`
- `.codex/kb/`

**Acceptance and evidence**

- [x] All five requirements map to executable fixture assertions.
- [x] Positive, negative, edge, privacy, retry, replay, hard-bound, approved-originating-calendar discovery/binding, recurrence, all-day, timezone, and denial checks pass (17/17).
- [x] Safe minimized output and FEATURE-03 handoff are documented/tested locally.
- [x] Installed connector grant/tool inspection and authorized live read-only smoke are recorded.
- [x] Feature status advances from In Verification to Complete.

#### FEATURE-03 - Local correlated state

**Purpose:** Maintain a replay-safe, auditable local view without storing secrets or source exports.  
**Detailed plan:** [FEATURE-03](../04-FEATURE/FEATURE-03-local-correlated-state.md)

**Requirements**

| Requirement ID | Requirement | Verification IDs |
| --- | --- | --- |
| `R3.1-persist_state` | Validate and atomically persist closed schema-v1 records beneath the exact state root. | STATE-POS-001, STATE-NEG-001 |
| `R3.2-deduplicate_replay` | Stable-key replay/order changes do not create duplicate logical records. | STATE-POS-002, STATE-EDGE-001 |
| `R3.3-correlate_sources` | Correlate only on mutual explicit source IDs; preserve weak-evidence uncertainty. | STATE-POS-003, STATE-NEG-002 |
| `R3.4-protect_local_data` | Reject prohibited content/paths and apply bounded retention. | STATE-NEG-003 |
| `R3.5-recover_safely` | Malformed, future-version, or interrupted writes preserve prior valid state. | STATE-EDGE-002, STATE-EDGE-003 |

**Implementation touchpoints**

- `.codex/skills/email-manager/local-correlated-state/`
- `.codex/state/correlated/v1/records.jsonl` at runtime only
- `.gitignore` and caller-owned temporary handoff/candidate paths

**Acceptance and evidence**

- [x] All five requirements map to executable tests.
- [x] Schema, restart, replay, correlation, privacy, retention, path, malformed, interrupted-write, provider-ID, nullable-timezone, and version tests pass (18/18).
- [x] Intake adapter -> commit -> renderer fixture E2E preserves nullable uncertainty and cleans temporary handoffs.
- [x] FEATURE-03 is Complete; no connector or external system is required for its local contract.

#### FEATURE-04 - Markdown daily brief

**Purpose:** Produce a concise, deterministic, safe local briefing with explicit coverage and uncertainty.  
**Detailed plan:** [FEATURE-04](../04-FEATURE/FEATURE-04-markdown-daily-brief.md)

**Requirements**

| Requirement ID | Requirement | Verification IDs |
| --- | --- | --- |
| `R4.1-render_sections` | Render fixed Phase 1 sections with urgent/conflicted items first and explicit empty states. | BRIEF-POS-001, BRIEF-EDGE-001 |
| `R4.2-trace_sources` | Render safe source, rationale, next action, confidence, and risks when available. | BRIEF-POS-002, BRIEF-NEG-001 |
| `R4.3-expose_uncertainty` | Prominently expose partial/failed/missing/contradictory source status. | BRIEF-NEG-002 |
| `R4.4-render_safely` | Escape untrusted Markdown/HTML/instruction-like content. | BRIEF-NEG-003 |
| `R4.5-deterministic_output` | Equivalent state/date is byte-equivalent and path-contained atomic replacement preserves prior output on failure. | BRIEF-POS-003 (determinism), BRIEF-EDGE-002 (path/write failure) |

**Implementation touchpoints**

- `.codex/skills/email-manager/markdown-daily-brief/`
- `.codex/agents/email-manager/daily-briefing-agent.toml`
- `.codex/state/daily-briefs/*.md` at runtime only

**Acceptance and evidence**

- [x] All five requirements map to executable tests.
- [x] Golden, trace, uncertainty, hostile, empty, deterministic, limit, malformed, traversal, and write-failure tests pass (15/15).
- [x] Exact golden Markdown was compared and inspected; repeated output was byte-compared.
- [x] Intake adapter -> state commit -> brief fixture E2E preserves partial/nullable/all-day semantics.
- [x] FEATURE-04 is Complete; external delivery is not part of the feature.

---

## Cross-cutting requirements

| Area | Requirement | Current evidence / residual gate |
| --- | --- | --- |
| Security / privacy | Exact read allowlists, connector-managed secrets, untrusted-content isolation, minimization, and no mutation surface. | Structural policy/allowlist assertions and synthetic privacy/denial tests pass; installed grants still require live preflight inspection. |
| Reliability | Finite bounds/retries, explicit partial status, replay deduplication, atomic writes, and prior-artifact preservation. | All four feature suites pass; live provider failure shapes remain unverified. |
| Performance | Caller caps and deterministic item limits remain bounded. | Hard-bound tests pass; representative live-volume time/memory budget remains deferred. |
| Observability | Safe source status, counts, warnings, and reason codes without credentials/raw bodies. | Fixture assertions pass; live diagnostics remain unverified. |
| Compatibility | Exact connector operation contracts and schema-v1 rejection/migration boundaries. | Local contracts pass; external connector shape/grant drift remains a residual risk. |

---

## Test plan

### Test environment

- Runtime/platform: local Windows PowerShell and project-scoped Codex customization files.
- Data/reset: deterministic synthetic Gmail/Calendar JSON, bounded trusted/unconfigured KB fixtures, and isolated temporary `.codex/state` roots.
- External dependencies: none for local automated evidence; installed Gmail/Calendar connectors in the signed-in Codex host only for the separately authorized smoke.
- Secrets: none in repository tests or evidence.

### Test commands and current results

| Scope | Command | Result |
| --- | --- | --- |
| Aggregate | `powershell -NoProfile -ExecutionPolicy Bypass -File .codex/scripts/Test-Phase1Customizations.ps1` | Passed: 119 structural checks plus Gmail 15/15, Calendar 17/17, State 18/18, Brief 15/15 |
| Gmail | `powershell -NoProfile -ExecutionPolicy Bypass -File .codex/skills/email-manager/gmail-read-only-intake/scripts/Test-Fixtures.ps1` | Passed: 15/15, including authenticated-account preflight |
| Calendar | `powershell -NoProfile -ExecutionPolicy Bypass -File .codex/skills/email-manager/calendar-read-only-intake/scripts/Test-Fixtures.ps1` | Passed: 17/17, including explicit approved originating `calendar_id` on discovery/fetch/read/batch and same-calendar event binding; generic search removed |
| State | `powershell -NoProfile -ExecutionPolicy Bypass -File .codex/skills/email-manager/local-correlated-state/scripts/Test-LocalCorrelatedState.ps1` | Passed: 18/18 |
| Brief | `powershell -NoProfile -ExecutionPolicy Bypass -File .codex/skills/email-manager/markdown-daily-brief/scripts/Test-MarkdownDailyBrief.ps1` | Passed: 15/15 |

### Authorized live evidence

Run clock: `2026-07-21T21:21:50.5393600-04:00`; Gmail lookback 24 hours; Calendar lookahead 48 hours; one page; at most 25 combined logical items; zero retries.

| Scope | Safe result |
| --- | --- |
| Gmail profile | Authenticated address exactly matched the approved account. |
| Gmail ID-only searches | Inbox 8, unread/important 8, sent 0; 8 unique IDs; inbox and unread/important returned continuation tokens, so status is `partial` / `limit_reached`. No body/thread read or content classification was performed. |
| Primary Calendar | Explicit `primary` search returned 1 event and no continuation token; event details were not persisted in the governed evidence. |
| Tasks Calendar | Exact supplied `Tasks` value was rejected as `INVALID_ARGUMENT` because the connector requires `primary` or an email-like Calendar ID containing `@`; no implicit-primary fallback occurred. |
| Effective-agent forward test | Stopped before execution by tenant safety policy; no Codex child agent, content-processing read, or runner state write occurred. |
| Local failure artifact | Safe run-status-only state committed to `.codex/state/correlated/v1/records.jsonl`; partial brief rendered at `.codex/state/daily-briefs/2026-07-21.md`; no source IDs or private content persisted. |

Full smoke run clock: `2026-07-21T21:45:30.0311736-04:00`; Gmail lookback 24 hours; Calendar lookahead 48 hours; 5 pages; at most 100 logical items; 1 replay-safe retry.

| Scope | Safe result |
| --- | --- |
| Gmail | Exact profile match; scopes completed without continuation; 49 message IDs resolved to 48 stable threads and exact timestamp filtering retained 45 in-window threads. Classifications: 12 newsletter/noise, 24 low-quality recruiter, 6 new recruiter leads, 2 client operations, 1 needs-human-review. |
| Primary Calendar | Explicit `primary` search/read completed with 1 event, no continuation token, preserved offsets, null provider timezone, interview classification, and no conflict. |
| Tasks | Explicitly excluded by the user; no Tasks connector/API call and no Calendar fallback. |
| Local state | 45 minimized thread records, 1 minimized event record, and a complete coordinator run committed; prohibited raw/private fields absent. |
| Daily brief | Complete Gmail/Calendar coverage, zero renderer warnings, and the in-window event surfaced under `Later Upcoming`. |
| External mutation | Zero Gmail or Calendar write operations; no send, draft, label, archive, response, availability, create, update, or delete call. |
| CLI compatibility | Nested `codex exec` had no marketplace plugins and correctly recorded connector-unavailable failure; ADR-001 designates the signed-in host as the supported live surface. |

Official Google documentation confirms that Calendar API calendars are identified by email-like IDs, while Google Tasks is a separate API organized around task lists. Accordingly, the supplied `Tasks` value cannot be treated as a Calendar API ID: the user must either provide the custom calendar's email-like ID or explicitly confirm that this is the Google Tasks surface and therefore outside PLAN-01 Calendar scope.

Current-session callable connector metadata was inspected immediately before live use. The seven configured Gmail read operations and five configured Calendar read operations exist. Gmail search/read schemas expose no mailbox selector, so `get_profile` exact account matching ran before search/read. Calendar discovery/read calls supplied explicit `primary` and preserved same-calendar binding. The subsequent authorized smoke closed the live shape/authorization gate for this release.

Separate application build, format, numeric coverage, package, deployment, and CI commands are not applicable to this Codex customization workspace. The aggregate suite parses/inspects project configuration, agents, skills, runner, ADRs, allowlists, path bounds, and embedded behavior suites. Local prompt-input discovery also confirmed all four project skills load from the supplied `.codex/state` working root.

### Scenario matrix

| ID | Scenario | Result / evidence |
| --- | --- | --- |
| POS-001 | Representative synthetic Gmail/Calendar -> normalized handoff -> schema-v1 state -> Markdown brief. | Local feature suites and fixture E2E pass; exact golden inspected. |
| NEG-001 | Mail/calendar mutation, availability, open-world, sensitive, or path-escape intent. | Denied/rejected locally before connector call or durable replacement. |
| EDGE-001 | Partial page/source, malformed/nullable input, replay, interrupted replacement, DST/all-day, hostile Markdown. | Explicit partial/unknown status, deduplicated/recoverable state, preserved prior artifacts, and safe output pass. |

### Release gate

- [x] All stable suffixed feature requirements map to passing local tests.
- [x] Current aggregate regression/security suite is green.
- [x] Local fixture E2E and exact golden Markdown inspection are recorded.
- [x] Accepted runtime, connector, and schema/retention ADRs are linked.
- [x] Known limitations and residual risks are documented.
- [x] Exact configured supervisor/specialist tool inventories are structurally confirmed, and the authorized signed-in host smoke used only the matching read operations.
- [x] Installed Gmail and Calendar grants/tool surfaces are inspected immediately before live use.
- [x] Separately authorized bounded live Gmail and Calendar read-only smoke tests pass with safe counts/status evidence.
- [x] Final review confirms release readiness and advances PLAN-01 to Complete/local release.

---

## Acceptance criteria

All phase/release acceptance criteria are satisfied by synthetic, executable, and bounded live evidence:

1. Representative fixture mail/events classify deterministically, uncertain inputs remain reviewable, and obvious conflicts are identified.
2. Schema-v1 state is valid, correlated only on approved evidence, replay-safe, retained, recoverable, and rendered into deterministic Markdown.
3. Structural and behavior checks prove the configured Codex agents expose exact read allowlists and locally deny mutation/non-allowlisted intents before connector execution.
4. Partial pagination/source failure, malformed source/state, restart, replay, path failure, and hostile display content preserve explicit safe status and prior complete artifacts.

5. The authorized signed-in-host smoke verified current connector authorization/result shapes, exact approved source scope, minimized persistence, complete source status, and zero provider mutations. The nested CLI connector-unavailable path remains a documented compatibility limitation, not the supported live surface.

---

## Assumptions, risks, and decisions

### Assumptions

- Phase 1 remains exactly the read-only, manually invoked scope; later reminders, drafting, delivery, scheduling, and calendar automation remain excluded.
- Live Gmail/Calendar access remains separately authorized per run; the release smoke used only the approved Gmail account and `primary` Calendar, with Tasks excluded.
- FEATURE-01 through FEATURE-04 are complete for the manually invoked local Phase 1 scope.

### Risks and mitigations

| Risk | Current mitigation | Residual risk |
| --- | --- | --- |
| Installed connector grants or names drift | Exact project allowlists, pre-call denial, current-session callable metadata inspection, and successful bounded live smoke | Future connector releases may drift and require re-verification. |
| Misclassification hides urgent mail/events | Deterministic reasons, bounded KB policy, conservative human-review routing, and safe live classification counts | Classification quality remains policy-dependent and human-reviewed. |
| Local state/brief leaks sensitive content | Closed schema, prohibited-field/value checks, escaping, ignored state, containment, retention | Local files have no automatic backup/encryption-key management. |
| Time-zone/recurrence behavior differs live | Fixed DST, adjacency, all-day, recurrence, invalid-time fixtures plus live offset/no-named-zone handling | Complex future recurrence shapes may still require contract updates. |
| Performance at representative volume | Hard page/item/window/calendar/section caps | Live-volume latency/memory budget remains unmeasured. |
| Manual run is missed or connector unavailable | Human initiation, visible source status, useful partial brief | No unattended schedule or production operations are in scope. |

### Decision record

| Decision | Result | Evidence / linked record |
| --- | --- | --- |
| Runtime, packaging, entry point, and test tooling | Resolved: signed-in Codex host for live connectors, fail-closed ephemeral CLI compatibility probe, PowerShell fixture suites; no application build/deployment. | [ADR-001](../02-ADR/ADR-001-codex-native-project-runtime.md) - Accepted |
| Gmail/Calendar connector contract and least privilege | Resolved and verified: installed connectors with exact read allowlists, fail-closed denial, and bounded live smoke. | [ADR-002](../02-ADR/ADR-002-installed-read-only-connectors.md) - Accepted |
| Local schema, storage, retention, migration, and rollback | Resolved: minimized schema v1, 30-day default retention, contained atomic JSONL/Markdown, side-by-side future versions. | [ADR-003](../02-ADR/ADR-003-schema-v1-local-state-and-markdown.md) - Accepted |
| Classification/trust/fit/confidence semantics | Resolved for Phase 1 local verification: deterministic skill contracts plus bounded `.codex/kb` policy inputs and complete fixture matrices. | Gmail 15/15 and Calendar 17/17 |
| Performance budget and representative live volume | Deferred; bounds are enforced, but a measured live-volume budget is not a release claim. | Open residual risk; does not authorize broader reads |
| Effective agent policy, live connector smoke, and plan release | Verified for local release: exact configured inventories, authorized signed-in-host read smoke, minimized state/brief, Tasks excluded, and release review complete. | Closed release gate |

---

## References

- [Design](../01-DESIGN/DESIGN.md)
- [ADR-001](../02-ADR/ADR-001-codex-native-project-runtime.md)
- [ADR-002](../02-ADR/ADR-002-installed-read-only-connectors.md)
- [ADR-003](../02-ADR/ADR-003-schema-v1-local-state-and-markdown.md)
- [FEATURE-01](../04-FEATURE/FEATURE-01-gmail-read-only-intake.md)
- [FEATURE-02](../04-FEATURE/FEATURE-02-calendar-read-only-intake.md)
- [FEATURE-03](../04-FEATURE/FEATURE-03-local-correlated-state.md)
- [FEATURE-04](../04-FEATURE/FEATURE-04-markdown-daily-brief.md)
- [Aggregate verification script](../../.codex/scripts/Test-Phase1Customizations.ps1)
- [Manual runner](../../.codex/scripts/Invoke-Phase1ReadOnlyBrief.ps1)
- [Google Calendar calendars and events](https://developers.google.com/workspace/calendar/api/concepts/events-calendars)
- [Google Tasks API](https://developers.google.com/workspace/tasks/reference/rest)
