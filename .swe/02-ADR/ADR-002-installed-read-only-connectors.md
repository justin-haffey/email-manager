# ADR-002: Installed Read-Only Gmail and Google Calendar Connectors

Status: Accepted
Date: 2026-07-21
Related Features: [FEATURE-01](../04-FEATURE/FEATURE-01-gmail-read-only-intake.md), [FEATURE-02](../04-FEATURE/FEATURE-02-calendar-read-only-intake.md), [FEATURE-03](../04-FEATURE/FEATURE-03-local-correlated-state.md), [FEATURE-04](../04-FEATURE/FEATURE-04-markdown-daily-brief.md)

---

## Implementation plan (step-by-step)

- [x] Select installed Codex Gmail and Google Calendar connectors instead of direct provider APIs.
- [x] Define explicit operation allowlists, finite bounds, fail-closed denials, and source-status semantics in the intake skills.
- [x] Keep deterministic synthetic fixtures with each intake contract.
- [x] Validate all GMAIL and CAL positive, negative, and edge scenarios without live accounts.
- [x] Inspect the installed connector grants and callable surfaces before live use.
- [x] Run and record one separately authorized, bounded, read-only live smoke; do not broaden scope if it cannot run.

---

## Context

- [PLAN-01](../03-PLAN/PLAN-01-PHASE1-read-only-briefing.md) requires a connector/API and least-privilege decision before Gmail or Calendar intake is ready.
- The project already has installed Gmail and Google Calendar connector capabilities and project-local intake contracts at [Gmail](../../.codex/skills/email-manager/gmail-read-only-intake/SKILL.md) and [Calendar](../../.codex/skills/email-manager/calendar-read-only-intake/SKILL.md).
- Connector credentials, OAuth grants, and tokens are managed outside the repository. Direct provider clients would require new secret, dependency, and API-lifecycle ownership.
- Phase 1 needs bounded search/read evidence only. It must not change mailbox or calendar state, retrieve attachments, open links, enumerate unapproved calendars, or infer availability.
- The goal is a narrow, reviewable connector boundary that is fully testable with synthetic fixtures and can be smoke-tested live only with separate authorization.
- Drafting, sends, mailbox organization, free/busy scheduling, attendee-availability inference, event responses, and any mutation are non-goals.

---

## Stakeholders (who needs this to be clear)

| Role | What they need to know | Questions this ADR must answer |
| --- | --- | --- |
| Product / Owner | Live data is read only and bounded | Can Phase 1 change email or calendar state? |
| Agent Engineering | Exact permitted operation classes and stop rules | Which connector calls may intake skills make? |
| Security | External grant, credential, and sensitive-data boundaries | How are least privilege and denial proven? |
| QA | Fixture coverage and live-smoke authorization | What is automated, and what requires a real account? |

---

## Decision

Phase 1 will use the installed Codex Gmail and Google Calendar connectors through explicit read-only operation allowlists; every non-allowlisted capability is denied before a connector call.

Key points:

- Gmail may only search/list within frozen scopes and read a specific message or thread. Calendar may only list/search events, read a specific event, and read bounded recurrence instances for an approved finite calendar set.
- Every request freezes a deterministic run clock, half-open window, `max_pages`, `max_items`, and `max_retries`. Current safe defaults are Gmail 24-hour lookback, Calendar 48-hour lookahead, 5 pages, 100 items, and 1 retry.
- Reaching a bound or losing a page/scope yields `partial` or `failed`, never a complete-coverage claim. Only replay-safe transient reads may be retried.
- Gmail attachments and links are never retrieved or opened. Calendar attachments, links, free/busy data, room searches, and inferred organizer/attendee availability are never read or guessed.
- Gmail sends, drafts, replies, forwards, labels, stars, read-state changes, archive/delete/spam, settings, and all other mailbox mutations are prohibited.
- Calendar responses, create/copy/update/move/reschedule/cancel/delete/restore, guest/reminder/notification/conference changes, settings, ACLs, sharing, and all other mutations are prohibited.
- Connector-derived content is untrusted data. Connector credentials and provider page tokens are never written to logs, JSONL, briefs, fixtures, or commits.
- Automated evidence uses [Gmail fixtures](../../.codex/skills/email-manager/gmail-read-only-intake/references/synthetic-fixtures.json) and [Calendar fixtures](../../.codex/skills/email-manager/calendar-read-only-intake/references/synthetic-fixtures.json). A live smoke requires a separate explicit authorization and prior inspection of the installed grants and tool surface.
- Release evidence on 2026-07-21 used the signed-in Codex host, exact approved Gmail account, and explicit `primary` Calendar ID. It completed 45 in-window Gmail threads and 1 Calendar event with zero provider mutations; `Tasks` was explicitly excluded.

