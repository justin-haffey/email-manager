# PLAN-05: Phase 5 Explicit Feedback Learning Plan

**Plan ID:** PLAN-05  
**Phase:** Phase 5 - Explicit Feedback Learning  
**Status:** Draft - feedback schema and policy-update ADR required  
**Owner:** Ghostworx.ai  
**Target release:** Unscheduled; no autonomous policy update or external action is authorized  
**Last updated:** 2026-07-21

Related documents:

- [Design](../01-DESIGN/DESIGN.md)
- [ADR-001](../02-ADR/ADR-001-codex-native-project-runtime.md), [ADR-002](../02-ADR/ADR-002-installed-read-only-connectors.md), and [ADR-003](../02-ADR/ADR-003-schema-v1-local-state-and-markdown.md)
- [PLAN-01](PLAN-01-PHASE1-read-only-briefing.md), [PLAN-02](PLAN-02-PHASE2-reminder-emails.md), and [PLAN-03](PLAN-03-PHASE3-human-approved-drafting.md)
- [FEATURE-17](../04-FEATURE/FEATURE-17-explicit-feedback-learning.md)

---

## Summary

Phase 5 plans an explicit-feedback workflow that helps the user correct classifications, trust/fit decisions, and reminder usefulness over time. It is a local, auditable policy-learning capability: feedback is recorded with evidence and produces reviewable proposed policy changes. It does not autonomously retrain a model, change policy, or perform an external action.

### Phase objectives

1. Record explicit user correct/incorrect/override feedback against stable source and policy fingerprints.
2. Derive deterministic, explainable proposed trust/fit/policy adjustments with confidence and rollback information.
3. Require a separate local review/approval transition before a proposal can affect future classification or reminder rules.

### Non-goals

- Autonomous model training, implicit behavioral profiling, unsupervised policy edits, or adaptive external actions.
- Reclassification of raw historical mailbox/calendar content beyond allowed minimized retained state.
- Sending email, changing Calendar, altering a contact, or treating feedback approval as external-action authorization.

---

## Scope and boundaries

### In scope

- Local feedback records, evidence/fingerprint binding, deterministic proposal generation, review/approve/reject/stale lifecycle, versioned policy changes, and rollback/audit.

### Out of scope

- Any external connector mutation, data collection outside the local state policy, or automatic application of feedback-derived changes.

### Constraints and invariants

- ADR-003 prohibits silently extending state schema v1; feedback/proposal persistence needs an accepted versioning/retention decision.
- Only explicit user feedback is eligible; no inference from opens, clicks, sending behavior, or unreviewed outcome data.
- Every applied policy version binds to the originating feedback/proposal and retains rollback path.
- A feedback change can only affect an allowlisted policy field after local review; it cannot widen tool authority or recipient scope.

---

## Implementation changes

1. **Explicit feedback and proposal lifecycle**

   - Change: capture minimized feedback records and derive explainable proposed updates to trust/fit, reminder/noise, or trusted/blocked-contact policy.
   - Boundaries: no raw content, no automatic policy application, no external tool call, and no learned hidden model state.
   - Configuration/data: feedback taxonomy, source/policy fingerprints, allowlisted target fields, retention, proposal confidence, actor/time audit, and rollback.
   - Verification: `FEEDBACK-POS-001`, `FEEDBACK-NEG-001`, `FEEDBACK-EDGE-001`.
2. **Reviewed policy application**

   - Change: support deterministic local approve/reject/stale/supersede transitions that create a versioned policy candidate only after a human review action.
   - Boundaries: policy approval changes only the accepted local allowlisted rule; it never sends, mutates Calendar, or expands connectors.
   - Configuration/data: policy version, effective date, compatibility/rollback record, and affected consumer contract.
   - Verification: `FEEDBACK-POS-002`, `FEEDBACK-NEG-002`, `FEEDBACK-EDGE-002`.

### Delivery sequence

- [ ] Accept a feedback/proposal schema, retention, policy-target allowlist, approval semantics, and rollback ADR.
- [ ] Define deterministic fixtures and the approved taxonomy for correct/incorrect/override feedback.
- [ ] Implement FEATURE-17 local feedback/proposal workflow with no automatic application.
- [ ] Add reviewed local policy-application and rollback evidence against synthetic Phase 1/2 consumers.
- [ ] Run safety, regression, migration/rollback, human-usability review, and release synchronization.

---

## Features

### Feature registry

| Feature ID | Feature name | Priority | Detailed plan | Requirements | Verification | Status |
| --- | --- | --- | --- | --- | --- | --- |
| FEATURE-17 | Explicit feedback learning | Must | [Feature plan](../04-FEATURE/FEATURE-17-explicit-feedback-learning.md) | `R17.1-*` through `R17.5-*` | FEEDBACK POS/NEG/EDGE | Draft - schema/approval ADR required |

