# Feature: Reminder Policy and State

Status: Approved

Links:
Plan: [PLAN-02](../03-PLAN/PLAN-02-PHASE2-reminder-emails.md)
Modules: `.codex/skills/email-manager/reminder-policy/`, `.codex/state/`
ADRs: [ADR-001](../02-ADR/ADR-001-codex-native-project-runtime.md), [ADR-003](../02-ADR/ADR-003-schema-v1-local-state-and-markdown.md), and [ADR-005](../02-ADR/ADR-005-versioned-reminder-audit-state.md)

---

## Implementation plan (step-by-step)

- [x] Accept ADR-005 for versioned reminder-state, retention, and rollback.
- [ ] Finalize `reminder-policy.md`, reminder kinds, due-time, lifecycle, suppression, and stale rules.
- [ ] Implement a project-local reminder policy/state skill and deterministic helper.
- [ ] Add positive, negative, edge, privacy, replay, retention, and atomic-recovery fixtures.
- [ ] Run feature and PLAN-01 regression commands; record evidence.
- [ ] Update agent bindings, state documentation, plan status, and remaining limitations.

---

## Purpose

Derive stable, auditable reminder lifecycle records from minimized Phase 1 state so later composition and delivery cannot create duplicate, invented, or stale reminders.

---

## Stakeholders (who needs this to be clear)

| Role                  | What they need from this spec                                       |
| --------------------- | ------------------------------------------------------------------- |
| Product / Owner       | Which facts create reminders and when they are suppressed           |
| Agent Engineering     | Deterministic rules, IDs, lifecycle, and source binding             |
| Security / Operations | Minimized storage, retention, containment, rollback                 |
| QA                    | Executable due-time, replay, malformed, DST, and recovery scenarios |

---

## Scope

### In scope

- Requirements `R5.1-derive_reminders` through `R5.5-audit_lifecycle` from PLAN-02.
- `reply_due`, `follow_up_due`, `meeting_prep`, `calendar_conflict`, `client_ops_urgent`, `interview_confirmation`, `resume_needed`, `rate_needed`, and `waiting_on_external_party` candidates.

### Out of scope

- Message rendering, Gmail delivery, schedule registration, response drafting, Calendar mutation, or connector rereads.

---

## Business Rules

- Read only canonical minimized state and checked-in reminder policy at a caller-supplied frozen clock.
- Stable reminder identity includes kind, stable related source identity, policy version, and logical due window.
- Missing, partial, stale, conflicting, or unsupported facts remain review-only or produce no reminder; never invent a deadline.
- Equivalent pending/delivered reminders suppress replay; a source/policy change may supersede but not overwrite audit history silently.
- Lifecycle is `pending|approved|delivering|delivered|failed|suppressed|stale|superseded`; delivery state transitions belong to FEATURE-07.
- Durable schema changes follow side-by-side migration and rollback rules; Phase 1 correlated v1 remains untouched.

---

## User Flows

### Primary flows

1. Derive reminders
   - Actor: Reminder supervisor
   - Trigger: Named run mode with frozen clock
   - Steps: validate state/policy, derive candidates, deduplicate, atomically commit
   - Result: Safe counts and canonical reminder records

### Edge cases

- Replay/restart -> one logical candidate and byte-equivalent canonical state.
- DST/quiet-hours boundary -> offset-aware due time or explicit uncertainty.
- Corrupt/malformed/prohibited input -> reject before replacement and preserve prior valid state.
- Changed source or expired evidence -> mark stale/superseded; never deliver unchanged.

---

## System Behaviour

- Entry points: project skill and deterministic PowerShell helper.
- Reads from: `.codex/state/correlated/v1/records.jsonl` and exact reminder-policy KB file.
- Writes to: versioned contained reminder state selected by the required ADR.
- Side effects / emitted events: local atomic state replacement only.
- Idempotency: stable logical ID plus canonical replay merge.
- Error handling: safe code, counts, status, and prior-state preservation.
- Security / permissions: no connector, network, send, Calendar, or scheduler tools.
- Feature flags / toggles: none; policy inputs are bounded and validated.
- Performance / SLAs: bounded by Phase 1 retained records and explicit item limits; measured threshold set before Ready.
- Observability: safe candidate/lifecycle counts, mode, policy version, duration, and warning codes.

---

## Diagrams

```mermaid
flowchart LR
    State[Phase 1 minimized state] --> Validate[Validate policy and clock]
    Policy[Reminder policy] --> Validate
    Validate --> Derive[Derive and deduplicate]
    Derive --> ReminderState[Versioned reminder state]
```

---

## Verification

### Test environment

- Environment / stack: Windows PowerShell, temporary exact `.codex/state` roots.
- Data and reset strategy: synthetic minimized state/policy fixtures, fixed clocks, fault injection, contained cleanup.
- External dependencies: none.

### Test commands

- build: not applicable.
- test: `powershell -NoProfile -ExecutionPolicy Bypass -File .codex/skills/email-manager/reminder-policy/scripts/Test-ReminderPolicy.ps1` (to be implemented).
- format: PowerShell parse plus JSON/Markdown validation.
- coverage: named REMSTATE scenarios; no numeric threshold.

### Test flows

**Positive scenarios**

| ID               | Description             | Level       | Expected result                          | Data / Notes              |
| ---------------- | ----------------------- | ----------- | ---------------------------------------- | ------------------------- |
| REMSTATE-POS-001 | Supported source states | Integration | Correct kinds/priorities/source bindings | Mixed fixed-clock fixture |
| REMSTATE-POS-002 | Due-time policy         | Unit        | Exact offset-aware due times             | Quiet-hours/DST fixtures  |

**Negative scenarios**

| ID               | Description                                | Level    | Expected result                             | Data / Notes      |
| ---------------- | ------------------------------------------ | -------- | ------------------------------------------- | ----------------- |
| REMSTATE-NEG-001 | Missing, sensitive, malformed, stale facts | Security | No invented reminder; prior state preserved | Negative fixtures |

**Edge cases**

| ID                | Description                              | Level       | Expected result       | Data / Notes       |
| ----------------- | ---------------------------------------- | ----------- | --------------------- | ------------------ |
| REMSTATE-EDGE-001 | Replay/restart/duplicate source          | Integration | One logical reminder  | Repeated candidate |
| REMSTATE-EDGE-002 | Interrupted replacement/version mismatch | Integration | Rollback-safe failure | Fault injection    |

### Test mapping

- Integration tests: derivation, commit, replay, retention, lifecycle.
- API tests: none.
- UI / E2E tests: PLAN-02 synthetic pipeline.
- Unit tests: due time, IDs, policy predicates.
- Static analysis: exact field/tool/path inspection.

### Non-functional checks

- Performance / load: bounded maximum-record fixture and measured duration.
- Security / privacy: prohibited fields/values and no connector tools.
- Observability: safe status/count assertions only.

---

## Definition of Done

- Behaviour matches `R5.1-*` through `R5.5-*` and every verification row passes.
- Accepted state ADR, migration, rollback, retention, and policy contracts are implemented.
- PLAN-01 regression stays green and no connector/external side effect occurs.
- Documentation and review evidence are synchronized; status advances only after review.

---

## References

- [PLAN-02](../03-PLAN/PLAN-02-PHASE2-reminder-emails.md)
- [Design sections 6.5, 12.3, 15-16, and 18.6](../01-DESIGN/DESIGN.md)
- [ADR-003](../02-ADR/ADR-003-schema-v1-local-state-and-markdown.md)
