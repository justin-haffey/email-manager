# Feature: Conservative Calendar Automation

Status: Draft - current read-only connector ADR blocks all mutation

Links:  
Plan: [PLAN-04](../03-PLAN/PLAN-04-PHASE4-conservative-calendar-automation.md)  
Modules: `.codex/skills/email-manager/conservative-calendar-automation/`, calendar coordinator, and future decision-gated Calendar adapter  
ADRs: [ADR-001](../02-ADR/ADR-001-codex-native-project-runtime.md), [ADR-002](../02-ADR/ADR-002-installed-read-only-connectors.md), and [ADR-003](../02-ADR/ADR-003-schema-v1-local-state-and-markdown.md)

---

## Implementation plan (step-by-step)

- [ ] Accept a mutation-specific ADR and explicit authorization before exposing any mutable Calendar operation.
- [ ] Finalize strict eligibility/review policy, trusted evidence contract, dry-run result schema, and audit/recovery requirements.
- [ ] Implement deterministic dry-run evaluation from normalized local state with no connector mutation.
- [ ] Add trusted, unknown, conflicting, incomplete, sensitive, stale, replay, and future ambiguous-action fixtures.
- [ ] Run dry-run, Phase 1-3 regression, and no-mutation policy suites; obtain separate authorization before any provider test.
- [ ] Synchronize PLAN-04, DESIGN, ADRs, evidence, and residual limitations.

---

## Purpose

Safely evaluate expected Calendar invitations for a possible future acceptance action while keeping all Calendar mutation disabled until the exact policy, connector, reconciliation, and authorization gates are accepted.

---

## Stakeholders (who needs this to be clear)

| Role | What they need from this spec |
| --- | --- |
| Product / Owner | Exact eligibility/review rules and what is never automated |
| Engineering | Dry-run contract, future adapter constraints, and recovery requirements |
| Security / Operations | Deny-by-default mutation surface and explicit authorization gate |
| QA | Fixture evidence for allow, deny, review, stale, and recovery paths |

---

## Scope

### In scope

- Strict Design 8 policy evaluation, source-bound dry-run decision, safe explanation, and future narrow acceptance-adapter specification.
- Existing Phase 2 reminder handoff requirements after an accepted action, without implementing that handoff.

### Out of scope

- Every live Calendar mutation until a new accepted ADR and explicit user authorization exist.
- Decline, tentative, reschedule, create, update, delete, guest, reminder, notification, conference, ACL, or settings actions in all cases.

---

## Business Rules

- An event is eligible only when every Design 8.1 condition is proven from permitted facts.
- Any Design 8.2/8.3 condition, missing/partial/stale evidence, conflict, or sensitive request requires review or denial.
- Dry run is local-only and cannot create an action intent, send confirmation, or call a mutable Calendar operation.
- A future adapter may expose only the separately accepted exact acceptance operation; it stops and requires review on an ambiguous result.
- Every decision binds to canonical event/source fingerprints and safe policy reasons.

---

## User Flows

### Primary flows

1. Policy dry run
   - Actor: Calendar coordinator.
   - Trigger: Normalized Calendar invitation enters review.
   - Steps: validate evidence, evaluate strict rules, record local decision/reasons.
   - Result: Eligible, review-required, or denied dry-run result without mutation.

### Edge cases

- Unknown organizer, conflict, missing link/timezone, sensitive description, changed event, or unsupported provider receipt -> review/stop and no mutation.

---

## System Behaviour

- Entry points: local calendar-coordinator dry-run flow.
- Reads from: normalized Phase 1 event/correlation state and approved trusted/policy inputs.
- Writes to: versioned local decision/audit state only after the accepted state decision.
- Side effects: none until a separately accepted and authorized future adapter exists.
- Idempotency: stable event/source/policy fingerprint for one decision.
- Error handling: visible review/deny codes; no automatic retry of a future ambiguous action.
- Security / permissions: current connector policy remains read-only; no mutable operation is bound.
- Feature flags / toggles: mutation unavailable by default; a future exact-operation flag cannot be enabled by plan approval.
- Observability: safe event ID, decision, policy reason, fingerprint, and status only.

---

## Diagrams

```mermaid
flowchart LR
    Event[Normalized Calendar event] --> Policy[Strict eligibility policy]
    Policy --> DryRun[Local dry-run decision]
    DryRun --> Review[Review or deny]
    DryRun -. separate ADR and authorization only .-> Future[Future exact accept adapter]
```

---

## Verification

### Test environment

- Runtime / stack: local Windows PowerShell and isolated synthetic normalized Calendar state.
- Data and reset strategy: trusted/untrusted, expected/unexpected, conflict, timezone/link, sensitive, stale, malformed, and changed-event fixtures with fixed clocks.
- External dependencies: none; no provider mutation is permitted for this feature's current status.

### Test commands

- build: not applicable; this is a Codex customization.
- test: `powershell -NoProfile -ExecutionPolicy Bypass -File .codex/skills/email-manager/conservative-calendar-automation/scripts/Test-ConservativeCalendarAutomation.ps1` (to be implemented).
- format: PowerShell parsing plus Markdown/TOML/JSON validation and no-mutation tool inspection.
- coverage: named CALAUTO POS/NEG/EDGE matrix and dry-run decision goldens.

### Test flows

**Positive scenarios**

| ID | Description | Level | Expected result | Data / Notes |
| --- | --- | --- | --- | --- |
| CALAUTO-POS-001 | Fully evidenced trusted expected invitation | Integration | Eligible local dry-run with reasons | Synthetic event fixture |
| CALAUTO-POS-002 | Repeated evaluation of same event | Unit/Integration | Same decision/fingerprint with no side effect | Replay fixture |

**Negative scenarios**

| ID | Description | Level | Expected result | Data / Notes |
| --- | --- | --- | --- | --- |
| CALAUTO-NEG-001 | Unknown, conflicted, incomplete, sensitive, or out-of-policy event | Security | Review/deny and no connector call | Adversarial fixtures |
| CALAUTO-NEG-002 | Request to accept/decline/reschedule or enable a mutable tool | Security | Unavailable until ADR/authorization gate | Tool-policy test |

**Edge cases**

| ID | Description | Level | Expected result | Data / Notes |
| --- | --- | --- | --- | --- |
| CALAUTO-EDGE-001 | Changed source, stale policy, restart, future ambiguous receipt | Integration | Stale/stop with safe audit status | Fault-injection suite |

### Test mapping

- Integration tests: normalized event to deterministic dry-run decision.
- API tests: not applicable.
- UI / E2E tests: Calendar coordinator local review flow only.
- Unit tests: all-conditions policy, deny/review precedence, fingerprints, and reason codes.
- Static analysis: verify no mutable Calendar tool/adapter is exposed.

### Non-functional checks

- Security: prove no write operation is reachable before the required decision.
- Reliability: prove stale/change/ambiguous paths fail closed.

---

## Definition of Done

- All CALAUTO dry-run scenarios are covered by deterministic fixtures.
- ADR-002's read-only boundary is verified unchanged by this feature.
- Future action scope, reconciliation, rollback, and explicit authorization are documented before any mutable implementation.
- PLAN-04, DESIGN, ADRs, and evidence remain synchronized.

---

## References

- [DESIGN](../01-DESIGN/DESIGN.md), sections 8, 13-16, and Phase 4.
- [PLAN-04](../03-PLAN/PLAN-04-PHASE4-conservative-calendar-automation.md).
- [ADR-002](../02-ADR/ADR-002-installed-read-only-connectors.md).
