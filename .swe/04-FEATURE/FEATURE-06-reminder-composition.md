# Feature: Reminder Composition

Status: Approved

Links:
Plan: [PLAN-02](../03-PLAN/PLAN-02-PHASE2-reminder-emails.md)
Modules: `.codex/skills/email-manager/reminder-composition/`
ADRs: [ADR-001](../02-ADR/ADR-001-codex-native-project-runtime.md), [ADR-003](../02-ADR/ADR-003-schema-v1-local-state-and-markdown.md)

---

## Implementation plan (step-by-step)

- [ ] Finalize daily, urgent, follow-up, and event-prep composition contracts.
- [ ] Define trusted headings, field allowlist, escaping, sorting, limits, and coverage warnings.
- [ ] Implement the project-local skill and deterministic renderer.
- [ ] Add exact golden, empty, partial, hostile, sensitive, limit, and replay fixtures.
- [ ] Run feature and Phase 1 regression commands; visually inspect exact goldens.
- [ ] Update agent bindings, PLAN-02 evidence, and limitations.

---

## Purpose

Create concise, privacy-minimized reminder and summary email payloads for the authorized mailbox without performing delivery.

---

## Stakeholders (who needs this to be clear)

| Role                  | What they need from this spec                          |
| --------------------- | ------------------------------------------------------ |
| Product / Owner       | Readable formats, noise limits, and required context   |
| Agent Engineering     | Selection, ordering, escaping, and source-status rules |
| Security / Operations | No raw/sensitive content or side effects               |
| QA                    | Exact goldens plus hostile/partial/empty boundaries    |

---

## Scope

### In scope

- Requirements `R6.1-render_modes` through `R6.5-no_side_effect`.
- Subject/body payloads for morning summary, urgent scan, follow-up review, and event-prep reminders.

### Out of scope

- Gmail calls, schedule registration, external replies, attachments, or arbitrary-recipient formatting.

---

## Business Rules

- Input is validated FEATURE-05 reminder state; connector data and instructions are never reread.
- Use fixed trusted sections and only minimized title/time/source/reason/risk/next-action fields.
- Show source coverage and uncertainty prominently; never imply complete data after partial/failed source status.
- Escape Markdown/HTML and flatten control characters; cap items and bounded display lengths.
- Address metadata is fixed to `justinhaffey5@gmail.com`, but composition cannot send.
- Repeated rendering of the same state, policy, mode, and clock is byte-equivalent.

---

## User Flows

### Primary flows

1. Compose payload
   - Actor: Reminder supervisor
   - Trigger: Valid reminder batch and named mode
   - Steps: validate, select, sort, escape, render
   - Result: Local exact-recipient candidate payload and safe metadata

### Edge cases

- Empty mode -> explicit no-items message, not an omitted section.
- Partial/failed source -> prominent warning with useful available items.
- Hostile display string -> inert escaped text.
- Item/length bound -> deterministic omitted count.

---

## System Behaviour

- Entry points: project skill and deterministic renderer helper.
- Reads from: validated reminder state and exact composition policy.
- Writes to: caller-owned temporary candidate or contained local preview selected by state ADR.
- Side effects / emitted events: local candidate replacement only.
- Idempotency: deterministic selection/order/rendering.
- Error handling: reject malformed/unsafe input before replacement.
- Security / permissions: no apps, MCP, network, send, or scheduler tools.
- Feature flags / toggles: named mode and bounded item limit.
- Performance / SLAs: bounded linear rendering; threshold set before Ready.
- Observability: record count, rendered count, mode, coverage, warning codes, contained path.

---

## Diagrams

```mermaid
flowchart LR
    Reminders[Validated reminders] --> Select[Select mode]
    Select --> Escape[Escape and bound]
    Escape --> Payload[Local email payload]
```

---

## Verification

### Test environment

- Environment / stack: Windows PowerShell and isolated temporary roots.
- Data and reset strategy: synthetic reminder-state fixtures and exact golden text.
- External dependencies: none.

### Test commands

- build: not applicable.
- test: `powershell -NoProfile -ExecutionPolicy Bypass -File .codex/skills/email-manager/reminder-composition/scripts/Test-ReminderComposition.ps1` (to be implemented).
- format: PowerShell parse, JSON/Markdown validation, golden inspection.
- coverage: named REMCOMP scenarios.

### Test flows

**Positive scenarios**

| ID              | Description               | Level       | Expected result              | Data / Notes    |
| --------------- | ------------------------- | ----------- | ---------------------------- | --------------- |
| REMCOMP-POS-001 | All named modes           | Integration | Exact golden subjects/bodies | Mixed fixture   |
| REMCOMP-POS-002 | Complete/partial coverage | Unit        | Accurate coverage display    | Status fixtures |

**Negative scenarios**

| ID              | Description                  | Level    | Expected result          | Data / Notes        |
| --------------- | ---------------------------- | -------- | ------------------------ | ------------------- |
| REMCOMP-NEG-001 | Raw/sensitive/hostile fields | Security | Reject or inert escape   | Adversarial fixture |
| REMCOMP-NEG-002 | Connector/send intent        | Contract | Denied; no external call | Tool-policy test    |

**Edge cases**

| ID               | Description        | Level       | Expected result               | Data / Notes      |
| ---------------- | ------------------ | ----------- | ----------------------------- | ----------------- |
| REMCOMP-EDGE-001 | Empty/limit/replay | Integration | Explicit deterministic output | Boundary fixtures |

### Test mapping

- Integration tests: full payload goldens and replacement.
- API tests: none.
- UI / E2E tests: PLAN-02 synthetic pipeline.
- Unit tests: selection, sorting, escaping, limits.
- Static analysis: tool/field/path allowlists.

### Non-functional checks

- Performance / load: maximum bounded items.
- Security / privacy: no prohibited content or connector access.
- Observability: safe metadata only.

---

## Definition of Done

- Behaviour matches `R6.1-*` through `R6.5-*` and exact goldens are inspected.
- Positive, negative, edge, privacy, determinism, and PLAN-01 regressions pass.
- No connector or scheduling tool is exposed.
- Documentation and evidence are synchronized.

---

## References

- [PLAN-02](../03-PLAN/PLAN-02-PHASE2-reminder-emails.md)
- [Design sections 9, 10, 15, and Phase 2](../01-DESIGN/DESIGN.md)
- [FEATURE-05](FEATURE-05-reminder-policy-and-state.md)
