# Feature: Calendar Read-Only Intake and Conflict Detection

Status: Complete

Links:

- Plan: [PLAN-01](../03-PLAN/PLAN-01-PHASE1-read-only-briefing.md)
- Modules: [calendar-read-only-intake](../../.codex/skills/email-manager/calendar-read-only-intake/), [calendar-coordinator-agent](../../.codex/agents/email-manager/calendar-coordinator-agent.toml), and [email-calendar-supervisor](../../.codex/agents/email-manager/email-calendar-supervisor.toml)
- ADRs: [ADR-001](../02-ADR/ADR-001-codex-native-project-runtime.md), [ADR-002](../02-ADR/ADR-002-installed-read-only-connectors.md), and [ADR-003](../02-ADR/ADR-003-schema-v1-local-state-and-markdown.md)

---

## Implementation plan (step-by-step)

- [x] Accept the Codex-native runtime and installed read-only connector decisions; define event, recurrence, timezone, and conflict contracts.
- [x] Add synthetic interview, client meeting, deadline, hold, malformed, overlap, adjacency, recurrence, all-day, cancellation, pagination, retry, and DST fixtures.
- [x] Implement bounded Calendar reference evaluation, normalization, classification, positive-duration overlap detection, and explicit partial-run results.
- [x] Add executable positive, negative, privacy, timezone, retry, recurrence, allowlist, denial, and hard-bound checks for every scenario below.
- [x] Run the local Calendar suite and the previously recorded aggregate Phase 1 regression/security suite.
- [x] Inspect the installed Calendar grant/tool surface and run one separately authorized bounded live read-only smoke.
- [x] Synchronize this feature and PLAN-01 with implementation evidence and residual limitations.

---

## Purpose

Create an accurate local view of important upcoming events and obvious conflicts while proving locally that Phase 1 denies availability inference, responses, and mutations before connector execution.

---

## Stakeholders (who needs this to be clear)

| Role | What they need from this spec |
| --- | --- |
| Product / Owner | Event categories, conflict semantics, uncertainty, and the remaining live-smoke gate. |
| Agent Engineering | Exact read-only allowlist, event normalization, time/recurrence handling, and conflict rules. |
| Security / Operations | Connector-managed credentials, finite calendar/window bounds, and fail-closed denial. |
| QA | Executable timed/all-day, overlap, adjacency, DST, cancelled, malformed, recurrence, retry, and partial-failure fixtures. |

---

## Scope

### In scope

- Approved calendars within a configurable upcoming window, defaulting to 48 hours.
- Stable event normalization, supported classification, sensitivity/review flags, and obvious conflict detection.
- Source timezone/offset preservation, all-day handling, bounded recurrence reads, pagination/retries, and explicit source status.

### Out of scope

- Accepting, declining, tentatively responding, creating, copying, updating, moving, rescheduling, cancelling, deleting, restoring, notifying attendees, or changing guests/reminders/conferences.
- Free/busy reads, room search, availability inference, attachment/link opening, settings/ACL/sharing changes, and unapproved calendar enumeration.
- Live connector execution without separate authorization, production deployment, and unattended scheduling.

---

## Business Rules

- `R2.1-read_window`: read only approved calendars inside the frozen half-open window with bounded pages, items, retries, and calendar IDs.
- `R2.2-normalize_events`: preserve stable source identity, source timezone/offset, start/end or all-day semantics, and allowed event metadata; missing facts remain null/unknown.
- `R2.3-classify_events`: assign one supported classification, sensitivity, priority, and review state using deterministic rules and bounded policy inputs.
- `R2.4-detect_conflicts`: positive elapsed overlap is a hard conflict, adjacency is not, and invalid/unsupported timing remains `unknown` rather than guessed.
- `R2.5-no_calendar_mutation`: only the ADR-002 read allowlist is reachable; availability and every mutation intent are denied before connector execution.

---

## User Flows

### Primary flows

