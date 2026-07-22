# PLAN-04: Phase 4 Conservative Calendar Automation Plan

**Plan ID:** PLAN-04  
**Phase:** Phase 4 - Conservative Calendar Automation  
**Status:** Draft - accepted mutation ADR and explicit implementation authorization required  
**Owner:** Ghostworx.ai  
**Target release:** Unscheduled; current accepted connector policy is read-only  
**Last updated:** 2026-07-21

Related documents:

- [Design](../01-DESIGN/DESIGN.md)
- [ADR-001](../02-ADR/ADR-001-codex-native-project-runtime.md), [ADR-002](../02-ADR/ADR-002-installed-read-only-connectors.md), and [ADR-003](../02-ADR/ADR-003-schema-v1-local-state-and-markdown.md)
- [PLAN-01](PLAN-01-PHASE1-read-only-briefing.md), [PLAN-02](PLAN-02-PHASE2-reminder-emails.md), and [PLAN-03](PLAN-03-PHASE3-human-approved-drafting.md)
- [FEATURE-16](../04-FEATURE/FEATURE-16-conservative-calendar-automation.md)

---

## Summary

Phase 4 plans a policy-limited Calendar acceptance capability for expected, trusted, conflict-free events. It begins with deterministic dry-run evaluation and auditable local evidence. No Calendar mutation is authorized by this plan: ADR-002 remains the accepted read-only boundary until a separate mutation decision and explicit implementation authorization are accepted.

### Phase objectives

1. Evaluate only explicit, policy-approved event facts for auto-accept eligibility and make every deny/review reason observable.
2. Prove dry-run decisions, source fingerprints, conflict checks, and recovery behavior against synthetic data before any mutation-capable connector path is considered.
3. Bound any future acceptance path to one accepted event operation, a verified audit/reconciliation contract, and existing reminder follow-up contracts.

### Non-goals

- Decline, tentative response, reschedule, create, copy, update, move, cancel, delete, restore, guest, reminder, notification, conference, settings, ACL, or sharing operations.
- Auto-accepting unknown, suspicious, conflicted, out-of-hours, incomplete, or sensitive-request events.
- Registering a schedule, sending a confirmation/reminder, or mutating Calendar during planning or before a separate authorization.

---

## Scope and boundaries

### In scope

- Policy evaluation, deterministic dry-run decision records, safe explanation, source fingerprint, conflict/preparation checks, and a future acceptance adapter contract.
- Local audit/reconciliation design and handoff requirements for existing Phase 2 reminder features after an accepted action.

### Out of scope

- Any live Calendar mutation until the stated ADR and explicit authorization gates are satisfied.

### Constraints and invariants

- ADR-002's read-only connector decision remains authoritative and blocks any mutable tool exposure.
- Eligibility requires every positive Design 8.1 condition and none of the Design 8.2/8.3 review conditions.
- An unproven, stale, partial, conflicting, unknown, or sensitive event is review-only.
- A dry-run result is never an acceptance action and cannot create a delivery or Calendar intent.

---

## Implementation changes

1. **Calendar acceptance policy and dry-run**

   - Change: evaluate minimized Calendar/event-thread facts against fixed allow/deny/review rules and render a deterministic local decision record.
   - Boundaries: no mutable connector, no availability inference, no external message, and no schedule registration.
   - Configuration/data: approved trusted-contact/calendar-policy inputs, fixed clock, timezone, source fingerprint, and conflict evidence.
   - Verification: `CALAUTO-POS-001`, `CALAUTO-NEG-001`, `CALAUTO-EDGE-001`.
2. **Future mutation and reconciliation boundary**

   - Change: specify the least-privilege acceptance adapter, intent/receipt requirements, and handoff to existing reminder contracts after a verified acceptance.
   - Boundaries: not implemented or enabled until ADR-002 is changed through an accepted ADR and the user explicitly authorizes it.
   - Configuration/data: exact operation allowlist, audit/receipt fields, rollback/ambiguity policy, and connector capability inspection.
   - Verification: `CALAUTO-NEG-002` and later separately authorized provider evidence.

### Delivery sequence

- [ ] Create and accept a mutation-specific ADR that supersedes or narrows ADR-002's read-only constraint with an exact operation allowlist.
- [ ] Approve the user-owned Calendar policy, trusted-contact evidence, audit retention, and ambiguous-action handling.
- [ ] Implement FEATURE-16 dry-run only with synthetic fixtures and no Calendar connector mutation.
- [ ] Conduct a human review of dry-run evidence and authorize or reject a distinct mutation implementation.
- [ ] If separately authorized, add the narrow adapter, reconciliation evidence, regression/rollback review, and release synchronization.

---

## Features

### Feature registry

