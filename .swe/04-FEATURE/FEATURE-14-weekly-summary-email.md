# Feature: Weekly Summary Email

Status: Draft - scheduler runtime, source-policy, connector-inspection, implementation, and live-authorization gates remain

Links:  
Plan: [PLAN-02](../03-PLAN/PLAN-02-PHASE2-reminder-emails.md)  
Modules: `.codex/skills/email-manager/weekly-summary-email/`, reminder supervisor, and constrained Phase 2 delivery contracts  
ADRs: [ADR-001](../02-ADR/ADR-001-codex-native-project-runtime.md), [ADR-002](../02-ADR/ADR-002-installed-read-only-connectors.md), [ADR-003](../02-ADR/ADR-003-schema-v1-local-state-and-markdown.md), [ADR-004](../02-ADR/ADR-004-exact-recipient-gmail-delivery.md), [ADR-005](../02-ADR/ADR-005-versioned-reminder-audit-state.md), and [ADR-006](../02-ADR/ADR-006-manual-only-phase2-runtime.md)

---

## Implementation plan (step-by-step)

- [ ] Finalize canonical weekly window, retention/coverage policy, and aggregate-section limits.
- [ ] Reuse accepted Phase 2 state, composition, ADR-004 delivery, and scheduling contracts; do not introduce direct connector reads.
- [ ] Implement deterministic weekly candidate construction and delivery eligibility.
- [ ] Add period-boundary, DST, empty, partial, hostile, replay/restart, and wrong-recipient fixtures.
- [ ] Run feature and Phase 1/2 regression/security suites; perform no live send without separate authorization.
- [ ] Synchronize PLAN-02, DESIGN, policy inputs, evidence, and limitations.

---

## Purpose

Produce one bounded weekly trend and follow-up review that makes its period and coverage explicit, rather than inferring that unavailable retained state means no activity.

---

## Stakeholders (who needs this to be clear)

| Role | What they need from this spec |
| --- | --- |
| Product / Owner | Week definition, summary content, and noise boundary |
| Engineering | Period key, aggregation rules, and shared delivery contracts |
| Security / Operations | Minimized state, exact-recipient boundary, and no learning side effect |
| QA | Week-boundary, gap, replay, and privacy fixtures |

---

## Scope

### In scope

- Prior Monday-through-Sunday America/New_York period selection.
- Bounded active-opportunity, recruiter-quality, client-obligation, missed-follow-up, and upcoming-calendar sections.
- Explicit source/retention coverage and deterministic weekly batch identity.
- Local candidate construction and reuse of FEATURE-07/08 only after their gates are accepted.

### Out of scope

- Adaptive/feedback learning, raw history exports, thread-by-thread sends, external recipients, schedule registration, and Calendar mutation.

---

## Business Rules

- The visible period and identity use one canonical timezone, recipient, format version, and source fingerprint.
- A coverage gap or partial retention is displayed; it does not become a zero count or an inferred trend.
- Weekly aggregates use only minimized fields and configured limits; raw mail, event descriptions, attachments, and identity data are excluded.
- Delivery and retry behavior are inherited from FEATURE-07, while execution mode/registration remain FEATURE-08 responsibilities.
- Repeated runs for the same period cannot create more than one eligible delivery identity.

---

## User Flows

### Primary flows

1. Weekly local candidate
   - Actor: Reminder supervisor.
   - Trigger: Manual weekly mode or a separately approved schedule.
   - Steps: calculate canonical prior week, validate coverage, aggregate minimized fields, render candidate.
   - Result: Bounded weekly candidate with an explicit period and coverage.

### Edge cases

- DST, a Monday boundary, incomplete retained state, stale source, replay, or delivery ambiguity -> correct period/status and no duplicate send.

---

## System Behaviour