### Feature blocks

#### FEATURE-17 - Explicit feedback learning

**Purpose:** Convert explicit user corrections into reviewable, explainable local policy proposals without autonomous adaptation or external side effects.  
**Detailed plan:** [FEATURE-17](../04-FEATURE/FEATURE-17-explicit-feedback-learning.md)

**Scope**

- In scope: feedback taxonomy/record, evidence binding, proposal derivation, review lifecycle, local allowlisted policy version, and rollback.
- Out of scope: implicit learning, raw-history mining, model training, automatic application, connector changes, and all external actions.
- Dependencies: accepted feedback/state ADR, PLAN-01 minimized records, relevant policy/KB contracts, and consumer compatibility decisions.

**Requirements**

| Requirement ID | Requirement | Priority | Source / rationale | Verification IDs |
| --- | --- | --- | --- | --- |
| `R17.1-explicit_feedback` | Accept only explicit user correct/incorrect/override feedback tied to stable evidence and policy fingerprints. | Must | Design Phase 5, privacy boundary | FEEDBACK-POS-001 |
| `R17.2-explainable_proposal` | Derive a deterministic proposed allowlisted rule change with rationale, confidence, and affected-policy version. | Must | Human control | FEEDBACK-POS-002 |
| `R17.3-no_implicit_or_raw` | Deny implicit behavioral signals, raw source content, and unsupported policy targets. | Must | Safety/privacy | FEEDBACK-NEG-001 |
| `R17.4-review_before_apply` | Keep proposals pending until a local human review records approve/reject/stale/supersede. | Must | Human-control goal | FEEDBACK-NEG-002 |
| `R17.5-versioned_rollback` | Apply only a reviewed allowlisted policy version with source binding, migration, audit, and rollback. | Must | Reliability/ADR-003 | FEEDBACK-EDGE-001 |

**User and system flows**

1. User records explicit feedback against an observed classification/reminder/queue decision; the system stores a minimized evidence-bound feedback record.
2. The system creates a local proposal that explains the suggested policy effect; the user reviews, rejects, or accepts it.
3. Changed source/policy, unsupported field, conflict, corruption, or rollback request stops application and preserves a prior valid version.

**Acceptance criteria**

- [ ] Explicit feedback, proposal derivation, review, versioning, and rollback are deterministic and fixture-tested.
- [ ] No implicit signal, raw content, connector tool, recipient change, or external action is reachable.
- [ ] Consumer behavior changes only after reviewed allowlisted local policy application.
- [ ] Migration/retention, compatibility, privacy, and human-review evidence is recorded.

**Implementation touchpoints**

| Layer | Modules / files | Responsibility | Contract or migration impact |
| --- | --- | --- | --- |
| Domain | `.codex/skills/email-manager/explicit-feedback-learning/` | Feedback/proposal/policy lifecycle | New feature skill contract |
| Adapter | local review task/agent | Explicit feedback and review commands | No connector binding |
| Persistence | versioned feedback/proposal/policy state under `.codex/state` | Audit, versioning, rollback | Accepted ADR required |

**Verification mapping**

| Verification ID | Level | Scenario | Expected result | Test / command |
| --- | --- | --- | --- | --- |
| FEEDBACK-POS-001 | Integration | Explicit correction with valid source/policy fingerprint | Minimized feedback and deterministic proposal | FEATURE-17 fixture suite |
| FEEDBACK-NEG-001 | Security | Implicit signal, raw content, unsupported target, connector request | Denied/withheld; no external action | Policy tests |
| FEEDBACK-EDGE-001 | Integration | Policy/source change, concurrent review, corruption, rollback | Stale/conflict/rollback with prior valid policy preserved | Fault-injection suite |

**Feature completion checklist**

- [ ] Requirements are implemented and linked to tests.
- [ ] Positive, negative, and edge scenarios pass.
- [ ] State/approval ADR, public contracts, migrations, and rollback evidence are accepted.
- [ ] Review evidence and remaining limitations are recorded.

---

## Cross-cutting requirements

| Area | Requirement | Verification |
| --- | --- | --- |
| Security / privacy | Explicit feedback only, allowlisted minimized fields, no raw content or connector authority. | Negative fixtures and tool-policy inspection |
| Reliability | Stable feedback/proposal/policy IDs, atomic transitions, stale/conflict handling, reversible versions. | Replay/fault-injection/migration tests |
| Performance | Bounded local feedback/proposal state and no corpus-wide recomputation. | Boundary fixtures |
| Observability | Safe actor/time/type/status/fingerprint/version fields and no source content. | Log/state assertions |
| Compatibility | Side-by-side versioning preserves Phase 1-3 policy consumers and rollback paths. | Consumer contract/migration tests |