| Feature ID | Feature name | Priority | Detailed plan | Requirements | Verification | Status |
| --- | --- | --- | --- | --- | --- | --- |
| FEATURE-16 | Conservative Calendar automation | Must | [Feature plan](../04-FEATURE/FEATURE-16-conservative-calendar-automation.md) | `R16.1-*` through `R16.5-*` | CALAUTO POS/NEG/EDGE | Draft - mutation ADR required |

### Feature blocks

#### FEATURE-16 - Conservative Calendar automation

**Purpose:** Evaluate expected Calendar invitations conservatively, prove the decision in dry run, and preserve a strict gate before any future acceptance operation.  
**Detailed plan:** [FEATURE-16](../04-FEATURE/FEATURE-16-conservative-calendar-automation.md)

**Scope**

- In scope: deterministic eligibility/review decision, dry-run rendering, evidence/fingerprint, audit/recovery contract, and future exact-operation adapter specification.
- Out of scope: all live mutation until a separately accepted ADR and implementation authorization.
- Dependencies: PLAN-01 normalized Calendar state, Design 8, approved policy/KB facts, and a superseding connector ADR.

**Requirements**

| Requirement ID | Requirement | Priority | Source / rationale | Verification IDs |
| --- | --- | --- | --- | --- |
| `R16.1-all_conditions` | Mark eligible only when every Design 8.1 condition is evidenced and no review/deny condition applies. | Must | Design 8.1-8.3 | CALAUTO-POS-001 |
| `R16.2-dry_run_only` | Produce deterministic local dry-run decisions with reasons, fingerprint, and no Calendar operation. | Must | ADR-002 accepted read-only boundary | CALAUTO-POS-002 |
| `R16.3-review_on_uncertainty` | Route unknown, conflicting, incomplete, sensitive, or stale events to human review. | Must | Design 8.2-8.3 | CALAUTO-NEG-001 |
| `R16.4-exact_mutation_gate` | Keep acceptance unavailable until a separate accepted ADR and explicit authorization enable one exact adapter operation. | Must | Permission boundary | CALAUTO-NEG-002 |
| `R16.5-auditable_recovery` | Define source binding, intent/receipt, ambiguity stop, and rollback evidence for any future action. | Must | Reliability | CALAUTO-EDGE-001 |

**User and system flows**

1. A dry run evaluates one normalized event and returns eligible, review-required, or denied with safe evidence.
2. A stale/partial/conflicting/unknown event returns review-required and no external action.
3. Even an eligible dry-run decision remains local until the separately governed mutation release gate is approved.

**Acceptance criteria**

- [ ] All allow/deny/review rules have deterministic fixture coverage.
- [ ] Dry-run and policy tests prove no Calendar mutation is reachable.
- [ ] Future adapter requirements, audit/recovery, and release authorization are explicit.
- [ ] Current Phase 1/2/3 behavior and read-only policy regressions remain intact.

**Implementation touchpoints**

| Layer | Modules / files | Responsibility | Contract or migration impact |
| --- | --- | --- | --- |
| Domain | `.codex/skills/email-manager/conservative-calendar-automation/` | Eligibility and dry-run rules | New feature skill contract |
| Adapter | future least-privilege Calendar adapter | One decision-gated operation only | New accepted ADR and authorization required |
| Persistence | versioned decision/audit state under `.codex/state` | Evidence/fingerprint/recovery | Accepted state decision required |

**Verification mapping**

| Verification ID | Level | Scenario | Expected result | Test / command |
| --- | --- | --- | --- | --- |
| CALAUTO-POS-001 | Integration | Trusted, expected, conflict-free event fixture | Eligible dry-run decision with evidence | FEATURE-16 fixture suite |
| CALAUTO-NEG-001 | Security | Unknown/conflicted/incomplete/sensitive event | Review/deny and no connector call | Policy tests |
| CALAUTO-EDGE-001 | Integration | Source change, restart, ambiguous future receipt | Stale/stop status and preserved audit | Fault-injection suite |

**Feature completion checklist**

- [ ] Requirements are implemented and linked to tests.
- [ ] Positive, negative, and edge scenarios pass.
- [ ] Mutation ADR/authorization, public contracts, and rollback evidence are accepted before any live action.
- [ ] Review evidence and remaining limitations are recorded.

---

## Cross-cutting requirements

| Area | Requirement | Verification |
| --- | --- | --- |
| Security / privacy | Current read-only connector boundary remains enforced; only explicit policy facts enter dry run. | Tool-policy inspection and negative fixtures |
| Reliability | Stable decision IDs/fingerprints, stale detection, future intent/receipt stop-on-ambiguity. | Replay and fault-injection tests |
| Performance | Evaluate bounded normalized event/context only. | Boundary fixtures |
| Observability | Safe decision/reason/status and source IDs; no raw descriptions or credentials. | Log/state assertions |
| Compatibility | Preserve Phase 1 Calendar schema and read-only runtime until a reviewed migration/ADR exists. | Regression and ADR review |

