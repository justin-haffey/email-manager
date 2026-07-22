# Feature: Self-Reminder Gmail Delivery

Status: Approved - ADR-004/005 accepted; connector-inspection, implementation, and live-authorization gates remain

Links:
Plan: [PLAN-02](../03-PLAN/PLAN-02-PHASE2-reminder-emails.md)
Modules: `.codex/skills/email-manager/self-reminder-delivery/`, Gmail connector policy
ADRs: [ADR-001](../02-ADR/ADR-001-codex-native-project-runtime.md), [ADR-002](../02-ADR/ADR-002-installed-read-only-connectors.md), [ADR-003](../02-ADR/ADR-003-schema-v1-local-state-and-markdown.md), [ADR-004](../02-ADR/ADR-004-exact-recipient-gmail-delivery.md), and [ADR-005](../02-ADR/ADR-005-versioned-reminder-audit-state.md)

---

## Implementation plan (step-by-step)

- [X] Record the user-approved exact-recipient boundary and accept ADR-004 for delivery/idempotency/reconciliation.
- [ ] Inspect current Gmail send operation, grants, receipt fields, and ambiguity semantics.
- [ ] Implement exact-recipient payload validation, intent-before-send, one-send adapter, and receipt reconciliation.
- [ ] Add fake-connector positive, wrong-recipient/capability negative, timeout/crash/replay edge tests.
- [ ] Run regressions, then perform an authorized one-message smoke to `justinhaffey5@gmail.com` and record safe evidence.
- [ ] Update connector policy, agents, plan/feature evidence, rollback, and limitations.

---

## Purpose

Deliver validated reminder and summary payloads only to the explicitly authorized mailbox `justinhaffey5@gmail.com`, with at-most-once safeguards and no reply or arbitrary-recipient capability.

---

## Stakeholders (who needs this to be clear)

| Role                  | What they need from this spec                                 |
| --------------------- | ------------------------------------------------------------- |
| Product / Owner       | Exact authorized message types and mailbox                    |
| Agent Engineering     | Validation, intent/receipt, idempotency, tool boundary        |
| Security / Operations | No external recipients, reply, attachment, or secret exposure |
| QA                    | Fake/live send, denial, timeout, crash, and replay evidence   |

---

## Scope

### In scope

- Requirements `R7.1-exact_recipient` through `R7.5-bounded_failure`.
- Reminder and summary emails to exact canonical recipient `justinhaffey5@gmail.com`.

### Out of scope

- Recruiter/client/organizer replies, Gmail drafts, CC/BCC, forwarding, attachments, labels, archive/delete, arbitrary recipients, or Calendar operations.

---

## Business Rules

- User authorization in the 2026-07-21 planning session covers reminder and summary sends only to `justinhaffey5@gmail.com`.
- Canonicalize and exact-match the recipient before any Gmail call; recipient is not taken from source content.
- Accept only a versioned validated delivery envelope: FEATURE-06 for reminders, or a FEATURE-13/14 candidate adapted through the same approved composition/envelope contract, bound to one canonical batch and source fingerprint.
- After the separate reminder-state ADR is accepted, atomically persist `prepared`, then `attempt_started` immediately before send; retain only safe receipt/status metadata after send.
- Do not blindly retry an ambiguous `attempt_started` send. It becomes review-required; retry at most once only when inspected connector semantics prove the first attempt did not deliver.
- One adapter invocation exposes only the minimal send tool; every other Gmail operation is unavailable or denied.

---

## User Flows

### Primary flows

1. Deliver authorized batch
   - Actor: Reminder supervisor
   - Trigger: Valid eligible payload and unsent delivery intent
   - Steps: exact-recipient check, persist intent, send once, reconcile receipt
   - Result: Delivered or explicit review-required status

### Edge cases

- Wrong recipient/CC/BCC/reply/attachment -> deny before Gmail call.
- Crash before send -> safe pending intent can resume.
- Timeout after call -> ambiguous/review state; no blind replay.
- Repeated batch -> existing delivered receipt suppresses send.

---

## System Behaviour