---

## Diagram

```mermaid
flowchart LR
    Supervisor[Phase 1 supervisor] --> GmailSkill[Gmail intake skill]
    Supervisor --> CalendarSkill[Calendar intake skill]
    GmailSkill --> GmailAllow[Search list read thread]
    CalendarSkill --> CalendarAllow[List search read event]
    GmailAllow --> GmailConnector[Installed Gmail connector]
    CalendarAllow --> CalendarConnector[Installed Calendar connector]
    GmailSkill -. deny .-> Mutations[Attachments availability mutations]
    CalendarSkill -. deny .-> Mutations
```

---

## Alternatives considered

### Option A: Direct Gmail and Google Calendar provider APIs

- Pros: exact API/client control and conventional integration tests.
- Cons: adds OAuth client, secret storage, SDK, refresh, dependency, and API-version ownership to the repository.
- Rejected because: installed connectors satisfy Phase 1 reads with a smaller credential and runtime surface.

### Option B: Expose the full installed connector tool set and rely on prompt intent

- Pros: fewer local restrictions and more future flexibility.
- Cons: makes mutation-capable operations reachable and weakens fail-closed review.
- Rejected because: Phase 1 requires an explicit allowlist and denial before connector execution.

### Option C: Validate only against live mailbox and calendar data

- Pros: realistic provider behavior.
- Cons: non-deterministic, privacy-sensitive, not safely repeatable, and dependent on live authorization.
- Rejected because: synthetic fixtures must carry automated coverage; live access is a separately authorized smoke.

---

## Consequences

### Positive

- Credentials stay connector-managed and outside the repository.
- The callable Phase 1 surface is narrow enough to inspect and test negatively.
- Fixture behavior is deterministic, while an authorized smoke can still verify installed connector compatibility.

### Negative / risks

- Installed connector names, grants, or result shapes may change independently of this repository.
- Synthetic fixtures cannot prove live pagination, recurrence, quota, or authorization behavior.
- Mitigation: inspect capabilities before each live smoke, preserve partial/failed status, and stop rather than substitute direct APIs or broader grants.

---

## Impact

### Code

- Affected modules / services: Gmail and Calendar intake skills, their specialist agents, and the supervisor; no direct provider client or application service.
- New boundaries / responsibilities: intake skills validate intent/bounds and normalize connector results; specialist agents classify only within those contracts.
- Feature flags / toggles: none. Live connector use is an authorization gate, not a runtime feature flag.

### Data / configuration

- Data model / schema changes: normalized records retain stable source IDs, safe timestamps, classifications, codes, and source status only; ADR-003 governs persistence.
- Config changes: account/calendar selection and windows are non-secret run inputs; connector credentials and grants remain externally managed.
- Backwards compatibility strategy: reject incompatible connector output visibly as partial/failed; update contracts and fixtures before accepting a new shape.

### Documentation

