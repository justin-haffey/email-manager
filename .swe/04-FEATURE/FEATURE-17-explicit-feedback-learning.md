# Feature: Explicit Feedback Learning

Status: Draft - feedback schema, approval, and rollback ADR required

Links:  
Plan: [PLAN-05](../03-PLAN/PLAN-05-PHASE5-explicit-feedback-learning.md)  
Modules: `.codex/skills/email-manager/explicit-feedback-learning/`, local review task, and versioned local policy state  
ADRs: [ADR-001](../02-ADR/ADR-001-codex-native-project-runtime.md), [ADR-002](../02-ADR/ADR-002-installed-read-only-connectors.md), and [ADR-003](../02-ADR/ADR-003-schema-v1-local-state-and-markdown.md)

---

## Implementation plan (step-by-step)

- [ ] Accept the feedback/state schema, target allowlist, review semantics, retention, and rollback decisions.
- [ ] Define minimized explicit-feedback records and deterministic proposal/rationale rules.
- [ ] Implement local feedback, proposal, review, version, and rollback lifecycle without connector access or automatic application.
- [ ] Add valid correction, reject, unsupported target, raw/implicit input, stale, concurrent review, corruption, and rollback fixtures.
- [ ] Run FEATURE-17 and Phase 1-3 consumer regression/security suites with human review evidence.
- [ ] Synchronize PLAN-05, DESIGN, ADRs, policy documentation, evidence, and limitations.

---

## Purpose

Let the user correct a classification, reminder, or review decision and turn that correction into an explainable, reviewable local policy proposal—never an autonomous model update, implicit behavioral inference, or external action.

---

## Stakeholders (who needs this to be clear)

| Role | What they need from this spec |
| --- | --- |
| Product / Owner | Feedback choices, proposal visibility, review, and rollback control |
| Engineering | Deterministic records, proposal lifecycle, versioned consumer contract |
| Security / Operations | Explicit-only input, minimized fields, and no tool-scope expansion |
| QA | Lifecycle, privacy, stale/conflict, and rollback test coverage |

---

## Scope

### In scope

- Explicit correct/incorrect/override feedback against stable decision and policy fingerprints.
- Deterministic local proposal, review, accept/reject/stale/supersede state, allowlisted versioned policy application, and rollback.

### Out of scope

- Implicit outcome learning, raw message/event content, model training, automatic application, connector mutation, recipient changes, delivery, and Calendar operations.

---

## Business Rules

- Only an explicit user action creates feedback; no click, open, send, timing, or inferred behavior is input.
- Feedback carries only allowlisted decision/policy/source identifiers, reason codes, and user-selected correction values.
- A proposal names the exact allowlisted policy target, previous/current version, rationale, confidence, and affected consumers.
- A proposal remains inert until a local review action accepts it; accepting it cannot send email, mutate Calendar, or widen connector authority.
- Changed policy/source, unsupported targets, conflicts, corruption, and rollback requests stop application and preserve the last valid local policy version.

---

## User Flows

### Primary flows

1. Record feedback
   - Actor: User.
   - Trigger: User marks an observed decision correct, incorrect, or overridden.
   - Steps: validate evidence/policy fingerprints and field allowlist; persist minimized local feedback.
   - Result: Safe feedback record and deterministic proposal.
2. Review proposal
   - Actor: User.
   - Trigger: A pending local proposal is available.
   - Steps: inspect rationale/effect, approve, reject, or defer.
   - Result: A versioned local policy transition or an inert terminal status.

### Edge cases

- Stale policy/source, concurrent review, raw/implicit input, unsupported target, corrupted state, or rollback -> no new active policy and prior valid version remains usable.

---

## System Behaviour

