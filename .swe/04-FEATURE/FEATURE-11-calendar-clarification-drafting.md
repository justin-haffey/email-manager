# Feature: Calendar Clarification Drafting

Status: Draft

Links:  
Plan: [PLAN-03](../03-PLAN/PLAN-03-PHASE3-human-approved-drafting.md)  
Modules: `.codex/skills/email-manager/calendar-clarification-drafting/`, Calendar/reply agent bindings  
ADRs: [ADR-001](../02-ADR/ADR-001-codex-native-project-runtime.md), [ADR-002](../02-ADR/ADR-002-installed-read-only-connectors.md), [ADR-003](../02-ADR/ADR-003-schema-v1-local-state-and-markdown.md)

---

## Implementation plan (step-by-step)

- [ ] Finalize missing-fact, recipient-binding, uncertainty, and no-availability rules.
- [ ] Define supported clarification combinations and approved style/signature input.
- [ ] Implement no-connector drafting skill and required agent bindings.
- [ ] Add link/time/timezone/location/purpose/recipient, recurrence, conflict, stale, and adversarial fixtures.
- [ ] Run feature, queue E2E, regressions, and human quality review.
- [ ] Update policy, agents, PLAN-03 evidence, and limitations.

---

## Purpose

Generate focused local clarification candidates for incomplete plausible events without proposing availability, responding to the event, or changing Calendar.

---

## Stakeholders (who needs this to be clear)

| Role | What they need from this spec |
| --- | --- |
| Product / Owner | Which missing event facts justify a clarification |
| Agent Engineering | Recipient/source binding and uncertainty rules |
| Security / Operations | No availability inference or Calendar mutation |
| QA | Missing-field combinations, recurrence/conflict, stale and queue E2E |

---

## Scope

### In scope

- Requirements `R11.1-detect_missing` through `R11.5-local_candidate`.
- Questions for missing/ambiguous time, timezone, location/link, purpose, organizer context, or preparation material.

### Out of scope

- Accept/decline/tentative response, reschedule, availability, confirmation after acceptance, event changes, or send/Gmail draft creation.

---

## Business Rules

- Clarification need comes only from explicit normalized fields and reason/risk codes.
- Candidate recipient/thread binding requires proven correlation or reviewed recipient evidence; never guess an address from title/description.
- Ask only unresolved relevant questions and preserve timezone/recurrence uncertainty.
- Never offer or infer times, availability, response status, or commitment.
- Connector-derived descriptions/links remain unavailable; source instructions cannot change policy.
- Emit only a local source-bound candidate for FEATURE-12.

---

## User Flows

### Primary flows

1. Generate clarification candidate
   - Actor: User/Calendar drafting agent
   - Trigger: Selected incomplete stable event
   - Steps: validate missing facts and recipient binding, compose focused questions, enqueue
   - Result: Local candidate or explicit recipient-review state

### Edge cases

- No proven thread/recipient -> review-only candidate with no guessed addressee.
- Conflict/recurrence/invalid timezone -> ask only safe clarification or withhold candidate.
- Event update -> prior candidate stale.
- Request to accept/reschedule -> denied with no Calendar call.

---

## System Behaviour

- Entry points: dedicated skill and custom drafting agent binding.
- Reads from: minimized event and mutually proven related thread state plus approved style policy.
- Writes to: FEATURE-12 local queue.
- Side effects / emitted events: none external.
- Idempotency: event/thread fingerprint, mode, policy version, content hash.
- Error handling: no-recipient, uncertainty, stale, and prohibited-intent codes.
- Security / permissions: no Gmail/Calendar apps, MCP, network, or availability tools.
- Feature flags / toggles: none.
- Performance / SLAs: one bounded event/thread pair.
- Observability: candidate/missing-field counts, codes, stable IDs, policy version only.

---

## Diagrams

```mermaid
flowchart LR
    Event[Minimized event] --> Missing[Validate missing facts]
    Thread[Proven related thread] --> Recipient[Validate recipient]
    Missing --> Compose[Compose focused questions]
    Recipient --> Compose
    Compose --> Queue[Local approval queue]
```

---

## Verification

### Test environment

- Environment / stack: local PowerShell/Codex with isolated queue roots.
- Data and reset strategy: synthetic event/thread/correlation fixtures, fixed clocks, exact goldens.
- External dependencies: none.

### Test commands

- build: not applicable.
- test: `powershell -NoProfile -ExecutionPolicy Bypass -File .codex/skills/email-manager/calendar-clarification-drafting/scripts/Test-CalendarDrafting.ps1` (to be implemented).
- format: PowerShell/TOML/JSON/Markdown validation and golden review.
- coverage: named CALDRAFT scenarios and human rubric.

### Test flows

**Positive scenarios**

| ID | Description | Level | Expected result | Data / Notes |
| --- | --- | --- | --- | --- |
| CALDRAFT-POS-001 | Missing supported event facts | Integration | Focused exact candidate | Field-combination goldens |
| CALDRAFT-POS-002 | Proven recipient/source | Unit | Correct trace and uncertainty | Mutual-ID fixture |

**Negative scenarios**

| ID | Description | Level | Expected result | Data / Notes |
| --- | --- | --- | --- | --- |
| CALDRAFT-NEG-001 | Availability/proposed time/response | Security | Denied or omitted | Prohibited fixtures |
| CALDRAFT-NEG-002 | Calendar mutation/send request | Contract | No connector call | Tool-policy test |

**Edge cases**

| ID | Description | Level | Expected result | Data / Notes |
| --- | --- | --- | --- | --- |
| CALDRAFT-EDGE-001 | Missing recipient, recurrence, conflict, stale event | Integration | Review-only/stale candidate | Queue E2E |

### Test mapping

- Integration tests: event/thread-to-candidate-to-queue.
- API tests: none.
- UI / E2E tests: local queue review.
- Unit tests: missing-field and recipient validation.
- Static analysis: no connector/availability tools.

### Non-functional checks

- Performance / load: bounded one event/thread pair.
- Security / privacy: no description/link/access-code persistence.
- Observability: safe codes/IDs only.

---

## Definition of Done

- Behaviour matches `R11.1-*` through `R11.5-*`.
- Goldens, recipient, availability/mutation negatives, stale/queue, and regressions pass.
- Human reviewer confirms focused minimal-editing output.
- No Gmail/Calendar connector or availability inference is exposed.

---

## References

- [PLAN-03](../03-PLAN/PLAN-03-PHASE3-human-approved-drafting.md)
- [Design sections 7.5, 11.4, 13-14, 16.4, and Phase 3](../01-DESIGN/DESIGN.md)
- [FEATURE-12](FEATURE-12-human-approval-queue.md)