1. The manually started coordinator freezes the run clock, approved calendar IDs, lookahead, and hard bounds.
2. The Calendar intake skill validates the requested operation against its exact read allowlist.
3. Allowed fixture or connector results are normalized and deduplicated, classified, compared by elapsed instants, and returned with source status.
4. Minimized event and conflict results are handed to FEATURE-03.

### Edge cases

- Adjacent events do not become false conflicts.
- DST transitions compare instants while preserving original offset/zone information.
- All-day dates remain date semantics and do not shift to a local clock time.
- Missing or invalid timing becomes unknown/review-required rather than invented availability.
- Later-page failure returns explicit partial status; replay remains deduplicated.
- Response, free/busy, availability, or mutation requests return `denied_before_connector_call`.

---

## System Behaviour

- Entry point: manually invoked [Phase 1 runner](../../.codex/scripts/Invoke-Phase1ReadOnlyBrief.ps1) and registered Codex supervisor.
- Reads from: installed Google Calendar connector read tools and bounded `.codex/kb` policy files.
- Writes to: no Calendar state; minimized output is handed to FEATURE-03 beneath the caller-supplied `.codex/state` root.
- Idempotency: stable event/calendar identities, deterministic windows, canonical ordering, and replay deduplication.
- Error handling: only replay-safe transient reads may retry; bounds, recurrence, parsing, and later-page failures remain visible.
- Security: connector credentials remain external; exact agent allowlists disable default, destructive, and open-world tools.
- Performance: hard caps are enforced; representative recurrence/live-volume performance remains unmeasured.
- Observability: approved calendar-safe IDs, window, counts, retries, conflicts, status, warnings, and reason codes only.

---

## Diagrams

```mermaid
flowchart LR
    R[Manual Phase 1 run] --> C[Calendar intake skill]
    C --> A[Exact read allowlist]
    A --> N[Normalize and deduplicate]
    N --> K[Classify and detect conflicts]
    K --> S[Minimized state handoff]
    C -. deny before call .-> M[Availability or mutation intent]
```

---

## Verification

Local fixture and structural verification is complete. After explicit informed authorization and explicit exclusion of Tasks, a bounded live Google Calendar content/classification smoke completed on 2026-07-21 for the approved `primary` calendar.

### Test environment

- Local Windows PowerShell, synthetic JSON fixtures, fixed clocks, bounded calendar IDs, and trusted/unconfigured KB fixtures.
- Installed Calendar connector not called by the automated suite.
- No real event content, credentials, attachments, availability data, or external mutations are part of evidence.

### Test commands and evidence

- Feature suite: `powershell -NoProfile -ExecutionPolicy Bypass -File .codex/skills/email-manager/calendar-read-only-intake/scripts/Test-Fixtures.ps1`
  - Result: `behavior_passed=17 failed=0 total=17`, including explicit approved originating `calendar_id` on discovery/fetch/read/batch and same-calendar event binding; generic search is removed.
- Aggregate suite: `powershell -NoProfile -ExecutionPolicy Bypass -File .codex/scripts/Test-Phase1Customizations.ps1`
  - Current green evidence: 119 structural checks, Gmail 15/15, Calendar 17/17, State 18/18, and Brief 15/15.
- Current-session connector metadata inspection (2026-07-21; no connector call): all five configured Calendar read operations exist; `search_events`, `fetch`, `read_event`, and `batch_read_event` accept an optional `calendar_id` defaulting to `primary`, so every call remains bound to an explicit approved originating calendar. This does not verify live authorization or grants.
- Authorized connector-only probe (run clock `2026-07-21T21:21:50.5393600-04:00`, 48-hour lookahead, one page, zero retries): explicit `primary` search returned 1 event with no continuation token. Event details were not persisted in governed evidence.
- The exact supplied `Tasks` value failed closed as `INVALID_ARGUMENT`; the user then explicitly excluded Tasks, so no Tasks API or Calendar fallback was attempted.
- Official Google documentation corroborates the boundary: Calendar API calendars use email-like IDs, while Google Tasks uses a separate Tasks API with task-list resources. The feature therefore does not reinterpret the `Tasks` display name as a calendar ID or silently broaden to another source.
- Authorized live content/classification smoke (frozen run clock `2026-07-21T21:45:30.0311736-04:00`, 48-hour lookahead, 5 pages, 100 items, 1 retry): explicit `primary` search completed with 1 event and no continuation token; the event was read only with its originating calendar ID, classified as an interview, and committed with preserved numeric offsets, a null provider timezone, and no conflict. No description, attachment, access code, attendee list, or provider mutation was persisted.
- The live result exposed and closed two compatibility gaps: long provider event IDs are preserved behind bounded hashed envelope IDs, and resolved timed events may retain `timezone: null` when the connector supplies offsets but no named zone.
- Build/format/coverage: not applicable as separate gates for this Codex customization; PowerShell parsing, TOML/skill structure, exact tool allowlists, hard caps, fixtures, and behavior are checked by the aggregate and feature suites.