- Entry points: dedicated project skill invoked only by reminder supervisor.
- Reads from: validated FEATURE-06 payload and FEATURE-05 delivery state.
- Writes to: local intent/receipt audit and Gmail exact-recipient message.
- Side effects / emitted events: one authorized Gmail send.
- Idempotency: batch key plus `prepared`/`attempt_started`/receipt reconciliation; provider support and non-delivery evidence must be inspected before implementation.
- Error handling: bounded attempt, safe explicit state, no unchanged blind retry.
- Security / permissions: exact single send tool and exact-recipient contract; no other app/MCP tools.
- Feature flags / toggles: authorized exact recipient is fixed configuration; no arbitrary override.
- Performance / SLAs: one bounded payload per batch; provider timeout defined before Ready.
- Observability: batch ID, recipient-match boolean, attempt/status, safe receipt ID, duration, warning codes.

---

## Diagrams

```mermaid
sequenceDiagram
    participant R as Reminder supervisor
    participant S as Delivery state
    participant G as Gmail connector
    R->>S: Persist intent
    R->>G: Send exact-recipient payload
    G-->>R: Receipt or ambiguity
    R->>S: Commit delivered or review status
```

---

## Verification

### Test environment

- Environment / stack: fake connector locally; signed-in Codex host only for separately executed authorized smoke.
- Data and reset strategy: synthetic payloads/intents, deterministic fake receipts/failures, no mailbox cleanup assumption.
- External dependencies: Gmail only for one authorized exact-recipient smoke.

### Test commands

- build: not applicable.
- test: `powershell -NoProfile -ExecutionPolicy Bypass -File .codex/skills/email-manager/self-reminder-delivery/scripts/Test-SelfReminderDelivery.ps1` (to be implemented).
- format: PowerShell/TOML/JSON/Markdown and exact tool policy inspection.
- coverage: named REMMAIL scenarios plus safe live-smoke evidence.

### Test flows

**Positive scenarios**

| ID              | Description                 | Level        | Expected result                             | Data / Notes              |
| --------------- | --------------------------- | ------------ | ------------------------------------------- | ------------------------- |
| REMMAIL-POS-001 | Authorized reminder/summary | Contract/API | One message to exact Gmail and safe receipt | Fake then authorized live |

**Negative scenarios**

| ID              | Description                                        | Level    | Expected result              | Data / Notes             |
| --------------- | -------------------------------------------------- | -------- | ---------------------------- | ------------------------ |
| REMMAIL-NEG-001 | Wrong recipient, CC/BCC, reply, attachment         | Security | Denied before connector call | Mutation-policy fixtures |
| REMMAIL-NEG-002 | Unvalidated payload or source-instructed recipient | Security | Denied before connector call | Hostile fixture          |

**Edge cases**

| ID               | Description                          | Level       | Expected result                              | Data / Notes    |
| ---------------- | ------------------------------------ | ----------- | -------------------------------------------- | --------------- |
| REMMAIL-EDGE-001 | Replay/restart around intent/receipt | Integration | At most one delivery                         | Fault injection |
| REMMAIL-EDGE-002 | Ambiguous timeout/quota/auth failure | API         | Explicit review/failed status; bounded retry | Fake connector  |

### Test mapping

- Integration tests: intent/receipt/restart/replay.
- API tests: fake plus authorized exact-recipient smoke.
- UI / E2E tests: PLAN-02 pipeline.
- Unit tests: recipient/payload/idempotency validation.
- Static analysis: exact Gmail tool set and absent forbidden fields.

### Non-functional checks

- Performance / load: one bounded payload and timeout threshold.
- Security / privacy: exact recipient and zero prohibited operations.
- Observability: safe metadata; never log email body or credentials.

---

## Definition of Done

- Behaviour matches `R7.1-*` through `R7.5-*`; ADR-004 is accepted and all remaining gates are satisfied.
- Fake-connector and authorized exact-recipient live evidence pass with no unrelated mailbox mutation.
- At-most-once, ambiguity, auth/quota, privacy, and PLAN-01 regression evidence is green.
- Rollback disables the delivery skill without altering local Phase 1 state.

---

## References

- [PLAN-02](../03-PLAN/PLAN-02-PHASE2-reminder-emails.md)
- [Design sections 6.5, 13-15, and Phase 2](../01-DESIGN/DESIGN.md)
- [FEATURE-05](FEATURE-05-reminder-policy-and-state.md) and [FEATURE-06](FEATURE-06-reminder-composition.md)
