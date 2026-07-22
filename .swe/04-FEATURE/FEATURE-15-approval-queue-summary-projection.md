# Feature: Approval-Queue Summary Projection

Status: Draft - queue storage and retention ADR required

Links:  
Plan: [PLAN-03](../03-PLAN/PLAN-03-PHASE3-human-approved-drafting.md)  
Modules: `.codex/skills/email-manager/approval-queue-summary-projection/`, human-approval queue, and daily-summary consumer boundary  
ADRs: [ADR-001](../02-ADR/ADR-001-codex-native-project-runtime.md), [ADR-002](../02-ADR/ADR-002-installed-read-only-connectors.md), and [ADR-003](../02-ADR/ADR-003-schema-v1-local-state-and-markdown.md)

---

## Implementation plan (step-by-step)

- [ ] Accept the queue storage/versioning and retention decision required by FEATURE-12.
- [ ] Finalize the projection field allowlist, availability states, format version, fingerprint, and consumer contract.
- [ ] Implement deterministic derived local projection without a separate mutable store or connector binding.
- [ ] Add available, empty, stale, partial, unavailable, corrupted, hostile, and changed-fingerprint fixtures.
- [ ] Run FEATURE-15 and Phase 3 security/regression suites, including proof that delivery tools are unreachable.
- [ ] Synchronize PLAN-03, PLAN-02 consumer assumptions, DESIGN, evidence, and limitations.

---

## Purpose

Expose only the queue status a daily summary needs—availability, bounded counts, kinds, and stale state—without exposing drafts or converting a local approval action into email delivery authority.

---

## Stakeholders (who needs this to be clear)

| Role | What they need from this spec |
| --- | --- |
| Product / Owner | What the daily summary may say about pending review work |
| Engineering | Queue-to-projection contract and invalidation behavior |
| Security / Operations | Strict field denylist and no connector/delivery path |
| QA | Availability, privacy, fingerprint, and cross-phase fixtures |

---

## Scope

### In scope

- Derived local queue availability, bounded candidate-kind/state counts, stale/partial markers, format version, and queue/source fingerprint.
- Deterministic local consumer handoff to FEATURE-13.

### Out of scope

- Draft bodies, subjects, recipients, source details, exports, Gmail drafts, recipient selection, send intent, scheduling, and every Gmail/Calendar operation.

---

## Business Rules

- The projection is derived only from validated FEATURE-12 state and never persists a second mutable copy by default.
- Allowed fields are availability, format version, fingerprint, bounded counts by approved kind/state, and safe warning codes.
- Empty, partial, stale, unavailable, and corrupted states are semantically distinct.
- A changed queue/source fingerprint invalidates a previously returned projection.
- FEATURE-15 cannot invoke FEATURE-07, expose a recipient, or state/imply that any email was delivered.

---

## User Flows

### Primary flows

1. Local projection request
   - Actor: Phase 2 daily-summary consumer.
   - Trigger: Candidate composition asks for queue status.
   - Steps: validate queue state and fingerprint, derive allowlisted status, return available projection or explicit unavailable state.
   - Result: Daily summary can show bounded queue status without direct queue access.

### Edge cases

- Expired, changed, corrupted, unsupported, or hostile queue data -> explicit unavailable/stale state and no connector call.

---

## System Behaviour

- Entry points: local project skill between FEATURE-12 and FEATURE-13.
- Reads from: validated versioned FEATURE-12 queue state.
- Writes to: none by default; diagnostics remain in the caller's safe audit context.
- Side effects: none.
- Idempotency: pure deterministic derivation from one queue fingerprint.
- Error handling: reject unsupported/corrupt states and return safe availability codes.
- Security / permissions: no Gmail/Calendar connector, recipient, send-intent, or scheduler field exists.
- Feature flags / toggles: consumer may be disabled; unavailable state remains explicit.
- Observability: format version, safe counts, availability, and fingerprint only.

---

## Diagrams

```mermaid
flowchart LR
    Queue[FEATURE-12 validated queue] --> Projection[FEATURE-15 allowlisted projection]
    Projection --> Daily[FEATURE-13 local daily candidate]
    Projection -. no connector authority .-> Blocked[No Gmail or Calendar tools]
```

---

## Verification

### Test environment

- Runtime / stack: local Windows PowerShell and isolated temporary versioned queue-state roots.
- Data and reset strategy: synthetic queue fixtures for every lifecycle/availability state, fixed fingerprints, hostile fields, and corruption injection.
- External dependencies: none.

### Test commands

- build: not applicable; this is a Codex customization.
- test: `powershell -NoProfile -ExecutionPolicy Bypass -File .codex/skills/email-manager/approval-queue-summary-projection/scripts/Test-ApprovalQueueSummaryProjection.ps1` (to be implemented).
- format: PowerShell parsing plus Markdown/TOML/JSON validation and no-connector policy inspection.
- coverage: named QUEUESUM POS/NEG/EDGE matrix and projection golden comparison.

### Test flows

**Positive scenarios**

| ID | Description | Level | Expected result | Data / Notes |
| --- | --- | --- | --- | --- |
| QUEUESUM-POS-001 | Valid mixed queue lifecycle | Integration | Deterministic bounded projection | Queue fixture |
| QUEUESUM-POS-002 | Empty and unavailable queue states | Unit/Integration | Semantically distinct safe statuses | State fixtures |

**Negative scenarios**

| ID | Description | Level | Expected result | Data / Notes |
| --- | --- | --- | --- | --- |
| QUEUESUM-NEG-001 | Draft content, recipient, source body, hostile field | Security | Withheld/escaped; no leak | Adversarial fixture |
| QUEUESUM-NEG-002 | Send, schedule, recipient, or connector request | Security | No such operation is reachable | Tool-policy test |

**Edge cases**

| ID | Description | Level | Expected result | Data / Notes |
| --- | --- | --- | --- | --- |
| QUEUESUM-EDGE-001 | Source update, expiry, corruption, unsupported version | Integration | Explicit stale/unavailable projection | Fault-injection suite |

### Test mapping

- Integration tests: validated queue to projection to daily-summary consumer.
- API tests: not applicable.
- UI / E2E tests: local approval lifecycle followed by local projection request.
- Unit tests: field allowlist, status mapping, counts, format version, and fingerprint checks.
- Static analysis: verify connector, recipient, and send-intent surfaces are absent.

### Non-functional checks

- Security / privacy: adversarial data must not enter the projection.
- Reliability: projection is deterministic and requires no mutable duplicate state.

---

## Definition of Done

- All QUEUESUM scenarios pass from synthetic queue fixtures.
- Field allowlist, no-connector boundary, and fingerprint invalidation are verified.
- FEATURE-13 consumes only the documented projection, with unavailable state visible.
- Queue ADR, PLAN-02, PLAN-03, DESIGN, and evidence remain synchronized.

---

## References

- [DESIGN](../01-DESIGN/DESIGN.md), sections 6.7, 10, 13, 17, and Phase 3.
- [PLAN-03](../03-PLAN/PLAN-03-PHASE3-human-approved-drafting.md) and [PLAN-02](../03-PLAN/PLAN-02-PHASE2-reminder-emails.md).
- [FEATURE-12](FEATURE-12-human-approval-queue.md) and [FEATURE-13](FEATURE-13-daily-summary-email.md).
