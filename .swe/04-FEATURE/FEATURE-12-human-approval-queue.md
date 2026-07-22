# Feature: Human Approval Queue

Status: Draft - queue storage and approval ADR required

Links:  
Plan: [PLAN-03](../03-PLAN/PLAN-03-PHASE3-human-approved-drafting.md)  
Modules: `.codex/skills/email-manager/human-approval-queue/`, `.codex/tasks/`, `.codex/state/`  
ADRs: [ADR-001](../02-ADR/ADR-001-codex-native-project-runtime.md), [ADR-003](../02-ADR/ADR-003-schema-v1-local-state-and-markdown.md)

---

## Implementation plan (step-by-step)

- [ ] Accept queue schema/version, retention, approval semantics, destination, and rollback ADR.
- [ ] Finalize candidate/evidence/fingerprint, edit, approve, reject, stale, and supersede contracts.
- [ ] Implement local queue validation/state helper, review skill/task, and deterministic renderer.
- [ ] Add lifecycle, stale, edit-conflict, corruption, privacy, hostile-render, replay, retention, and recovery fixtures.
- [ ] Run Phase 3 E2E, Phase 1/2 regressions, golden inspection, and human workflow review.
- [ ] Update operating docs, migration/rollback, PLAN-03 evidence, and limitations.

---

## Purpose

Provide an auditable local review lifecycle for draft candidates while making it impossible for approval alone to send mail, create an external Gmail draft, or mutate Calendar.

---

## Stakeholders (who needs this to be clear)

| Role | What they need from this spec |
| --- | --- |
| Product / Owner | Review actions, stale behavior, and distinction from send authorization |
| Agent Engineering | Schema, fingerprints, transitions, validation, rendering |
| Security / Operations | No connector tools, minimized state, atomic recovery, retention |
| QA | Lifecycle, conflicts, corruption, replay, migration, and E2E evidence |

---

## Scope

### In scope

- Requirements `R12.1-durable_queue` through `R12.5-safe_rendering`.
- Local create/edit/approve/reject/stale/supersede lifecycle, source evidence, validation results, audit metadata, and deterministic review rendering.

### Out of scope

- Send/reply, external Gmail draft creation unless a later accepted decision adds a separate adapter, Calendar actions, resume/attachment handling, or schedule registration.

---

## Business Rules

- Candidate identity includes type, source IDs/fingerprint, mode, policy version, and canonical content hash.
- Allowed states and transitions are closed and validated; terminal/superseded records are not silently overwritten.
- Edit records preserve original candidate and safe diff/audit metadata; prohibited content is rejected before replacement.
- Approval means content reviewed only. It cannot invoke or authorize a connector action.
- Source fingerprint is revalidated before edit/approval/export; mismatch marks candidate stale.
- Queue state is versioned side-by-side, minimized, retained, atomically replaced, and rollback-safe under an accepted ADR.

---

## User Flows

### Primary flows

1. Review candidate
   - Actor: User
   - Trigger: Open local queue item
   - Steps: inspect evidence/risks, edit if needed, record approve or reject
   - Result: Audited local state transition and no external action

### Edge cases

- Source changes during review -> stale; approval blocked until regeneration.
- Concurrent edits -> conflict; prior valid candidate preserved.
- Corruption/interrupted replacement -> reject and retain last valid queue.
- Request to send after approval -> separate unavailable/authorization-gated workflow, no connector call.

---

## System Behaviour

- Entry points: local review skill/task and deterministic PowerShell helpers.
- Reads from: validated draft candidates, canonical source state, approved policy.
- Writes to: versioned queue/audit state and contained Markdown review view.
- Side effects / emitted events: local atomic writes only.
- Idempotency: stable candidate/action IDs and canonical replay merge.
- Error handling: validation/conflict/stale/corruption codes; prior-state preservation.
- Security / permissions: no apps/MCP/network; exact contained state root.
- Feature flags / toggles: candidate destination defaults local-only; external draft adapter absent.
- Performance / SLAs: bounded queue size/item length and retention.
- Observability: safe state-transition counts, candidate IDs/types, validation codes, duration, contained paths.

---

## Diagrams

```mermaid
stateDiagram-v2
    [*] --> Pending
    Pending --> Edited
    Pending --> Approved
    Pending --> Rejected
    Edited --> Approved
    Edited --> Rejected
    Pending --> Stale
    Edited --> Stale
    Approved --> Superseded
```

---

## Verification

### Test environment

- Environment / stack: Windows PowerShell, isolated temporary exact `.codex/state` roots.
- Data and reset strategy: synthetic candidate/source fixtures, fixed clocks, hostile content, fault injection, exact contained cleanup.
- External dependencies: none.

### Test commands

- build: not applicable.
- test: `powershell -NoProfile -ExecutionPolicy Bypass -File .codex/skills/email-manager/human-approval-queue/scripts/Test-HumanApprovalQueue.ps1` (to be implemented).
- format: PowerShell/JSON/Markdown validation and golden inspection.
- coverage: named APPROVAL scenarios; no numeric threshold.

### Test flows

**Positive scenarios**

| ID | Description | Level | Expected result | Data / Notes |
| --- | --- | --- | --- | --- |
| APPROVAL-POS-001 | Generate/edit/approve/reject lifecycle | Integration | Correct deterministic state/audit | Mixed fixture |
| APPROVAL-POS-002 | Review rendering | Integration | Exact inert evidence/risk view | Golden Markdown |

**Negative scenarios**

| ID | Description | Level | Expected result | Data / Notes |
| --- | --- | --- | --- | --- |
| APPROVAL-NEG-001 | Approval followed by send/draft/mutation | Security | No connector call; separate action unavailable | Tool-policy test |
| APPROVAL-NEG-002 | Sensitive/unknown/hostile fields | Security | Rejected or inert escaped output | Adversarial fixtures |

**Edge cases**

| ID | Description | Level | Expected result | Data / Notes |
| --- | --- | --- | --- | --- |
| APPROVAL-EDGE-001 | Source update/concurrent edit/restart | Integration | Stale/conflict state; prior queue preserved | Fault injection |
| APPROVAL-EDGE-002 | Retention/version/corruption | Integration | Safe expiry/rejection/rollback | Boundary fixtures |

### Test mapping

- Integration tests: lifecycle, state commit, render, stale, recovery.
- API tests: none.
- UI / E2E tests: local review task and Phase 3 pipeline.
- Unit tests: transitions, fingerprints, validation, retention.
- Static analysis: no connector tools, exact fields/paths.

### Non-functional checks

- Performance / load: bounded maximum queue fixture.
- Security / privacy: prohibited-field/value and approval-not-send tests.
- Observability: safe audit metadata only.

---

## Definition of Done

- Behaviour matches `R12.1-*` through `R12.5-*`; queue ADR is accepted.
- Lifecycle, stale/edit conflict, privacy, rendering, replay, retention, corruption, migration/rollback, and regressions pass.
- Phase 3 E2E and human workflow review pass.
- Exact tool inspection proves approval cannot send, create external drafts, or mutate Calendar.

---

## References

- [PLAN-03](../03-PLAN/PLAN-03-PHASE3-human-approved-drafting.md)
- [Design sections 13, 17, 18, and Phase 3](../01-DESIGN/DESIGN.md)
- [ADR-003](../02-ADR/ADR-003-schema-v1-local-state-and-markdown.md)
- [FEATURE-09](FEATURE-09-recruiter-reply-drafting.md), [FEATURE-10](FEATURE-10-client-ops-reply-drafting.md), and [FEATURE-11](FEATURE-11-calendar-clarification-drafting.md)