---

## Test plan

### Test environment

- Runtime / platform: local Windows PowerShell with isolated temporary `.codex/state` roots.
- Data and reset strategy: synthetic minimized classification/reminder/queue decisions, explicit feedback fixtures, policy versions, conflict/corruption/rollback cases, and fixed clocks.
- External dependencies: none.
- Required environment variables / secrets: none.

### Test commands

- Build: not applicable; this is a Codex customization.
- Unit/integration: `powershell -NoProfile -ExecutionPolicy Bypass -File .codex/skills/email-manager/explicit-feedback-learning/scripts/Test-ExplicitFeedbackLearning.ps1` (to be implemented).
- End-to-end: minimized Phase 1/2 decision to explicit feedback to proposed/reviewed local policy version.
- Format/static analysis: PowerShell parsing, TOML/Markdown/JSON validation, state schema validation, and no-connector tool inspection.
- Coverage/release evaluation: named FEEDBACK POS/NEG/EDGE matrix and human review/rollback evidence.

### Scenario matrix

| ID | Scenario | Level | Expected result | Evidence |
| --- | --- | --- | --- | --- |
| P5-POS-001 | Explicit correction to valid decision | Integration | Explainable local proposal and review lifecycle | Synthetic E2E/golden |
| P5-NEG-001 | Implicit signal, raw content, unsupported target, or connector request | Security | Denied; no automatic policy/external change | Policy suite |
| P5-EDGE-001 | Changed policy/source, concurrent review, restart, corruption, rollback | Integration | Stale/conflict/rollback with prior valid version preserved | Fault-injection suite |

### Release gate

- [ ] Feedback/schema/retention/approval/rollback ADR is accepted.
- [ ] Every requirement maps to passing tests and Phase 1-3 consumer regressions remain green.
- [ ] Explicit-only, no-raw-content, no-autonomous-application, and no-connector evidence is recorded.
- [ ] Versioning, migration, rollback, human-review, and residual-risk evidence is recorded.

---

## Acceptance criteria

The phase is complete only when:

1. The user can record an explicit correction with evidence and understand the resulting proposal.
2. A proposal cannot affect behavior until a local review accepts an allowlisted versioned policy change.
3. Raw content, implicit signals, unsupported targets, external sends, Calendar changes, and tool-scope expansion remain unreachable.
4. Source/policy changes, conflicts, and rollback preserve prior valid behavior and audit history.
5. Compatibility, privacy, human-control, and release evidence all pass.

---

## Assumptions, risks, and decisions

### Assumptions

- Existing Phase 1-3 policies are deterministic enough to identify the decision and policy version feedback refers to.
- The user will explicitly review any proposed policy effect before it applies.

### Risks and mitigations

| Risk | Likelihood | Impact | Mitigation | Owner / residual risk |
| --- | --- | --- | --- | --- |
| Feedback causes harmful rule change | Medium | High | Explicit-only input, allowlist, review gate, versioning, rollback | Product/Security owner |
| Sensitive data enters feedback | Medium | High | Minimized record schema, field denylist, adversarial tests | Security owner |
| Old policy consumers break | Medium | High | Versioned contracts, compatibility tests, side-by-side rollback | Architecture owner |
| Scope becomes autonomous learning | Medium | High | No implicit signals/model training/auto-apply tools; policy inspection | Product owner |

### Open decisions

| Decision | Options | Decision owner | Due date | Result / linked ADR |
| --- | --- | --- | --- | --- |
| Feedback/policy storage | Side-by-side v1 local state versus broader schema v2 | Architecture | Before FEATURE-17 Ready | New ADR required under ADR-003 |
| Allowed policy targets | Trust/fit, reminder noise, trusted/blocked contacts, other | User/Product | Before implementation | Explicit allowlist required |
| Approval semantics | Proposal-only; local policy apply; any external consequence | User/Security | Before Ready | Default is local-only; no external consequence |
| Retention and rollback | Fixed retention/version count versus user-managed | User/Architecture | Before implementation | ADR/policy decision required |

---

## References

- [Design sections 3, 13, 17-18, and Phase 5](../01-DESIGN/DESIGN.md).
- [ADR-003](../02-ADR/ADR-003-schema-v1-local-state-and-markdown.md).
- [PLAN-01](PLAN-01-PHASE1-read-only-briefing.md), [PLAN-02](PLAN-02-PHASE2-reminder-emails.md), and [PLAN-03](PLAN-03-PHASE3-human-approved-drafting.md).
