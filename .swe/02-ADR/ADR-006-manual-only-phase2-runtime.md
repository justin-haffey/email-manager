# ADR-006: Manual-Only Phase 2 Runtime

Status: Rejected
Date: 2026-07-22
Related Features: [FEATURE-08](../04-FEATURE/FEATURE-08-reminder-scheduling-and-reconciliation.md), [FEATURE-13](../04-FEATURE/FEATURE-13-daily-summary-email.md), and [FEATURE-14](../04-FEATURE/FEATURE-14-weekly-summary-email.md)

> Rejected 2026-07-22: the owner requires a scheduler surfaced in the ChatGPT/Codex desktop scheduled-task experience. This ADR records no accepted replacement runtime.

---

## Implementation plan (step-by-step)

- [x] Record rejection of the manual-only Phase 2 runtime decision.
- [ ] Implement a bounded manual runner with required mode, frozen clock, timezone, and contained state root.
- [ ] Implement logical-window leases, missed-run eligibility, and safe health recording.
- [ ] Add mode, concurrency, DST, restart, and secret-free invocation fixtures.
- [ ] Run feature-local and Phase 1 regression suites.
- [ ] Create a new ADR and obtain separate authorization before evaluating or registering an unattended runtime.

---

## Context

PLAN-02 and FEATURE-08 require modes, leases, recovery, and reconciliation. The present runtime is an interactive, signed-in Codex/VS Code workflow. The plan identifies that nested CLI contexts may not expose desktop connector plugins, and repository governance forbids unattended schedule registration and Gmail/Calendar mutation without separate authorization.

The design's morning, urgent, follow-up, event-prep, and weekly cadences remain product guidance, not proof that an unattended runtime can safely access connectors.

Goals are deterministic manual execution and testable schedule-like windows without creating OS/Codex task state. Non-goals are selecting, registering, enabling, editing, or deleting any task/service/background job; establishing connector grants; or enabling Gmail delivery.

---

## Stakeholders (who needs this to be clear)

| Role                  | What they need to know        | Question answered                     |
| --------------------- | ----------------------------- | ------------------------------------- |
| Product / Owner       | Automation available now      | Are runs automatic or manual?         |
| Engineering           | Invocation and lease boundary | Which runtime executes Phase 2?       |
| Security / Operations | External-state posture        | Is a task or credential path created? |
| QA                    | Mode/recovery proof           | How is scheduling behavior tested?    |

---

## Decision

Phase 2 uses a manual-only PowerShell runner in the active project-scoped Codex environment; no unattended scheduler runtime or task registration is permitted in this phase.

Key points:

- The runner requires an explicit named mode (`morning`, `urgent`, `follow_up`, `event_prep`, `daily_summary`, or `weekly_summary`), caller-supplied frozen clock, `America/New_York` timezone, and explicit contained state root.
- Logical mode/window keys and contained leases provide single-run ownership and replay/restart reconciliation. A manual rerun processes only still-eligible records and never performs an unbounded stale catch-up.
- Only repository-local scripts, bounded mode policy, and non-secret inputs are accepted. No nested CLI is used as a connector-runtime substitute.
- Manual execution does not authorize Gmail delivery; ADR-004's separate gates remain controlling.
- No task specification is registered or enabled. A later unattended runtime needs a new ADR proving connector availability, least privilege, containment, registration/rollback behavior, and separate explicit authorization for external changes.

---

## Diagram

```mermaid
flowchart LR
    U[User starts manual runner] --> V[Validate mode clock timezone state root]
    V --> L[Acquire logical-window lease]
    L --> P[Derive compose and reconcile locally]
    P --> H[Record safe run health]
    P -. delivery gate .-> D[ADR-004 isolated delivery only when enabled]
    X[No scheduler or task] -. blocks .-> U
```

---

## Alternatives considered

### Windows Task Scheduler wrapper now

- Pros: familiar scheduled execution.
- Cons: unproven connector access and external task state.
- Rejected because: no runtime capability or registration authorization exists.

### Codex scheduled task now

- Pros: closer to the Codex workflow.
- Cons: may be non-interactive and lack connector plugins.
- Rejected because: permission and availability semantics are unverified.

### Manual-only execution

- Pros: deterministic testing within the existing trust boundary.
- Cons: no automatic cadence.
- Accepted because: it enables safe orchestration implementation without claiming an unproven unattended path.