- Entry points: project-local feedback skill and local human-review flow.
- Reads from: minimized existing decision state, approved policy inputs, and stable fingerprints.
- Writes to: accepted versioned feedback/proposal/policy/audit state under `.codex/state`.
- Side effects: none outside local state.
- Idempotency: stable feedback/proposal IDs with source/policy versions and actor/time audit.
- Error handling: reject invalid/unsupported feedback; mark stale/conflict rather than mutate active policy.
- Security / permissions: no Gmail/Calendar connector or arbitrary file/network authority.
- Feature flags / toggles: policy application disabled until an accepted local review decision; no autonomous toggle.
- Observability: safe IDs, lifecycle state, policy version, target, and warning code only.

---

## Diagrams

```mermaid
flowchart LR
    Decision[Minimized prior decision] --> Feedback[Explicit user feedback]
    Feedback --> Proposal[Local policy proposal]
    Proposal --> Review[User review]
    Review --> Version[Versioned local policy]
    Version --> Rollback[Auditable rollback]
```

---

## Verification

### Test environment

- Runtime / stack: local Windows PowerShell and isolated temporary `.codex/state` roots.
- Data and reset strategy: minimized decision/policy fixtures, explicit feedback cases, fixed clocks, concurrent-review simulations, migration, and rollback cases.
- External dependencies: none.

### Test commands

- build: not applicable; this is a Codex customization.
- test: `powershell -NoProfile -ExecutionPolicy Bypass -File .codex/skills/email-manager/explicit-feedback-learning/scripts/Test-ExplicitFeedbackLearning.ps1` (to be implemented).
- format: PowerShell parsing plus Markdown/TOML/JSON/state-schema validation and no-connector inspection.
- coverage: named FEEDBACK POS/NEG/EDGE matrix, policy-version comparison, and rollback evidence.

### Test flows

**Positive scenarios**

| ID | Description | Level | Expected result | Data / Notes |
| --- | --- | --- | --- | --- |
| FEEDBACK-POS-001 | Explicit valid correction | Integration | Minimized feedback and deterministic proposal | Synthetic decision fixture |
| FEEDBACK-POS-002 | Reviewed allowlisted proposal | Integration | Versioned local policy with audit/rollback point | Policy fixture |

**Negative scenarios**

| ID | Description | Level | Expected result | Data / Notes |
| --- | --- | --- | --- | --- |
| FEEDBACK-NEG-001 | Implicit signal, raw content, unsupported target | Security | Denied before persistence/application | Adversarial fixture |
| FEEDBACK-NEG-002 | Attempted automatic apply, send, Calendar action, or connector expansion | Security | Unreachable/denied | Tool-policy test |

**Edge cases**

| ID | Description | Level | Expected result | Data / Notes |
| --- | --- | --- | --- | --- |
| FEEDBACK-EDGE-001 | Source/policy change, concurrent review, restart, corruption, rollback | Integration | Stale/conflict/rollback with prior valid policy retained | Fault-injection suite |

### Test mapping

- Integration tests: decision-to-feedback-to-proposal-to-reviewed policy version.
- API tests: not applicable.
- UI / E2E tests: local review and rollback workflow.
- Unit tests: taxonomy, allowlist, fingerprints, proposal rules, lifecycle, and version comparison.
- Static analysis: connector/tool and automatic-application surfaces are absent.

### Non-functional checks

- Privacy: prove raw source content and implicit behavior cannot be recorded.
- Reliability: prove deterministic versioning, concurrent review behavior, and rollback.

---

## Definition of Done

- All FEEDBACK scenarios are automated and demonstrate explicit-only, local-only behavior.
- Proposal review, versioning, migration, and rollback preserve prior valid consumer behavior.
- No automatic policy application, connector operation, or external action is reachable.
- PLAN-05, DESIGN, ADRs, policies, and evidence remain synchronized.

---

## References

- [DESIGN](../01-DESIGN/DESIGN.md), sections 13, 17-18, and Phase 5.
- [PLAN-05](../03-PLAN/PLAN-05-PHASE5-explicit-feedback-learning.md).
- [ADR-003](../02-ADR/ADR-003-schema-v1-local-state-and-markdown.md).
