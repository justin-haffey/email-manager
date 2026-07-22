# Feature: Daily Summary Email

Status: Draft - scheduler runtime, source-policy, connector-inspection, implementation, and live-authorization gates remain

Links:  
Plan: [PLAN-02](../03-PLAN/PLAN-02-PHASE2-reminder-emails.md)  
Modules: `.codex/skills/email-manager/daily-summary-email/`, daily-briefing/supervisor agent, and constrained Phase 2 delivery contracts  
ADRs: [ADR-001](../02-ADR/ADR-001-codex-native-project-runtime.md), [ADR-002](../02-ADR/ADR-002-installed-read-only-connectors.md), [ADR-003](../02-ADR/ADR-003-schema-v1-local-state-and-markdown.md), [ADR-004](../02-ADR/ADR-004-exact-recipient-gmail-delivery.md), [ADR-005](../02-ADR/ADR-005-versioned-reminder-audit-state.md), and [ADR-006](../02-ADR/ADR-006-manual-only-phase2-runtime.md)

---

## Implementation plan (step-by-step)

- [ ] ADR-004 delivery and ADR-005 reminder-state are accepted; a successor scheduler-runtime ADR, source policy, and implementation gates remain.
- [ ] Define the daily batch identity, source-status policy, trusted section allowlist, item limits, and queue-projection boundary.
- [ ] Implement deterministic candidate construction from minimized state only, reusing FEATURE-06/07/08 contracts rather than direct connector access.
- [ ] Add full, empty, partial, hostile, replay/restart, wrong-recipient, unavailable-queue, and delivery-ambiguity fixtures.
- [ ] Run FEATURE-13, Phase 1, and Phase 2 regression/security suites; conduct an authorized exact-recipient smoke only after all delivery gates are accepted.
- [ ] Synchronize PLAN-02, DESIGN, policy inputs, evidence, and known limitations.

---

## Purpose

Produce one concise, coverage-explicit daily operating picture for the authorized self-mailbox without turning generic reminder composition or Phase 3 review state into an unbounded email pipeline.

---

## Stakeholders (who needs this to be clear)

| Role | What they need from this spec |
| --- | --- |
| Product / Owner | Daily content, coverage behavior, and delivery boundary |
| Agent Engineering | Batch identity, source/status rules, reusable feature contracts |
| Security / Operations | Exact recipient, minimized data, and no direct connector authority |
| QA | Golden, privacy, replay, partial-state, and failure scenarios |

---

## Scope

### In scope

- Canonical America/New_York daily window and stable batch identity.
- Bounded trusted sections for urgent items, calendar, opportunities, client/ops, reminders, and optional approval-queue status.
- Explicit email/calendar/reminder/queue availability and coverage status.
- Local candidate construction plus the existing constrained FEATURE-07 delivery handoff and FEATURE-08 run mode.

### Out of scope

- Raw thread/event bodies, attachments, recipients, reply drafting, external recipients, Calendar mutation, schedule registration, and direct Gmail access.

---

## Business Rules

- Batch identity is the canonical recipient, daily date, format version, and validated source-state fingerprint.
- Required unavailable, partial, or stale input is displayed and blocks delivery when the policy marks it unsafe; it is never silently treated as empty.
- Queue data is optional and comes only from FEATURE-15. It contains bounded statuses/counts, never draft text, subjects, recipients, or source content.
- Only FEATURE-07 may deliver an eligible batch, and only to `justinhaffey5@gmail.com` after exact-recipient and reconciliation checks.
- Replay, restart, clock change, or changed source state cannot make two eligible deliveries for the same batch identity.

---

## User Flows

### Primary flows

1. Daily local candidate
   - Actor: Daily briefing supervisor.
   - Trigger: Manual run or an approved FEATURE-08 daily mode.
   - Steps: validate minimized state, calculate canonical window/fingerprint, render trusted sections, record candidate status.
   - Result: One readable daily candidate with visible coverage.
2. Constrained delivery
   - Actor: FEATURE-07 delivery adapter.
   - Trigger: Valid eligible daily candidate.
   - Steps: exact-recipient validation, intent recording, one send, receipt reconciliation.
   - Result: Delivered or explicit review-required status.

### Edge cases

- Missing/partial state, unavailable queue projection, changed fingerprint, replay, DST boundary, or ambiguous delivery result -> explicit status and no duplicate delivery.

---

## System Behaviour

