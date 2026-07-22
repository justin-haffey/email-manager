# ADR-005: Versioned Reminder and Delivery-Audit State

Status: Accepted  
Date: 2026-07-22  
Related Features: [FEATURE-05](../04-FEATURE/FEATURE-05-reminder-policy-and-state.md), [FEATURE-07](../04-FEATURE/FEATURE-07-self-reminder-gmail-delivery.md), [FEATURE-13](../04-FEATURE/FEATURE-13-daily-summary-email.md), and [FEATURE-14](../04-FEATURE/FEATURE-14-weekly-summary-email.md)

---

## Implementation plan (step-by-step)

- [x] Accept the side-by-side state boundary, schema version, retention, and rollback rules.
- [ ] Define the JSONL record schemas and version manifest beneath the selected root.
- [ ] Implement contained atomic snapshot replacement, validation, retention, and recovery.
- [ ] Add deterministic privacy, replay, interrupted-write, retention, and rollback fixtures.
- [ ] Run feature-local and Phase 1 regression suites before updating implementation evidence.

---

## Context

ADR-003 owns Phase 1 correlated-state schema v1 and forbids silently extending it. PLAN-02 needs reminder lifecycle and delivery-audit records; ADR-004 needs safe pre-send lifecycle evidence without retaining rendered bodies or connector secrets. Current Phase 1 state helpers already enforce containment, privacy checks, and atomic writes.

Goals are a deterministic, replay-safe Phase 2 state home, preservation of Phase 1 state, and minimized retention. Non-goals are a Phase 1 migration, a database, raw message/event content, credentials/tokens, delivery enablement, and scheduling.

---

## Stakeholders (who needs this to be clear)

| Role | What they need to know | Question answered |
| --- | --- | --- |
| Product / Owner | Durable behavior and retention | What is retained and removable? |
| Engineering | Root, versioning, and atomicity | Where may Phase 2 state live? |
| Security / Operations | Privacy and rollback | Which data is prohibited? |
| QA | Recovery and pruning | What must preserve prior valid state? |

---

## Decision

Store Phase 2 reminder, delivery-audit, and run-health data in a new side-by-side `.codex/state/reminders/v1/` root; never modify or reinterpret `.codex/state/correlated/v1/`.

Key points:

- The root contains a schema manifest and bounded JSONL snapshots for reminder records, delivery-audit records, and run-health records. Every record carries `schema_version: 1`, a stable logical ID, timestamps, and safe status/warning fields.
- Reminder records may retain kind, safe source IDs, policy version, logical due window, lifecycle status, and a source-state fingerprint. Delivery records may retain batch key, payload fingerprint, recipient-match boolean, attempt/status, timestamps, warning codes, and safe receipt ID. Run records may retain mode/window/lease/result/counts/duration/warnings.
- Raw bodies, event descriptions, attachments, credentials, OAuth tokens, rendered email content, and provider response payloads are prohibited.
- The writer validates containment, schema, and prohibited fields before atomically replacing a temporary sibling snapshot. Failed validation or replacement preserves the last valid snapshot.
- Active records remain. Terminal records are retained for 30 calendar days, then pruned deterministically from a caller-supplied frozen clock. Pruning never deletes active, review-required, or ambiguous delivery records.
- A future schema uses a new sibling root such as `reminders/v2` and requires a new ADR. Mixed-version reads and in-place v1 upgrades are denied.
- Rollback disables Phase 2 readers/writers and leaves the reminder root intact; it never alters Phase 1 correlated state.

---

## Diagram

```mermaid
flowchart LR
    C[Phase 1 correlated v1] --> R[Reminder policy]
    R --> V[Validate minimized records]
    V --> T[Temporary v1 snapshot]
    T --> A[Atomic replace]
    A --> S[.codex/state/reminders/v1]
    S --> D[Safe delivery audit]
    S --> H[Manual run health]
```

---

## Alternatives considered

### Extend correlated state v1

- Pros: one state tree.
- Cons: violates ADR-003's ownership and compatibility boundary.
- Rejected because: Phase 2 state must be independently versioned and reversible.

### Use an external database or provider mailbox metadata

- Pros: richer queries.
- Cons: infrastructure, credentials, and external retention dependencies.
- Rejected because: PLAN-02 is local and does not need an external data service.

### Retain raw content for audit

