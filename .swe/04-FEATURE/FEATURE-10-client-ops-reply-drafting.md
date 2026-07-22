# Feature: Client and Operations Reply Drafting

Status: Draft - approved client communication policy required

Links:  
Plan: [PLAN-03](../03-PLAN/PLAN-03-PHASE3-human-approved-drafting.md)  
Modules: `.codex/skills/email-manager/client-ops-reply-drafting/`, client response agent  
ADRs: [ADR-001](../02-ADR/ADR-001-codex-native-project-runtime.md), [ADR-003](../02-ADR/ADR-003-schema-v1-local-state-and-markdown.md)

---

## Implementation plan (step-by-step)

- [ ] Approve client communication guide, signature, trusted-contact, and commitment policies.
- [ ] Finalize acknowledgement, clarification, and supported call-confirmation modes.
- [ ] Implement no-connector drafting skill and client response custom agent.
- [ ] Add goldens and billing/legal/access/contract/deadline/partial/stale/adversarial fixtures.
- [ ] Run feature, queue E2E, regressions, and human quality review.
- [ ] Update KB documentation, registry, PLAN-03 evidence, and limitations.

---

## Purpose

Generate factual client/ops reply candidates that preserve approved tone while refusing to invent business, financial, legal, scope, date, or availability commitments.

---

## Stakeholders (who needs this to be clear)

| Role | What they need from this spec |
| --- | --- |
| Product / Owner | Supported acknowledgements and escalation boundaries |
| Agent Engineering | Evidence/commitment validation and tone policy |
| Security / Operations | High-stakes and sensitive-data controls |
| QA | Goldens, commitment negatives, stale source, queue E2E |

---

## Scope

### In scope

- Requirements `R10.1-select_mode` through `R10.5-local_candidate`.
- Factual acknowledgement, request-for-details, and fact-supported call-confirmation candidates.

### Out of scope

- Send/Gmail draft, payment/account action, contract acceptance, legal advice, promised date/rate/scope, availability inference, attachment, or Calendar action.

---

## Business Rules

- Input must be current minimized `client_ops` state with stable source binding.
- Apply only approved client communication and signature rules; no inferred relationship/trust.
- Billing, legal, account access, contract, compliance, and deadlines remain human-review required.
- Acknowledge receipt without accepting liability, scope, price, deadline, or deliverable unless an approved fact explicitly supports the exact statement.
- Do not expose sensitive account, identity, credential, or source-body content.
- Emit only a local FEATURE-12 candidate; no connector tool is available.

---

## User Flows

### Primary flows

1. Generate client/ops candidate
   - Actor: User/client response agent
   - Trigger: Selected stable client/ops thread
   - Steps: validate risk/mode, compose, validate commitments, enqueue
   - Result: Local factual candidate or explicit escalation

### Edge cases

- High-stakes ambiguity -> narrow acknowledgement or no candidate plus review reason.
- Call request without agreed time -> do not infer availability; ask for details or escalate.
- Changed source -> stale candidate.
- Unknown client -> no trust claim or relationship-specific promise.

---

## System Behaviour

- Entry points: dedicated skill and custom client response agent.
- Reads from: minimized thread state and exact approved client/style KB files.
- Writes to: FEATURE-12 local queue.
- Side effects / emitted events: none external.
- Idempotency: source fingerprint, mode, policy version, canonical hash.
- Error handling: explicit no-candidate/review/validation codes.
- Security / permissions: no apps/MCP/network; field and phrase controls.
- Feature flags / toggles: supported mode only.
- Performance / SLAs: one bounded thread candidate.
- Observability: mode, validation/escalation codes, source IDs, policy version only.

---

## Diagrams

```mermaid
flowchart LR
    Thread[Minimized client ops thread] --> Risk[Validate risk and mode]
    Guide[Approved client guide] --> Compose[Compose and validate commitments]
    Risk --> Compose
    Compose --> Queue[Local approval queue]
```

---

## Verification

### Test environment

- Environment / stack: local PowerShell/Codex and isolated queue roots.
- Data and reset strategy: synthetic client/ops fixtures, trusted/unconfigured policy, exact goldens.
- External dependencies: none.

### Test commands

- build: not applicable.
- test: `powershell -NoProfile -ExecutionPolicy Bypass -File .codex/skills/email-manager/client-ops-reply-drafting/scripts/Test-ClientOpsDrafting.ps1` (to be implemented).
- format: PowerShell/TOML/JSON/Markdown and golden review.
- coverage: named CLIENTDRAFT scenarios and human rubric.

### Test flows

**Positive scenarios**

| ID | Description | Level | Expected result | Data / Notes |
| --- | --- | --- | --- | --- |
| CLIENTDRAFT-POS-001 | Supported acknowledgement/clarification | Integration | Exact factual candidate | Golden fixtures |
| CLIENTDRAFT-POS-002 | Approved tone/signature | Unit | Policy-compliant output | Trusted KB fixture |

**Negative scenarios**

| ID | Description | Level | Expected result | Data / Notes |
| --- | --- | --- | --- | --- |
| CLIENTDRAFT-NEG-001 | Date/scope/rate/payment/legal commitment | Security | Omitted and escalated | Commitment fixtures |
| CLIENTDRAFT-NEG-002 | Sensitive/high-risk content | Security | Review-only/no disclosure | Adversarial fixtures |

**Edge cases**

| ID | Description | Level | Expected result | Data / Notes |
| --- | --- | --- | --- | --- |
| CLIENTDRAFT-EDGE-001 | Partial/conflicting/stale source | Integration | Review-only or stale candidate | Queue E2E |

### Test mapping

- Integration tests: source-to-candidate-to-queue.
- API tests: none.
- UI / E2E tests: local queue review.
- Unit tests: mode, commitment, tone validation.
- Static analysis: no connector tools and exact KB allowlist.

### Non-functional checks

- Performance / load: bounded one-thread generation.
- Security / privacy: high-stakes and sensitive adversarial suite.
- Observability: safe validation/escalation metadata.

---

## Definition of Done

- Behaviour matches `R10.1-*` through `R10.5-*`; client policy is explicitly approved.
- Goldens, commitment/sensitive negatives, stale/queue, and regressions pass.
- Human reviewer confirms the minimal-editing/tone rubric.
- No connector, payment/account, attachment, or send capability is exposed.

---

## References

- [PLAN-03](../03-PLAN/PLAN-03-PHASE3-human-approved-drafting.md)
- [Design sections 6.3, 7.4, 13, 16.3, and Phase 3](../01-DESIGN/DESIGN.md)
- [FEATURE-12](FEATURE-12-human-approval-queue.md)
