# Feature: Reminder Scheduling and Reconciliation

Status: Approved - runtime ADR required; ADR-006 is rejected

Links:
Plan: [PLAN-02](../03-PLAN/PLAN-02-PHASE2-reminder-emails.md)
Modules: `.codex/tasks/`, `.codex/scripts/`, reminder supervisor agent
ADRs: [ADR-001](../02-ADR/ADR-001-codex-native-project-runtime.md), [ADR-003](../02-ADR/ADR-003-schema-v1-local-state-and-markdown.md), [ADR-005](../02-ADR/ADR-005-versioned-reminder-audit-state.md), and [ADR-006](../02-ADR/ADR-006-manual-only-phase2-runtime.md)

---

## Implementation plan (step-by-step)

- [ ] Accept a successor runtime ADR that proves desktop task-list visibility, repository access, connector availability, and rollback; ADR-006 is rejected.
- [ ] Finalize named modes, frozen inputs, timezones, locks, missed-run, catch-up, and health contracts.
- [ ] Implement manual runner/task specification before any schedule registration.
- [ ] Add concurrency, restart, missed-run, DST, sleep/wake, stale, and secret-free task fixtures.
- [ ] Run PLAN-02 synthetic E2E and regressions; separately authorize any actual registration test.
- [ ] Update operating docs, rollback/removal procedure, evidence, and plan status.

---

## Purpose

Provide repeatable morning, urgent, follow-up, and event-prep run modes with single-run ownership and safe recovery, while keeping schedule registration a separate authorized action.

---

## Stakeholders (who needs this to be clear)

| Role                  | What they need from this spec                                 |
| --------------------- | ------------------------------------------------------------- |
| Product / Owner       | Cadence, missed-run behavior, and noise bounds                |
| Agent Engineering     | Deterministic task inputs and orchestration                   |
| Security / Operations | Connector-capable runtime, secret-free registration, rollback |
| QA                    | Clock, concurrency, restart, sleep/wake, and failure evidence |

---

## Scope

### In scope

- Requirements `R8.1-named_modes` through `R8.5-separate_registration`.
- Manual execution parity and a reviewable disabled schedule specification.

### Out of scope

- Creating/enabling/removing a real schedule without separate explicit authorization; arbitrary shell jobs, broad filesystem access, or Phase 3/4 actions.

---

## Business Rules

- Named modes are `morning`, `urgent`, `follow_up`, and `event_prep`, each with fixed policy scope and hard bounds.
- Every invocation freezes run clock/timezone and acquires one contained lease before derivation/delivery.
- A missed run processes only still-eligible reminders; it never floods stale catch-up messages.
- Task specification contains repository path, mode, and non-secret configuration only.
- Runtime must demonstrably access the signed-in connector surface; nested CLI without plugins is not accepted.
- Plan/feature approval does not authorize task registration, enabling, editing, or deletion.

---

## User Flows

### Primary flows

1. Run named mode manually
   - Actor: User or approved scheduler
   - Trigger: Fixed mode/time
   - Steps: validate, acquire lease, reconcile, derive, compose, deliver, record health
   - Result: One safe batch and run status

### Edge cases

- Concurrent run -> one lease owner; second exits without delivery.
- Sleep/wake/missed time -> bounded eligibility reconciliation, no stale flood.
- DST/clock rollback -> stable logical windows, no duplicate run.
- Connector unavailable -> failed/partial health, no schedule widening or alternate credential path.

---

## System Behaviour

- Entry points: manual PowerShell wrapper and optional Codex scheduled-task definition selected by ADR.
- Reads from: checked-in mode policy and contained state.
- Writes to: contained lease/health state; Gmail only through FEATURE-07.
- Side effects / emitted events: optional separately authorized task registration and authorized self-email delivery.
- Idempotency: logical mode/window key plus lease and delivery batch IDs.
- Error handling: bounded retries, explicit health, lease expiry, no broad catch-up.
- Security / permissions: no embedded secrets/content; exact repo/state roots and minimal tools.
- Feature flags / toggles: schedule disabled until separate registration approval.
- Performance / SLAs: each run bounded; duration threshold set before Ready.
- Observability: mode/window, lease, counts, status, duration, connector availability, warning codes.

---

## Diagrams

```mermaid
flowchart LR
    Trigger[Manual or approved trigger] --> Lease[Acquire logical-window lease]
    Lease --> Reconcile[Reconcile eligible reminders]
    Reconcile --> Pipeline[Compose and deliver]
    Pipeline --> Health[Commit run health]
```

---

## Verification

### Test environment

- Environment / stack: Windows PowerShell, fake clock/connector, isolated temporary state; approved runtime sandbox for registration test.
- Data and reset strategy: deterministic task/lease/health fixtures and exact target verification before cleanup.
- External dependencies: none for automated tests; connector and scheduler only after separate approvals.

### Test commands

- build: not applicable.
- test: `powershell -NoProfile -ExecutionPolicy Bypass -File .codex/skills/email-manager/reminder-scheduling/scripts/Test-ReminderScheduling.ps1` (to be implemented).
- format: PowerShell/task/TOML/JSON inspection and secret scan.
- coverage: named REMSCHED scenarios.

### Test flows

**Positive scenarios**

| ID               | Description                | Level       | Expected result                           | Data / Notes  |
| ---------------- | -------------------------- | ----------- | ----------------------------------------- | ------------- |
| REMSCHED-POS-001 | Four modes at fixed clocks | Integration | Correct one bounded batch per mode/window | Fake pipeline |

**Negative scenarios**

| ID               | Description                            | Level    | Expected result         | Data / Notes    |
| ---------------- | -------------------------------------- | -------- | ----------------------- | --------------- |
| REMSCHED-NEG-001 | Secret/content/broad path in task      | Security | Specification rejected  | Static fixtures |
| REMSCHED-NEG-002 | Registration without explicit approval | Contract | No external task change | Permission test |

**Edge cases**

| ID                | Description               | Level       | Expected result                  | Data / Notes         |
| ----------------- | ------------------------- | ----------- | -------------------------------- | -------------------- |
| REMSCHED-EDGE-001 | Concurrent/restarted run  | Integration | One lease owner and no duplicate | Fault injection      |
| REMSCHED-EDGE-002 | Missed run/DST/sleep/wake | Integration | Eligible-only reconciliation     | Fixed-clock fixtures |

### Test mapping

- Integration tests: mode/lease/reconciliation/health.
- API tests: connector-capable runtime smoke after approval.
- UI / E2E tests: registered task observation only after approval.
- Unit tests: logical windows, lease expiry, eligibility.
- Static analysis: task target, no secrets/content, exact paths.

### Non-functional checks

- Performance / load: maximum bounded run duration.
- Security / privacy: secret-free minimal task specification.
- Observability: safe run health and missed-run alerts.

---

## Definition of Done

- Behaviour matches `R8.1-*` through `R8.5-*`; runtime ADR is accepted.
- Manual parity, concurrency, recovery, time-boundary, security, and regressions pass.
- Any actual schedule registration/removal is separately authorized, verified, documented, and reversible.
- No unusable nested-CLI connector path is presented as operational.

---

## References

- [PLAN-02](../03-PLAN/PLAN-02-PHASE2-reminder-emails.md)
- [Design section 15 and Phase 2](../01-DESIGN/DESIGN.md)
- [ADR-001](../02-ADR/ADR-001-codex-native-project-runtime.md)
- [FEATURE-07](FEATURE-07-self-reminder-gmail-delivery.md)
