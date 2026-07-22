# ADR-004: Isolated Exact-Recipient Gmail Delivery

Status: Accepted  
Date: 2026-07-22  
Related Features: [FEATURE-07](../04-FEATURE/FEATURE-07-self-reminder-gmail-delivery.md), [FEATURE-13](../04-FEATURE/FEATURE-13-daily-summary-email.md), and [FEATURE-14](../04-FEATURE/FEATURE-14-weekly-summary-email.md)

---

## Implementation plan (step-by-step)

- [x] Record the accepted Phase 2 delivery boundary and the exact authorized recipient.
- [ ] Inspect the installed Gmail send operation, grants, safe receipt fields, and definitive non-delivery semantics before creating a connector binding.
- [ ] Create an isolated Phase 2 delivery skill/agent with delivery disabled by default and an allowlist containing only the inspected send operation.
- [ ] Implement versioned-envelope validation, intent/attempt/receipt reconciliation, denial checks, and bounded safe retry behavior after the reminder/audit-state ADR is accepted.
- [ ] Add fake-connector, fault-injection, policy-inspection, and Phase 1 regression tests.
- [ ] Obtain separate explicit authorization before enabling a connector grant or conducting one exact-recipient live smoke; record the evidence and synchronize the SWE records.

---

## Context

Phase 1 is an accepted, read-only Codex workflow. Its existing Gmail bindings allow only profile, search, and read operations; its agents must not send, draft, label, or otherwise mutate Gmail. [ADR-001](ADR-001-codex-native-project-runtime.md) and [ADR-002](ADR-002-installed-read-only-connectors.md) deliberately establish that boundary.

PLAN-02 adds self-addressed reminders and daily/weekly summary emails. FEATURE-07 defines an exact-recipient Gmail adapter, while FEATURE-13 and FEATURE-14 reuse that adapter for their eligible summary batches. The product design and PLAN-02 identify `justinhaffey5@gmail.com` as the sole authorized destination, but delivery had no accepted architecture decision for isolation, authorization, and ambiguous outcomes.

The Gmail send operation, granted scopes, receipt fields, lookup support, and definitive non-delivery semantics have not yet been inspected. ADR-003 also prohibits silently extending the Phase 1 schema v1, so durable reminder and delivery-audit storage require a separate versioned-state decision.

Goals:

- Allow a narrowly bounded future Phase 2 self-delivery capability without changing the existing Phase 1 read-only agents or allowlists.
- Make unauthorized recipients, message shapes, Gmail operations, Calendar operations, retries, and ambiguous results fail closed.
- Define safe lifecycle invariants that later implementation and test evidence must prove.

Non-goals:

- Implementing or enabling Gmail delivery, inspecting connector grants, or sending a live message.
- Scheduling or registering a background task.
- Extending reminder/audit persistence, changing Phase 1 state, replying, drafting, forwarding, attaching files, or performing any Gmail or Calendar operation beyond the future exact send.

This is a narrowly scoped Phase 2 exception to ADR-002's Gmail-send prohibition. It does not supersede ADR-002 for Phase 1 or any other Gmail/Calendar action.

---

## Stakeholders (who needs this to be clear)

| Role | What they need to know | Questions this ADR answers |
| --- | --- | --- |
| Product / Owner | The one mailbox and message types that can later be enabled | What may be sent, and what remains prohibited? |
| Engineering | Isolation, envelope, lifecycle, and state boundaries | Which new capability may call Gmail and with what inputs? |
| Security / Operations | Least privilege, enablement, audit, and rollback | How is outbound authority constrained and revoked? |
| QA | Deterministic denial, replay, and fault scenarios | What must be proven before a live smoke? |

---

## Decision

Create a future, isolated Phase 2 Gmail delivery capability that may send one validated reminder or summary envelope only to `justinhaffey5@gmail.com`, while all existing Phase 1 Gmail and Calendar bindings remain read-only and unchanged.

Key points:

- The recipient is a frozen policy value. Normalize case and surrounding whitespace only, then exact-match `justinhaffey5@gmail.com`; display names, aliases, plus-addressing, source-content recipients, and runtime overrides are denied before a connector call.
- Delivery is disabled by default. An explicit implementation enablement gate, an inspected connector grant, and separate explicit authorization are required before any live send or smoke. This ADR's acceptance authorizes none of those external actions.
- The new capability is separate from the Phase 1 supervisor, triage, monitor, coordinator, and daily-briefing agents. It must not broaden their app configurations or their read-only skill contracts.
- A delivery request must contain a versioned, validated envelope with a stable batch key, source/payload fingerprint, recipient-match result, allowed message type, and bounded rendered content. Reminder envelopes originate from validated FEATURE-06 composition. FEATURE-13 and FEATURE-14 candidates must pass the same approved composition/envelope contract; arbitrary feature payloads are denied.
- The dedicated delivery invocation exposes only the inspected exact send operation. It denies, before connector execution, drafts, replies or thread sends, forwarding, attachments, CC/BCC, labels, stars, read-state changes, archive/delete/spam/settings, arbitrary recipients, all other Gmail tools, and every Calendar operation.
- The later state design must atomically record `prepared` before an attempt and `attempt_started` immediately before connector invocation. It may retain only the batch key, fingerprints, recipient-match flag, status/attempt information, timestamps, warning codes, and safe receipt identifier; it must not retain bodies, credentials, provider tokens, or unbounded provider metadata.
- A definitive receipt records `delivered`. An `attempt_started` record without a definitive receipt becomes `review_required` or `ambiguous` and must never replay automatically. Recovery may resume only a `prepared` record. One retry is permitted only when inspected provider evidence conclusively proves that the earlier invocation did not deliver; otherwise delivery stops for review. This is an at-most-once-delivery safeguard, not a claim of provider-level exactly-once delivery.
- ADR-004 defines the contract and invariants only. The later reminder/audit-state ADR selects the contained schema, retention, migration, and rollback; the scheduler ADR selects execution/registration behavior.