---

## Consequences

### Positive

- FEATURE-08 can implement/test modes, leases, and recovery without external scheduler state.
- Later automation has a clean decision point and cannot be introduced accidentally.

### Negative / risks

- The user must initiate runs and may miss a cadence.
- A later scheduler ADR still requires implementation and evidence.

Mitigations: visible run health, bounded missed-run reconciliation, documented manual commands, and a future dedicated scheduler decision.

---

## Impact

### Code

- Affected modules: future reminder-scheduling skill and manual runner only.
- New boundary: runner owns validation, lease, mode/window calculation, and health output; it does not own Gmail permissions.
- No schedule toggle exists because no scheduler exists.

### Data / configuration

- Lease and run-health records use ADR-005 state after implementation.
- No task XML, service configuration, credential, or scheduler registration is created.
- Existing Phase 1 workflows remain manual/read-only; absent Phase 2 state is visible as unavailable.

### Documentation

- FEATURE-08 and summary features link to ADR-006.
- PLAN-02 records the runtime and registration decisions.
- DESIGN distinguishes policy cadence from operational automation.

---

## Verification

### Objectives

- Prove valid manual modes acquire one contained logical-window lease.
- Prove concurrent/restarted/manual-replay runs do not duplicate ownership or catch up unboundedly.
- Prove invalid mode, timezone, root, secret, or task-registration input is rejected with no external state change.
- Prove no scheduler/task API, service, or nested CLI fallback is invoked.

### Test environment

- Local Windows PowerShell, fake clock/connector, and isolated temporary state roots.
- Deterministic mode/lease/health/DST/sleep-wake fixtures; no external dependencies.

### Test commands

- test: `powershell -NoProfile -ExecutionPolicy Bypass -File .codex/skills/email-manager/reminder-scheduling/scripts/Test-ReminderScheduling.ps1` (to be implemented).
- regression: `powershell -NoProfile -ExecutionPolicy Bypass -File .codex/scripts/Test-Phase1Customizations.ps1`.
- static analysis: PowerShell parsing, exact repo/state policy, and absence of scheduler/task commands.

### New or changed tests

| ID                | Scenario                                                 | Level       | Expected result                              |
| ----------------- | -------------------------------------------------------- | ----------- | -------------------------------------------- |
| REMSCHED-POS-002  | Manual mode at fixed clock                               | Integration | One bounded logical window and health record |
| REMSCHED-NEG-003  | Task registration, secret, broad path, or nested runtime | Security    | Rejected with no external change             |
| REMSCHED-EDGE-003 | Concurrent or restarted run                              | Integration | One lease owner; replay-safe result          |
| REMSCHED-EDGE-004 | Missed run, DST, or sleep/wake                           | Integration | Eligible-only reconciliation                 |

### Regression and analysis

- Run FEATURE-05 through FEATURE-08 suites and Phase 1 aggregate verification when implemented.
- Observe only safe mode/window/lease/status/count/duration/warning fields.

---

## Rollout and migration

- Add only the manual runner and tests after ADR-005 state support exists; do not create a scheduled task.
- Existing manual Phase 1 runs are unchanged; schedule guidance remains non-operational.
- Rollback disables/removes the manual runner and retains safe state; no scheduler cleanup is needed.

---

## References

- [DESIGN](../01-DESIGN/DESIGN.md), section 15 and Phase 2.
- [PLAN-02](../03-PLAN/PLAN-02-PHASE2-reminder-emails.md).
- [ADR-001](ADR-001-codex-native-project-runtime.md), [ADR-004](ADR-004-exact-recipient-gmail-delivery.md), and [ADR-005](ADR-005-versioned-reminder-audit-state.md).
- [FEATURE-08](../04-FEATURE/FEATURE-08-reminder-scheduling-and-reconciliation.md), [FEATURE-13](../04-FEATURE/FEATURE-13-daily-summary-email.md), and [FEATURE-14](../04-FEATURE/FEATURE-14-weekly-summary-email.md).

---

## Filing checklist

- [X] File saved under `.swe/02-ADR/ADR-006-manual-only-phase2-runtime.md`.
- [X] Status reflects the user-approved decision; no task or external mutation is implied.
- [X] Links, tests, and ADRs are filled in.
- [X] Diagram section contains Mermaid.
- [X] DESIGN and PLAN-02 are synchronized.