- Entry points: project-local weekly-summary skill through the Phase 2 supervisor.
- Reads from: validated minimized Phase 1 and reminder/delivery state only.
- Writes to: versioned candidate/delivery audit after the state decision.
- Side effects: none until FEATURE-07 receives an eligible payload.
- Idempotency: weekly period/batch key plus shared delivery reconciliation.
- Error handling: coverage-unavailable and unsafe delivery states are visible and fail closed.
- Security / permissions: no direct Gmail or Calendar binding; exact recipient is controlled by FEATURE-07.
- Feature flags / toggles: delivery disabled by default; weekly task registration is separately authorized.
- Observability: safe period key, coverage/status codes, counts, and delivery outcome only.

---

## Diagrams

```mermaid
flowchart LR
    State[Minimized retained state] --> Week[FEATURE-14 weekly aggregation]
    Reminder[Reminder and delivery state] --> Week
    Week --> Candidate[Local weekly candidate]
    Candidate --> Delivery[FEATURE-07 constrained delivery]
```

---

## Verification

### Test environment

- Runtime / stack: local Windows PowerShell and isolated temporary `.codex/state` roots.
- Data and reset strategy: fixed weekly clocks, boundary/DST fixtures, partial-retention fixtures, goldens, fake delivery, and fault injection.
- External dependencies: none for automated tests; live delivery is separately authorized.

### Test commands

- build: not applicable; this is a Codex customization.
- test: `powershell -NoProfile -ExecutionPolicy Bypass -File .codex/skills/email-manager/weekly-summary-email/scripts/Test-WeeklySummaryEmail.ps1` (to be implemented).
- format: PowerShell parsing plus Markdown/TOML/JSON validation and link inspection.
- coverage: named WEEKLYSUM POS/NEG/EDGE matrix and exact golden comparison.

### Test flows

**Positive scenarios**

| ID | Description | Level | Expected result | Data / Notes |
| --- | --- | --- | --- | --- |
| WEEKLYSUM-POS-001 | Complete preceding-week fixture | Integration | Deterministic bounded candidate with visible period | Weekly golden |
| WEEKLYSUM-POS-002 | Mixed opportunity/client/calendar state | Integration | Correct trusted aggregate sections | Synthetic fixture |

**Negative scenarios**

| ID | Description | Level | Expected result | Data / Notes |
| --- | --- | --- | --- | --- |
| WEEKLYSUM-NEG-001 | Partial retention or raw history input | Security | Gap is explicit; raw fields withheld | Policy fixture |
| WEEKLYSUM-NEG-002 | Wrong recipient or unaccepted delivery path | Security | No connector invocation | Delivery-policy fixture |

**Edge cases**

| ID | Description | Level | Expected result | Data / Notes |
| --- | --- | --- | --- | --- |
| WEEKLYSUM-EDGE-001 | DST, period boundary, replay, restart | Integration | Correct period and one eligible identity | Fault-injection suite |

### Test mapping

- Integration tests: period aggregation, candidate handoff, and fake delivery.
- API tests: not applicable.
- UI / E2E tests: supervisor weekly mode to local candidate.
- Unit tests: period boundaries, item limits, escaping, coverage policy, and identity.
- Static analysis: no direct connector access and exact-recipient policy inspection.

### Non-functional checks

- Privacy: aggregate only allowlisted minimized fields.
- Reliability: verify fixed-clock, DST, replay, and restart behavior.

---

## Definition of Done

- All WEEKLYSUM scenarios are automated with exact-golden and fault-injection evidence.
- Period/coverage behavior, privacy limits, and duplicate prevention are demonstrated.
- Delivery and schedule registration remain disabled unless separately accepted and authorized.
- PLAN-02, DESIGN, and implementation evidence are synchronized.

---

## References

- [DESIGN](../01-DESIGN/DESIGN.md), sections 6.6-6.7, 13, 15.5, and Phase 2.
- [PLAN-02](../03-PLAN/PLAN-02-PHASE2-reminder-emails.md).
- [FEATURE-05](FEATURE-05-reminder-policy-and-state.md), [FEATURE-06](FEATURE-06-reminder-composition.md), [FEATURE-07](FEATURE-07-self-reminder-gmail-delivery.md), [FEATURE-08](FEATURE-08-reminder-scheduling-and-reconciliation.md), and [FEATURE-13](FEATURE-13-daily-summary-email.md).