---

## Diagram

```mermaid
flowchart LR
    P1[Phase 1 read-only agents] --> S[Minimized local state]
    S --> C[Validated reminder or summary envelope]
    C --> V{ADR-004 validation}
    V -->|Denied| X[Local denial status]
    V -->|Allowed and enabled| I[Isolated Phase 2 delivery capability]
    I --> A[Prepared then attempt_started audit]
    A --> G[One restricted Gmail send operation]
    G --> R{Definitive receipt?}
    R -->|Yes| D[Delivered safe receipt]
    R -->|No| Q[Review required no replay]
```

---

## Alternatives considered

### Extend the existing Phase 1 Gmail agents with send access

- Pros: fewer new configurations.
- Cons: converts broad Phase 1 read paths into a mutation-capable surface and risks unrelated Gmail operations.
- Rejected because: it violates the least-privilege/read-only boundaries accepted in ADR-001 and ADR-002.

### Use an unrestricted Gmail connector after recipient validation

- Pros: simpler initial implementation.
- Cons: validation defects or future changes could expose drafts, replies, mailbox mutation, or arbitrary recipients.
- Rejected because: recipient validation alone is not a sufficient tool-permission boundary.

### Defer all Gmail delivery until every Phase 2 decision is complete

- Pros: no outbound-decision work now.
- Cons: leaves FEATURE-07, FEATURE-13, and FEATURE-14 without the common delivery boundary they require.
- Rejected because: an accepted, disabled-by-default decision can safely unblock specification work while implementation remains gated.

---

## Consequences

### Positive

- Reminder and summary features share one precise self-delivery contract.
- Current Phase 1 agents retain their verified read-only Gmail/Calendar surfaces.
- Ambiguous provider outcomes fail closed instead of risking duplicate mail.
- The decision separates architecture acceptance from connector grant, runtime enablement, live delivery, and scheduler registration.

### Negative / risks

- Implementation requires a new isolated agent/skill, a future state ADR, and thorough fake-connector testing.
- Connector receipt and non-delivery semantics are presently unverified.
- A provider may not offer sufficient evidence to retry safely, producing review-required outcomes.

Mitigations: delivery remains disabled until connector inspection and explicit authorization; ambiguous attempts never replay automatically; tests use deterministic fakes before any separately authorized one-message smoke.

---

## Impact

### Code

- Affected modules / services: future `.codex/skills/email-manager/self-reminder-delivery/` and a dedicated Phase 2 agent configuration; existing Phase 1 agent files are intentionally unaffected.
- New boundaries / responsibilities: composition creates validated envelopes; the isolated delivery capability validates and invokes the single send operation; a future state component owns lifecycle persistence.
- Feature flags / toggles: delivery is disabled by default. The future enablement must be an explicit non-secret policy setting with a documented revoke/disable path; no runtime recipient override is allowed.

### Data / configuration

- Data model / schema changes: none in this ADR. A separate accepted reminder/audit-state ADR is required before persisting the lifecycle records described here.
- Config changes: no connector, scope, or secret configuration changes occur now. The recipient remains the exact non-secret policy value `justinhaffey5@gmail.com`.
- Backwards compatibility strategy: no Phase 1 state or agent configuration changes. Disabling the future isolated capability restores the accepted Phase 1-only posture.

### Documentation

- Feature docs to update: FEATURE-07, FEATURE-13, and FEATURE-14 link to this decision and retain their implementation gates.
- Testing docs to update: add named REMMAIL policy, replay, fault, and regression evidence when the capability exists.
- Architecture docs to update: DESIGN and PLAN-02 record the accepted isolated delivery boundary; no `docs/Architecture/Overview.md` exists in this repository.
- Notes for `AGENTS.md`: no change is required; its rule that live connector mutation needs separate explicit authorization remains controlling.

---

## Verification

### Objectives

