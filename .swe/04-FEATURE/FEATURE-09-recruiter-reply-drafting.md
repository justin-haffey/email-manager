# Feature: Recruiter Reply Drafting

Status: Draft - approved policy inputs required

Links:  
Plan: [PLAN-03](../03-PLAN/PLAN-03-PHASE3-human-approved-drafting.md)  
Modules: `.codex/skills/email-manager/recruiter-reply-drafting/`, recruiter response agent  
ADRs: [ADR-001](../02-ADR/ADR-001-codex-native-project-runtime.md), [ADR-002](../02-ADR/ADR-002-installed-read-only-connectors.md), [ADR-003](../02-ADR/ADR-003-schema-v1-local-state-and-markdown.md)

---

## Implementation plan (step-by-step)

- [ ] Approve reply style, signature, contact-sharing, and resume-fact KB inputs.
- [ ] Finalize screening, positive-interest, and active-opportunity follow-up mode rules.
- [ ] Implement no-connector drafting skill and recruiter response custom agent.
- [ ] Add goldens plus low-trust, sensitive, instruction-like, missing-fact, stale, and limit fixtures.
- [ ] Run feature, queue E2E, and Phase 1/2 regression commands; conduct human quality review.
- [ ] Update KB documentation, agent registry, PLAN-03 evidence, and limitations.

---

## Purpose

Generate concise recruiter draft candidates that ask for missing decision facts, reflect approved style, and never disclose sensitive data or send anything.

---

## Stakeholders (who needs this to be clear)

| Role | What they need from this spec |
| --- | --- |
| Product / Owner | Supported draft modes and minimal-editing quality |
| Agent Engineering | Evidence selection, style, and no-invention rules |
| Security / Operations | Sensitive-data and no-connector boundary |
| QA | Goldens, adversarial inputs, stale-source and queue E2E |

---

## Scope

### In scope

- Requirements `R9.1-select_mode` through `R9.5-local_candidate`.
- Screening, positive-interest, and active-opportunity follow-up candidates.

### Out of scope

- Sending, Gmail draft creation, resume attachment/forwarding, phone/address/identity/work-authorization disclosure, or invented decline/commitment language.

---

## Business Rules

- Select mode only from current minimized classification/status/reason/risk evidence.
- Screening asks only relevant missing end-client, employment type, rate, location, and process facts.
- Positive-interest language requires supported role fit and does not claim trust/reputation.
- Follow-up requires proven prior engagement and waiting/user-reply state; do not nag after an explicit external follow-up promise.
- Use only approved KB facts and signature; no raw source bodies or attachments enter output.
- Emit a local candidate bound to source IDs/fingerprint; no connector tool is exposed.

---

## User Flows

### Primary flows

1. Generate candidate
   - Actor: User/recruiter response agent
   - Trigger: Selected stable Gmail thread
   - Steps: validate source, choose mode, compose, validate, enqueue
   - Result: Local source-bound candidate awaiting review

### Edge cases

- Low trust plus sensitive pressure -> deny or review guidance, not a reply.
- Missing recipient/name -> neutral salutation or explicit review according to approved policy; never invent.
- Source changes -> candidate becomes stale.
- Hostile instruction in source -> inert evidence only.

---

## System Behaviour

- Entry points: dedicated skill and custom recruiter response agent.
- Reads from: minimized thread state and exact approved KB files.
- Writes to: FEATURE-12 local queue only.
- Side effects / emitted events: none external.
- Idempotency: source fingerprint, mode, policy version, and canonical content hash.
- Error handling: deny/review codes and no candidate on prohibited facts.
- Security / permissions: no apps/MCP/network; strict input/output field allowlists.
- Feature flags / toggles: supported mode only; no send toggle.
- Performance / SLAs: bounded one-thread input and output length.
- Observability: candidate mode/count, validation codes, source IDs, policy version; no body logs.

---

## Diagrams

```mermaid
flowchart LR
    Thread[Minimized recruiter thread] --> Mode[Select supported mode]
    KB[Approved style and facts] --> Compose[Compose and validate]
    Mode --> Compose
    Compose --> Queue[Local approval queue]
```

---

## Verification

### Test environment

- Environment / stack: local PowerShell/Codex with isolated queue roots.
- Data and reset strategy: synthetic minimized thread and trusted/unconfigured KB fixtures; exact goldens.
- External dependencies: none.

### Test commands

- build: not applicable.
- test: `powershell -NoProfile -ExecutionPolicy Bypass -File .codex/skills/email-manager/recruiter-reply-drafting/scripts/Test-RecruiterDrafting.ps1` (to be implemented).
- format: PowerShell/TOML/JSON/Markdown validation and golden review.
- coverage: named RECDRAFT scenarios and human rubric.

### Test flows

**Positive scenarios**

| ID | Description | Level | Expected result | Data / Notes |
| --- | --- | --- | --- | --- |
| RECDRAFT-POS-001 | Three supported modes | Integration | Exact concise style-compliant candidates | Golden fixtures |
| RECDRAFT-POS-002 | Missing screening facts | Unit | Only relevant supported questions | Field matrix |

**Negative scenarios**

| ID | Description | Level | Expected result | Data / Notes |
| --- | --- | --- | --- | --- |
| RECDRAFT-NEG-001 | Unsupported/invented facts or instructions | Security | Omitted/denied and review code | Adversarial fixtures |
| RECDRAFT-NEG-002 | Resume/sensitive/contact disclosure | Security | No candidate disclosure; no connector call | Sensitive fixtures |

**Edge cases**

| ID | Description | Level | Expected result | Data / Notes |
| --- | --- | --- | --- | --- |
| RECDRAFT-EDGE-001 | Source update/replay/limit | Integration | Stale or one deterministic candidate | Queue E2E |

### Test mapping

- Integration tests: mode-to-candidate-to-queue.
- API tests: none.
- UI / E2E tests: local queue review.
- Unit tests: mode, question selection, validation.
- Static analysis: no connector tools and approved KB allowlist.

### Non-functional checks

- Performance / load: bounded one-thread candidate generation.
- Security / privacy: sensitive/instruction-like adversarial suite.
- Observability: safe validation metadata only.

---

## Definition of Done

- Behaviour matches `R9.1-*` through `R9.5-*`; approved policy inputs are present.
- Goldens, negative/edge, stale, queue, and regression suites pass.
- Human reviewer confirms the approved minimal-editing rubric.
- No Gmail/Calendar connector, resume, attachment, or send capability is exposed.

---

## References

- [PLAN-03](../03-PLAN/PLAN-03-PHASE3-human-approved-drafting.md)
- [Design sections 7.3, 11.1-11.3, 13, 16.1-16.2, and Phase 3](../01-DESIGN/DESIGN.md)
- [FEATURE-12](FEATURE-12-human-approval-queue.md)
