# Feature: Local Correlated State

Status: Complete

Links:

- Plan: [PLAN-01](../03-PLAN/PLAN-01-PHASE1-read-only-briefing.md)
- Modules: [local-correlated-state](../../.codex/skills/email-manager/local-correlated-state/), [daily-briefing-agent](../../.codex/agents/email-manager/daily-briefing-agent.toml), and [email-calendar-supervisor](../../.codex/agents/email-manager/email-calendar-supervisor.toml)
- ADRs: [ADR-001](../02-ADR/ADR-001-codex-native-project-runtime.md), [ADR-002](../02-ADR/ADR-002-installed-read-only-connectors.md), and [ADR-003](../02-ADR/ADR-003-schema-v1-local-state-and-markdown.md)

---

## Implementation plan (step-by-step)

- [x] Accept the Codex-native runtime and schema-v1 local-state decisions; define record, handoff, correlation, retention, migration, and recovery contracts.
- [x] Add repository ignore/protection rules and synthetic thread, event, run, privacy, malformed, unsupported-version, weak-correlation, and intake-handoff fixtures.
- [x] Implement strict validation, intake adaptation, same-directory atomic replacement, stable-key replay merge, mutual-ID correlation, retention, deterministic ordering, and safe recovery.
- [x] Add executable schema, restart, replay, correlation, privacy, retention, path, version, malformed-state, and fault-injection tests.
- [x] Run the feature suite and recorded aggregate Phase 1 regression/security suite.
- [x] Verify intake-handoff-to-state integration, nullable uncertainty preservation, candidate cleanup, and stable deterministic output.
- [x] Synchronize this feature and PLAN-01 with implementation evidence and residual limitations.

---

## Purpose

Provide a durable, auditable, replay-safe local view of normalized mail and calendar records without storing credentials, sensitive documents, raw bodies, or full mailbox/calendar exports.

---

## Stakeholders (who needs this to be clear)

| Role | What they need from this spec |
| --- | --- |
| Product / Owner | Traceable state, conservative correlation, bounded retention, and explicit uncertainty. |
| Agent Engineering | Schema-v1, intake-handoff, identity, atomicity, replay, correlation, and failure contracts. |
| Security / Operations | Exact containment, minimization, retention, corruption behavior, migration, and rollback. |
| QA | Executable restart, duplicate, malformed, partial-write, version, privacy, retention, and false-correlation fixtures. |

---

## Scope

### In scope

- Strict schema-v1 JSONL thread, event, decision, and coordinator-run records.
- Intake adaptation, atomic commit/recovery, stable source identity, replay deduplication, mutual-ID correlation, retention, and deterministic queries.
- Data minimization, ignored local state, exact path containment, safe reason codes, and side-by-side future migration boundaries.

### Out of scope

- Connector reads, raw/full mailbox or calendar archives, attachments, credentials, identity documents, CRM/ATS behavior, and feedback learning.
- Cloud databases, encryption-key management, automatic backups, cross-device synchronization, and in-place schema migration.
- Phase 2 reminder-delivery state or any external action.

---

## Business Rules

- `R3.1-persist_state`: validate and atomically persist only closed schema-v1 envelopes under `.codex/state/correlated/v1/records.jsonl`.
- `R3.2-deduplicate_replay`: merge by `record_type|source|source_id`; newer observation wins, equal timestamps use canonical JSON, and output/property ordering is deterministic.
- `R3.3-correlate_sources`: correlate a thread and event only when both explicitly name the other's stable source ID; weak, one-sided, or similarity-only evidence stays unlinked.
- `R3.4-protect_local_data`: reject prohibited fields/values, secrets, tokens, attachments, identity documents, raw bodies, and paths outside the exact state root; default retention is 30 days.
- `R3.5-recover_safely`: validate input and existing state before replacement; malformed/corrupt/unsupported input cannot replace the last valid v1 state.

---

## User Flows

### Primary flows

1. The coordinator produces a bounded intake handoff outside durable state.
2. The adapter validates and minimizes the handoff into a schema-v1 candidate.
3. The commit helper validates candidate and existing state, merges stable identities, rebuilds approved correlations, applies retention, and atomically replaces the canonical JSONL.
4. The caller removes temporary handoff/candidate files; FEATURE-04 reads only canonical contained state.

### Edge cases

- Replayed or reordered source input yields the same logical records and byte-stable canonical order.
- Nullable source facts remain null; display placeholders never enter durable state.
- Weak/one-sided correlation evidence remains unlinked with uncertainty.
- Malformed state, unsupported schema, privacy violation, path escape, or injected pre-replace failure preserves prior state and returns a safe code.
- Future schema versions must write side-by-side and leave v1 untouched until separately approved.

---

## System Behaviour