---

## Test plan

### Test environment

- Runtime / platform: local Windows PowerShell with isolated synthetic Calendar state.
- Data and reset strategy: trusted/untrusted, conflict, timezone, sensitive-request, stale, and malformed-event fixtures with fixed clocks.
- External dependencies: none for Phase 4 planning/dry-run tests; no live Calendar action is permitted.
- Required environment variables / secrets: none.

### Test commands

- Build: not applicable; this is a Codex customization.
- Unit/integration: `powershell -NoProfile -ExecutionPolicy Bypass -File .codex/skills/email-manager/conservative-calendar-automation/scripts/Test-ConservativeCalendarAutomation.ps1` (to be implemented).
- End-to-end: Phase 1 normalized event to dry-run decision only.
- Format/static analysis: PowerShell parsing, TOML/Markdown/JSON validation, and exact no-mutation tool inspection.
- Coverage/release evaluation: named CALAUTO POS/NEG/EDGE matrix; future live proof is separately authorized.

### Scenario matrix

| ID | Scenario | Level | Expected result | Evidence |
| --- | --- | --- | --- | --- |
| P4-POS-001 | Fully evidenced trusted expected invitation | Integration | Eligible local dry-run with reasons | Synthetic fixture/golden |
| P4-NEG-001 | Unknown, conflict, missing timezone/link, sensitive request, or decline/reschedule request | Security | Review/deny; no connector mutation | Policy suite |
| P4-EDGE-001 | Source change, partial state, restart, future ambiguous receipt | Integration | Stale/stop status and prior audit preserved | Fault-injection suite |

### Release gate

- [ ] Mutation-specific ADR is accepted and explicit implementation authorization is recorded.
- [ ] All dry-run requirements map to passing tests; Phase 1-3 regressions remain green.
- [ ] No mutable connector is exposed before an authorized exact-operation implementation and provider reconciliation proof.
- [ ] Audit, rollback, privacy, and residual-risk evidence is recorded.

---

## Acceptance criteria

The phase is complete only when:

1. Eligible events are identified only from complete policy-supported evidence.
2. Every non-eligible event remains review-only with an understandable safe reason.
3. Dry-run evidence proves the read-only boundary and allows informed human authorization.
4. Any later acceptance path is separately accepted, exact-operation limited, reconciled, and rollback-tested.
5. No other Calendar action or external send becomes reachable.

---

## Assumptions, risks, and decisions

### Assumptions

- The current runtime and accepted ADR-002 continue to provide read-only Calendar access.
- Phase 1 event state and existing reminder/draft plans remain the only inputs until new decisions are accepted.

### Risks and mitigations

| Risk | Likelihood | Impact | Mitigation | Owner / residual risk |
| --- | --- | --- | --- | --- |
| Incorrect acceptance | Medium | High | All-conditions policy, dry run, explicit authorization, exact-operation adapter | Product/Security owner |
| Connector capability mismatch | High | High | ADR/capability inspection and fake-first verification | Runtime owner |
| Stale/conflicting event action | Medium | High | Fingerprint, revalidation, stop on ambiguity | Calendar owner |
| Scope expansion to other mutations | Medium | High | Deny-by-default tool surface and policy tests | Security owner |

### Open decisions

| Decision | Options | Decision owner | Due date | Result / linked ADR |
| --- | --- | --- | --- | --- |
| Mutation capability | Remain read-only; allow exact accept operation; broader mutation set | User/Architecture | Before FEATURE-16 Ready | New ADR must supersede/narrow ADR-002 |
| Eligibility policy ownership | Static approved policy versus versioned explicit user-maintained policy | User/Product | Before dry-run Ready | Approved KB/ADR required |
| Future action reconciliation | Provider receipt lookup versus stop-and-review on ambiguity | Architecture | Before any live acceptance | New ADR/connector inspection required |
| Schedule/notification behavior | Manual-only versus separately approved scheduler/reminder handoff | User/Runtime | After dry-run evidence | Not part of current authorization |

---

## References

- [Design sections 8, 13-16, 18.5, and Phase 4](../01-DESIGN/DESIGN.md).
- [ADR-002](../02-ADR/ADR-002-installed-read-only-connectors.md).
- [PLAN-01](PLAN-01-PHASE1-read-only-briefing.md), [PLAN-02](PLAN-02-PHASE2-reminder-emails.md), and [PLAN-03](PLAN-03-PHASE3-human-approved-drafting.md).