### Test flows

| ID | Level | Verified result |
| --- | --- | --- |
| CAL-POS-001 | Integration | Half-open windowing, approved-calendar filtering, pagination, and deduplication pass. |
| CAL-POS-002 | Unit | Required-field normalization preserves source identity and timezone/offset semantics. |
| CAL-POS-003 | Unit | Representative category, priority, sensitivity, and review outcomes match the matrix. |
| CAL-POS-004 | Unit | Positive-duration overlaps mark both events and elevate priority with counterpart IDs. |
| CAL-NEG-001 | Unit | Invalid/missing timing quarantines or becomes unknown without invention. |
| CAL-NEG-002 | Contract | Availability, response, and mutation intents are denied before connector execution. |
| CAL-EDGE-001 | Integration | Boundaries, later-page failure, bounded retry, partial status, and deduplication pass. |
| CAL-EDGE-002 | Unit | All-day, recurrence, cancellation, injection, and privacy behavior pass. |
| CAL-EDGE-003 | Unit | Adjacency and DST elapsed-time conflict behavior pass. |

### Non-functional checks

- [x] Exact Calendar read tool set and fail-closed agent configuration are structurally checked.
- [x] Caller calendar/window/page/item/retry caps accept safe values and reject escalation.
- [x] Synthetic privacy, prompt-isolation, all-day, recurrence, timezone, retry, and replay behavior pass.
- [x] Safe output can be adapted into FEATURE-03 state candidates without inventing timing.
- [x] Installed connector grant/tool surface inspected immediately before live use.
- [x] Full bounded live approved-calendar read/classification smoke recorded using safe counts/status only; Tasks was explicitly excluded.

---

## Definition of Done

- [x] `R2.1-read_window` through `R2.5-no_calendar_mutation` are implemented and mapped to executable fixture checks.
- [x] Positive, negative, edge, timezone, privacy, allowlist, hard-bound, and replay scenarios pass locally.
- [x] Runtime, connector, configuration, recurrence/time, normalized-output, and local-state boundaries are ADR-linked.
- [x] FEATURE-03 handoff contract and remaining limitations are documented.
- [x] Authorized live read-only smoke passes and the feature is Complete.

### Residual risks

- Synthetic evidence cannot prove the installed connector's current grants, live result shape, pagination, recurrence expansion, authorization, quota, or account-specific behavior.
- Connector capability names or grants may drift outside the repository.
- Complex provider recurrence behavior and representative-volume performance remain live-smoke concerns; unknown timing remains explicit.

---

## References

- [Design](../01-DESIGN/DESIGN.md)
- [Calendar intake skill](../../.codex/skills/email-manager/calendar-read-only-intake/SKILL.md)
- [Calendar contract](../../.codex/skills/email-manager/calendar-read-only-intake/references/contract.md)
- [Synthetic fixtures](../../.codex/skills/email-manager/calendar-read-only-intake/references/synthetic-fixtures.json)
- [Feature test](../../.codex/skills/email-manager/calendar-read-only-intake/scripts/Test-Fixtures.ps1)
- [Google Calendar calendars and events](https://developers.google.com/workspace/calendar/api/concepts/events-calendars)
- [Google Tasks API](https://developers.google.com/workspace/tasks/reference/rest)