- Pros: easier reconstruction.
- Cons: unnecessary privacy risk.
- Rejected because: safe identifiers, fingerprints, statuses, and receipt IDs meet the audit need.

---

## Consequences

### Positive

- Phase 2 can implement lifecycle and reconciliation without destabilizing Phase 1.
- The boundary supports independent tests, rollback, and future schema evolution.

### Negative / risks

- Snapshot storage is less flexible than a database.
- Thirty-day terminal retention limits long-term diagnostics.

Mitigation: bounded inputs, deterministic pruning, and a new ADR for expansion.

---

## Impact

### Code

- Affected modules: future reminder-policy, composition, delivery, and manual-orchestration skills.
- New responsibility: a Phase 2 state adapter owns validation, atomic writes, retention, and version refusal.
- Toggle: no delivery or schedule capability is enabled by this ADR.

### Data / configuration

- New data: `reminders/v1` only; correlated v1 is unchanged.
- Configuration: 30-day terminal retention; no secrets in configuration.
- Compatibility: readers require one supported schema version and fail closed on absent, mixed, or unknown versions.

### Documentation

- FEATURE-05, FEATURE-07, FEATURE-13, and FEATURE-14 link to this ADR.
- PLAN-02 records the state decision and release gate.
- DESIGN records the side-by-side boundary; no architecture-overview document exists.

---

## Verification

### Objectives

- Prove exact root containment and unchanged Phase 1 correlated-state bytes.
- Prove prohibited fields and invalid/mixed schemas are rejected before replacement.
- Prove replay, interrupted writes, terminal pruning, and rollback preserve valid prior state and active/ambiguous records.

### Test environment

- Local Windows PowerShell with isolated temporary `.codex/state` roots, synthetic minimized records, frozen clocks, and injected write failures.
- No external dependency is required.

### Test commands

- test: `powershell -NoProfile -ExecutionPolicy Bypass -File .codex/skills/email-manager/reminder-policy/scripts/Test-ReminderPolicy.ps1` (to be implemented).
- regression: `powershell -NoProfile -ExecutionPolicy Bypass -File .codex/scripts/Test-Phase1Customizations.ps1`.
- static analysis: PowerShell parsing plus exact path/schema/prohibited-field inspection.

### New or changed tests

| ID | Scenario | Level | Expected result |
| --- | --- | --- | --- |
| REMSTATE-POS-003 | Valid v1 snapshots | Integration | Contained atomic replacement |
| REMSTATE-NEG-002 | Raw content, secret, wrong root, or mixed schema | Security | Rejected before replacement |
| REMSTATE-EDGE-003 | Interruption or restart during replacement | Integration | Prior valid snapshot survives |
| REMSTATE-EDGE-004 | Terminal vs active/ambiguous pruning | Integration | Only eligible terminal records prune |

### Regression and analysis

- Run FEATURE-05 through FEATURE-08 suites and Phase 1 aggregate verification when implemented.
- Observe only safe counts, schema version, status, prune count, duration, and warning codes.

---

## Rollout and migration

- Introduce the empty v1 root and manifest only through the state adapter; do not import or mutate Phase 1 records.
- Absent Phase 2 state means unavailable state, not empty historical evidence.
- Rollback disables Phase 2 access and preserves the root for inspection; deletion remains a separate authorized cleanup action.

---

## References

- [DESIGN](../01-DESIGN/DESIGN.md), sections 12.3, 14.3, 15, and Phase 2.
- [PLAN-02](../03-PLAN/PLAN-02-PHASE2-reminder-emails.md).
- [ADR-003](ADR-003-schema-v1-local-state-and-markdown.md) and [ADR-004](ADR-004-exact-recipient-gmail-delivery.md).
- [FEATURE-05](../04-FEATURE/FEATURE-05-reminder-policy-and-state.md), [FEATURE-07](../04-FEATURE/FEATURE-07-self-reminder-gmail-delivery.md), [FEATURE-13](../04-FEATURE/FEATURE-13-daily-summary-email.md), and [FEATURE-14](../04-FEATURE/FEATURE-14-weekly-summary-email.md).

---

## Filing checklist

- [x] File saved under `.swe/02-ADR/ADR-005-versioned-reminder-audit-state.md`.
- [x] Status reflects the user-approved decision; no implementation or external mutation is implied.
- [x] Links, tests, and ADRs are filled in.
- [x] Diagram section contains Mermaid.
- [x] DESIGN and PLAN-02 are synchronized.