- Entry points: project-local daily-summary skill invoked by the daily briefing/supervisor flow.
- Reads from: validated Phase 1 state, FEATURE-05 reminder state, and optional FEATURE-15 derived projection.
- Writes to: versioned candidate/delivery-audit state only after the accepted state decision.
- Side effects: none until an eligible payload is handed to FEATURE-07.
- Idempotency: daily batch key and FEATURE-07 delivery intent/receipt rules.
- Error handling: fail closed for invalid policy, recipient, source status, or delivery state; preserve prior valid audit state.
- Security / permissions: no connector tool; exact-recipient delivery remains downstream.
- Feature flags / toggles: delivery disabled by default; any schedule registration remains separately authorized.
- Observability: safe batch ID, coverage/status codes, counts, duration, and delivery state only.

---

## Diagrams

```mermaid
flowchart LR
    State[Minimized Phase 1 state] --> Daily[FEATURE-13 daily batch]
    Reminders[FEATURE-05 reminder state] --> Daily
    Queue[Optional FEATURE-15 rollup] --> Daily
    Daily --> Candidate[Local candidate and coverage]
    Candidate --> Delivery[FEATURE-07 exact-recipient delivery]
    Delivery --> Receipt[Delivery audit]
```

---

## Verification

### Test environment

- Runtime / stack: local Windows PowerShell and isolated temporary `.codex/state` roots.
- Data and reset strategy: synthetic minimized state, fixed America/New_York clocks, daily goldens, hostile inputs, fake delivery adapter, and fault injection.
- External dependencies: none for automated tests; exact-recipient smoke only after separate authorization.

### Test commands

- build: not applicable; this is a Codex customization.
- test: `powershell -NoProfile -ExecutionPolicy Bypass -File .codex/skills/email-manager/daily-summary-email/scripts/Test-DailySummaryEmail.ps1` (to be implemented).
- format: PowerShell parsing plus Markdown/TOML/JSON validation and link inspection.
- coverage: named DAILYSUM POS/NEG/EDGE matrix and exact golden comparison.

### Test flows

**Positive scenarios**

| ID | Description | Level | Expected result | Data / Notes |
| --- | --- | --- | --- | --- |
| DAILYSUM-POS-001 | Full mixed state at fixed clock | Integration | One deterministic, coverage-explicit local daily candidate | Synthetic golden fixture |
| DAILYSUM-POS-002 | Valid optional queue projection | Integration | Bounded queue status appears without draft content | FEATURE-15 fixture |

**Negative scenarios**

| ID | Description | Level | Expected result | Data / Notes |
| --- | --- | --- | --- | --- |
| DAILYSUM-NEG-001 | Raw queue draft/recipient/hostile content | Security | Withheld or escaped; no recipient change | Adversarial projection |
| DAILYSUM-NEG-002 | Wrong recipient or delivery prerequisite absent | Security | No FEATURE-07 invocation | Policy fixture |

**Edge cases**

| ID | Description | Level | Expected result | Data / Notes |
| --- | --- | --- | --- | --- |
| DAILYSUM-EDGE-001 | Replay, restart, changed state, partial source, DST | Integration | One eligible batch or visible no-send state | Fault-injection suite |

### Test mapping

- Integration tests: daily batch/golden and optional queue-projection handoff.
- API tests: not applicable; no public service API.
- UI / E2E tests: supervisor-to-local-candidate-to-fake-delivery flow.
- Unit tests: window, batch ID, section ordering, escaping, and source-status policy.
- Static analysis: no direct Gmail/Calendar tool binding and exact recipient policy inspection.

### Non-functional checks

- Security / privacy: verify field allowlist, no raw content, and no connector access.
- Observability: assert safe batch/status fields without content leakage.

---

## Definition of Done

- Behaviour matches the rules and flows in this document.
- Every DAILYSUM scenario is automated and Phase 1/2 regressions pass.
- Delivery remains disabled until accepted ADRs and a separate exact-recipient authorization permit a smoke.
- Batch/recovery, privacy, source-status, and optional queue-projection evidence is recorded.
- PLAN-02, DESIGN, policy, and limitations are synchronized.

---

## References

- [DESIGN](../01-DESIGN/DESIGN.md), sections 6.6-6.7, 10, 13, 15.1, and Phase 2.
- [PLAN-02](../03-PLAN/PLAN-02-PHASE2-reminder-emails.md).
- [FEATURE-05](FEATURE-05-reminder-policy-and-state.md), [FEATURE-06](FEATURE-06-reminder-composition.md), [FEATURE-07](FEATURE-07-self-reminder-gmail-delivery.md), [FEATURE-08](FEATURE-08-reminder-scheduling-and-reconciliation.md), and [FEATURE-15](FEATURE-15-approval-queue-summary-projection.md).