- Prove the Phase 1 Gmail allowlists remain unchanged and contain no send operation.
- Prove only the future isolated capability can expose the inspected send operation, and that all forbidden operations and recipient shapes are denied before connector execution.
- Prove a validated reminder, daily-summary, and weekly-summary envelope produces one fake send and safe receipt metadata.
- Prove crash/replay, timeout, quota, and authentication ambiguity do not produce duplicate sends; retry is allowed only after a fake provider proves non-delivery.
- Prove state/output never contain raw bodies, credentials, tokens, or forbidden provider metadata.

### Test environment

- Environment: local Windows PowerShell with isolated temporary `.codex/state` roots and a deterministic fake Gmail adapter.
- Data and reset strategy: synthetic minimized envelopes, fixed clocks, deterministic receipts/failures, and fault injection around each lifecycle transition.
- External dependencies: none for automated tests. A signed-in Gmail connector is used only for a separately authorized one-message exact-recipient smoke after grant and semantics inspection.

### Test commands

- build: not applicable until the delivery capability is implemented.
- test: `powershell -NoProfile -ExecutionPolicy Bypass -File .codex/skills/email-manager/self-reminder-delivery/scripts/Test-SelfReminderDelivery.ps1` (to be implemented).
- regression: `powershell -NoProfile -ExecutionPolicy Bypass -File .codex/skills/email-manager/Test-Phase1Customizations.ps1`.
- format: validate PowerShell, TOML, JSON, Markdown, and the dedicated tool policy before review.

### New or changed tests

| ID | Scenario | Level | Expected result | Notes / Data |
| --- | --- | --- | --- | --- |
| REMMAIL-POS-001 | Valid reminder/daily/weekly envelope | Integration | One fake send and safe receipt | Fixed batch keys and fakes |
| REMMAIL-NEG-001 | Wrong recipient, alias, display name, CC/BCC, reply, attachment, or forwarding | Security | Denied before connector call | Hostile envelopes |
| REMMAIL-NEG-002 | Forbidden Gmail/Calendar operation or use by a Phase 1 agent | Policy | No exposed or invoked tool | Static policy inspection |
| REMMAIL-EDGE-001 | Crash/restart before and after `attempt_started` | Integration | Only `prepared` resumes; ambiguous attempt requires review | Fault injection |
| REMMAIL-EDGE-002 | Timeout/quota/auth result and confirmed non-delivery | Integration | No blind retry; one bounded retry only with proof | Fake receipt semantics |
| REMMAIL-REG-001 | Phase 1 customization regression | Regression | Existing read-only suites remain green | Aggregate test script |

### Regression and analysis

- Regression suites to run: FEATURE-05 through FEATURE-08, FEATURE-13, FEATURE-14, and `Test-Phase1Customizations.ps1` when implemented.
- Static analysis: inspect dedicated tool allowlists, recipient policy, prohibited fields, and absence of a send operation from Phase 1 agents.
- Monitoring during rollout: safe batch ID, allowed message type, recipient-match flag, lifecycle status, safe receipt ID, retry count, duration, and warning code only.

---

## Rollout and migration

- Migration steps: accept the separate reminder/audit-state ADR; implement and test the isolated capability with fakes; inspect connector semantics; keep delivery disabled; obtain explicit authorization before any single-message smoke; only then consider a release review.
- Backwards compatibility: Phase 1 stays read-only. Summary/reminder features remain local-candidate-only while delivery is disabled or any required gate is missing.
- Rollback: disable or remove the isolated Phase 2 capability and its dedicated send allowlist. Preserve future safe audit records according to the state ADR; do not alter Phase 1 state or bindings.

---

## References

- [DESIGN](../01-DESIGN/DESIGN.md), sections 4, 6.5-6.7, 7, 9-10, 14.1, 15.5, and Phase 2.
- [PLAN-02](../03-PLAN/PLAN-02-PHASE2-reminder-emails.md).
- [FEATURE-05](../04-FEATURE/FEATURE-05-reminder-policy-and-state.md), [FEATURE-06](../04-FEATURE/FEATURE-06-reminder-composition.md), [FEATURE-07](../04-FEATURE/FEATURE-07-self-reminder-gmail-delivery.md), [FEATURE-08](../04-FEATURE/FEATURE-08-reminder-scheduling-and-reconciliation.md), [FEATURE-13](../04-FEATURE/FEATURE-13-daily-summary-email.md), and [FEATURE-14](../04-FEATURE/FEATURE-14-weekly-summary-email.md).
- [ADR-001](ADR-001-codex-native-project-runtime.md), [ADR-002](ADR-002-installed-read-only-connectors.md), and [ADR-003](ADR-003-schema-v1-local-state-and-markdown.md).
- Current Phase 1 Gmail binding: `.codex/agents/email-manager/email-calendar-supervisor.toml`.

---

## Filing checklist

- [x] File saved under `.swe/02-ADR/ADR-004-exact-recipient-gmail-delivery.md`.
- [x] Status reflects the user-approved architecture decision (`Accepted`); no implementation or external mutation is implied.
- [x] Links to related features, tests, and ADRs are filled in.
- [x] Diagram section contains a Mermaid diagram.
- [x] DESIGN and PLAN-02 record the changed delivery boundary.