- Entry points: [Convert-IntakeToStateCandidate.ps1](../../.codex/skills/email-manager/local-correlated-state/scripts/Convert-IntakeToStateCandidate.ps1) and [Commit-CorrelatedState.ps1](../../.codex/skills/email-manager/local-correlated-state/scripts/Commit-CorrelatedState.ps1).
- Reads from: validated FEATURE-01/02 handoffs and existing schema-v1 local state.
- Writes to: only `.codex/state/correlated/v1/records.jsonl` beneath the caller-supplied exact state root.
- Side effects: one contained atomic state replacement and safe result metadata; no connector/network/database action.
- Idempotency: deterministic stable-key merge, canonical tie-break/order, rebuilt correlations, and fixed retention reference.
- Error handling: reject before replacement, preserve prior valid state, clean temporary artifacts, and expose safe error codes.
- Security: closed schema, prohibited-field/value scan, exact path resolution, local ignored state, and no secret/raw export.
- Performance: bounded Phase 1 volumes are covered functionally; representative-volume time/memory budgets remain unmeasured.
- Observability: safe accepted/deduplicated/expired/correlated counts, schema version, status, and contained paths only.

---

## Diagrams

```mermaid
flowchart LR
    H[Intake handoff] --> A[Validate and minimize]
    A --> C[Schema-v1 candidate]
    C --> M[Merge and deduplicate]
    M --> R[Mutual-ID correlation]
    R --> T[Retention]
    T --> J[Atomic correlated/v1/records.jsonl]
```

---

## Verification

Local implementation, integration, privacy, and recovery verification is complete. No connector or external system is required by this feature.

### Test environment

- Local Windows PowerShell with per-test temporary directories whose final contained path is `.codex/state`.
- Synthetic JSON/JSONL fixtures and fixed retention references; no live Gmail/Calendar access.
- Tests clean only their resolved temporary roots and caller-created handoff/candidate files.

### Test commands and evidence

- Feature suite: `powershell -NoProfile -ExecutionPolicy Bypass -File .codex/skills/email-manager/local-correlated-state/scripts/Test-LocalCorrelatedState.ps1`
  - Result: `Local correlated state verification passed: 17 tests.`
- Aggregate suite: `powershell -NoProfile -ExecutionPolicy Bypass -File .codex/scripts/Test-Phase1Customizations.ps1`
  - Current green evidence: 119 structural checks, Gmail 15/15, Calendar 17/17, State 18/18, and Brief 15/15.
- Build/format/coverage: not applicable as separate gates; PowerShell parsing, skill structure, JSON/JSONL validation, deterministic behavior, privacy, and containment are executable suite assertions.

### Test flows

| ID | Level | Verified result |
| --- | --- | --- |
| STATE-POS-001 | Integration | Valid mixed records commit and reconstruct identically after restart. |
| STATE-POS-002 | Integration | Replay produces deterministic output with no duplicate logical records. |
| STATE-POS-003 | Unit/Integration | Mutual explicit IDs create a link and preserve reason evidence. |
| STATE-NEG-001 | Unit | Missing/invalid required fields are rejected before commit. |
| STATE-NEG-002 | Unit | Weak or one-sided evidence remains unlinked. |
| STATE-NEG-003 | Security | Synthetic prohibited content is rejected and prior state is preserved. |
| STATE-EDGE-001 | Integration | Input-order changes produce the same deterministic state. |
| STATE-EDGE-002 | Integration | Injected interruption and malformed state preserve prior valid state. |
| STATE-EDGE-003 | Integration | Future schema input fails visibly with migration/rollback guidance and no mutation. |

### E2E and inspection evidence

- [x] Nullable intake handoff maps and commits without inventing title/time values.
- [x] Inconsistent known nullable event input is rejected.
- [x] Long provider Calendar IDs are preserved behind bounded hashed envelope IDs, and offset-bearing timed events preserve an absent named provider timezone without invention.
- [x] Sensitive-string rejection preserves the previous candidate/state.
- [x] Default and bounded override retention behavior pass.
- [x] Durable-state candidate paths and escaping state roots are rejected.
- [x] Caller temporary handoff/candidate artifacts are removed after the fixture E2E.
- [x] Canonical JSONL output was parsed/inspected by the suite after commit, restart, replay, and failure paths.

---

## Definition of Done

- [x] `R3.1-persist_state` through `R3.5-recover_safely` are implemented and mapped to executable checks.
- [x] Schema, restart, replay, correlation, privacy, retention, path, partial-write, malformed-state, and version scenarios pass.
- [x] ADR-003 documents schema, location, minimization, retention, migration, backup boundary, and rollback.
- [x] FEATURE-04 integration consumes the canonical state contract and preserves uncertainty.
- [x] Plan status, evidence, and limitations are synchronized.

### Residual risks

- Local ignored state has no automatic backup, cross-device sync, or encryption-key management.
- Strict minimization can require later connector rereads for reclassification; those reads remain separately authorized.
- JSONL has no database indexes/transactions and representative-volume performance is not benchmarked.
- Any schema after v1 requires a new approved side-by-side migration and rollback decision.

---

## References

- [Design](../01-DESIGN/DESIGN.md)
- [State skill](../../.codex/skills/email-manager/local-correlated-state/SKILL.md)
- [State schema v1](../../.codex/skills/email-manager/local-correlated-state/references/state-schema-v1.md)
- [Intake adapter contract](../../.codex/skills/email-manager/local-correlated-state/references/intake-adapter-v1.md)
- [Feature test](../../.codex/skills/email-manager/local-correlated-state/scripts/Test-LocalCorrelatedState.ps1)