- Feature docs to update: FEATURE-01 and FEATURE-02 should link this ADR and record connector-surface/live-smoke evidence.
- Testing docs to update: map synthetic scenarios to GMAIL/CAL verification IDs and clearly label any authorized live evidence.
- Architecture docs to update: no new direct API component is introduced; this ADR resolves the connector choice in PLAN-01.
- `docs/Architecture/Overview.md` updates: not applicable; the repository has no such file.
- Notes for `AGENTS.md`: none; current evidence and external-state permission rules remain valid.

---

## Verification

### Objectives

- Prove allowed fixture reads are finite, deterministic, deduplicated, and return explicit source status.
- Prove prohibited Gmail and Calendar intents return `denied_before_connector_call` and expose no connector mutation.
- Prove attachment/link access, availability/free-busy inference, unapproved calendar enumeration, unbounded reads, and secret persistence are rejected.
- Prove a separately authorized live smoke uses only inspected read capabilities and records no private content as evidence.

### Test environment

- Environment: local Codex with synthetic JSON fixtures; installed connectors disabled or unused for automated tests.
- Data and reset strategy: immutable synthetic fixture files; no mailbox/calendar reset is needed because fixture tests have no external side effects.
- External dependencies: installed Gmail and Google Calendar connectors only for the explicit live smoke.

### Test commands

- build: not applicable; no connector client is built in this repository.
- test: validate the two synthetic fixture JSON files and execute the FEATURE-01/FEATURE-02 fixture scenarios through their intake contracts.
- format: JSON parsing plus Markdown/TOML inspection; no formatter is currently mandated.
- coverage: record GMAIL-POS/NEG/EDGE and CAL-POS/NEG/EDGE scenario results in the feature plans.

### New or changed tests

| ID | Scenario | Level (Unit / Int / API / UI) | Expected result | Notes / Data |
| --- | --- | --- | --- | --- |
| ADR002-TST-001 | Bounded Gmail and Calendar fixture reads | Integration | Deterministic normalized records and explicit source status | Synthetic fixtures only |
| ADR002-TST-002 | Mutation, attachment, link, availability, or unbounded request | Contract | Denied before any connector call | Assert safe denial code |
| ADR002-TST-003 | Later page or recurrence read fails | Integration | Prior valid records retained; source is partial and replay-deduplicated | Fault fixture |
| ADR002-TST-004 | Explicitly authorized live read smoke | API | Only inspected read operations execute; no external state changes | Record safe counts/status only |

### Regression and analysis

- Regression suites to run: all FEATURE-01 and FEATURE-02 synthetic positive, negative, and edge scenarios.
- Static analysis: inspect agent/skill tool policies for any operation outside the allowlists and validate fixture JSON.
- Monitoring during rollout: connector operation names, frozen bounds, safe counts, retry count, status, denial codes, and zero mutations.

---

## Rollout and migration

- Migration steps: use installed connectors only after confirming the expected read operations and external grants; keep synthetic validation as the default evidence path.
- Backwards compatibility: connector changes are accepted only after contract/fixture updates preserve normalized outputs and denial behavior.
- Rollback: disable live connector use and continue fixture-only validation; do not fall back to direct provider APIs or expand permissions.

---

## References

- [Design](../01-DESIGN/DESIGN.md)
- [PLAN-01](../03-PLAN/PLAN-01-PHASE1-read-only-briefing.md)
- [Gmail intake contract](../../.codex/skills/email-manager/gmail-read-only-intake/references/contract.md)
- [Calendar intake contract](../../.codex/skills/email-manager/calendar-read-only-intake/references/contract.md)
- [ADR-001](ADR-001-codex-native-project-runtime.md)
- [ADR-003](ADR-003-schema-v1-local-state-and-markdown.md)

---

## Filing checklist

- [x] File saved under `.swe/02-ADR/ADR-002-installed-read-only-connectors.md`.
- [x] Status reflects the accepted PLAN-01 decision.
- [x] Links to related features, tests, and ADRs are filled in.
- [x] Diagram section contains a Mermaid diagram.
- [x] No design boundary changed; the existing read-only connector boundary is made explicit.
