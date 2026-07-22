# ADR-003: Schema-v1 Local State and Contained Markdown

Status: Accepted
Date: 2026-07-21
Related Features: [FEATURE-01](../04-FEATURE/FEATURE-01-gmail-read-only-intake.md), [FEATURE-02](../04-FEATURE/FEATURE-02-calendar-read-only-intake.md), [FEATURE-03](../04-FEATURE/FEATURE-03-local-correlated-state.md), [FEATURE-04](../04-FEATURE/FEATURE-04-markdown-daily-brief.md)

---

## Implementation plan (step-by-step)

- [x] Adopt schema v1 envelopes and minimized thread, event, run, and decision records.
- [x] Constrain durable JSONL and Markdown output beneath ignored `.codex/state` paths.
- [x] Implement validation-before-replacement, stable-ID replay merge, conservative correlation, retention, deterministic ordering, and same-directory atomic writes.
- [x] Provide synthetic privacy, replay, malformed, version, correlation, retention, traversal, and Markdown fixtures.
- [x] Record passing local-state and Markdown regression evidence in FEATURE-03 and FEATURE-04.
- [ ] Require an approved schema change and side-by-side migration/rollback plan before writing any version after v1.

---

## Context

- [PLAN-01](../03-PLAN/PLAN-01-PHASE1-read-only-briefing.md) requires a durable schema, storage, retention, migration, and rollback decision before local state is ready.
- The current contracts define schema v1 at [state-schema-v1.md](../../.codex/skills/email-manager/local-correlated-state/references/state-schema-v1.md) and the contained renderer at [brief-contract-v1.md](../../.codex/skills/email-manager/markdown-daily-brief/references/brief-contract-v1.md).
- Phase 1 needs auditable replay and correlation without retaining raw mailbox exports, event descriptions, secrets, attachments, identity documents, or unnecessary personal content.
- Local output must survive restarts and repeated runs, reject corruption visibly, avoid partial replacement, and remain outside source control.
- The goal is the smallest deterministic local contract that supports a human-readable daily brief and safe future migration.
- Cloud databases, encryption key management, automatic backups, raw-content archives, cross-device synchronization, and brief publication are non-goals.

---

## Stakeholders (who needs this to be clear)

| Role | What they need to know | Questions this ADR must answer |
| --- | --- | --- |
| Product / Owner | What local history exists and for how long | What is retained, minimized, and shown in the brief? |
| Agent Engineering | Schema, replay, correlation, and output contracts | How are repeated and cross-source records handled? |
| Security / Operations | Containment, privacy, corruption, and rollback behavior | Can sensitive or partial data escape or replace valid state? |
| QA | Deterministic fixtures and migration gates | Which failure and replay invariants must remain green? |

---

## Decision

Phase 1 will persist minimized schema-v1 JSONL under `.codex/state/correlated/v1/records.jsonl` and atomically render escaped Markdown only under `.codex/state/daily-briefs/`, with a default 30-day retention period.

Key points:

- Every JSONL line is a strict schema-v1 envelope with `schema_version`, `record_type`, `source`, safe provider-stable `source_id`, offset-aware `observed_at`, and a closed `data` object.
- Supported logical records are Gmail threads, Google Calendar events, coordinator runs, and local decisions. Unknown fields, types, sources, versions, timestamps, IDs, prohibited fields, and prohibited values are rejected before valid state is replaced.
- Durable state stores only normalized display and decision fields needed for the brief/audit. Raw bodies, HTML, headers, descriptions, attachments, tokens, secrets, API keys, identity-document fields, and SSN-like values are prohibited.
- Replay merges on `record_type|source|source_id`. Newer `observed_at` wins; equal timestamps use canonical JSON as a deterministic tie-breaker. Output order and property order are stable.
- Thread/event correlation is created only when both records explicitly name the other's stable source ID. Similar title, company, participant, or time evidence alone never creates a link.
- Retention is evaluated from `observed_at`, defaults to 30 days, and is configurable only from 1 through 365 days. Expired records are removed during a validated commit.
- The state helper validates input and existing state, writes a same-directory temporary file, and atomically replaces only `correlated/v1/records.jsonl`. A rejected write preserves prior valid state.
- The renderer reads v1 state, uses fixed trusted headings and deterministic ordering, escapes all untrusted display values, and atomically replaces only a caller-selected `.md` path beneath `.codex/state/daily-briefs`.
- `.codex/state/**` remains ignored except `.codex/state/.gitkeep`; state and briefs are local artifacts, not committed evidence payloads.
- Unsupported schema versions fail visibly. A future version must write side-by-side under `correlated/vN/`, validate fully before selection, and leave v1 untouched until the new version and rollback are approved. No in-place schema rewrite is allowed.

---

## Diagram

```mermaid
flowchart LR
    Gmail[Normalized Gmail records] --> Validate[Validate and minimize]
    Calendar[Normalized Calendar records] --> Validate
    Validate --> Merge[Stable-ID replay merge]
    Merge --> Correlate[Mutual-ID correlation]
    Correlate --> Retain[Thirty-day retention]
    Retain --> JSONL[correlated/v1/records.jsonl]
    JSONL --> Render[Escape and render]
    Render --> Brief[daily-briefs/date.md]
```

---

## Alternatives considered

### Option A: Separate mutable JSONL files by entity type

- Pros: simple per-type inspection and append workflows.
- Cons: cross-file commit consistency, replay, and correlation become harder to validate atomically.
- Rejected because: one canonical, deterministically sorted v1 file provides a simpler recovery and briefing boundary.

### Option B: SQLite or a cloud database

- Pros: indexing, transactions, queries, and larger data volumes.
- Cons: adds schema tooling, dependencies, backup/security ownership, and possibly an external service.
- Rejected because: Phase 1 volume and queries fit a minimized local JSONL contract.

### Option C: Persist raw source content and infer correlations

- Pros: richer later analysis and more automatic linking.
- Cons: materially increases privacy risk and false-positive correlation.
- Rejected because: Phase 1 needs a brief and audit trace, not a mailbox archive or inferred relationship graph.

### Option D: Overwrite v1 in place during future migrations

- Pros: one stable path and no duplicate version directories.
- Cons: weak rollback and a larger corruption/data-loss window.
- Rejected because: future schemas must be validated side-by-side before selection.

---

## Consequences

### Positive

- State is deterministic, replay-safe, auditable, and easy to inspect locally.
- Privacy and path rules are enforceable before any durable replacement.
- Conservative correlation prevents plausible-but-unproven cross-source links.
- Atomic state and brief replacement preserve the last complete artifact on failure.

### Negative / risks

- JSONL is inefficient for large histories and does not provide database transactions or indexes.
- A 30-day window may omit older relationship context, and local ignored state has no automatic backup.
- Strict minimization can limit later reclassification without rereading a connector.
- Mitigation: keep Phase 1 volumes bounded, preserve safe source IDs, expose uncertainty, and require a new approved decision before storage scope or backup policy expands.

---

## Impact

### Code

- Affected modules / services: [local-correlated-state](../../.codex/skills/email-manager/local-correlated-state/SKILL.md), [markdown-daily-brief](../../.codex/skills/email-manager/markdown-daily-brief/SKILL.md), the supervisor, and daily-briefing agent.
- New boundaries / responsibilities: the state helper exclusively owns validation/merge/correlation/retention/commit; the renderer exclusively owns trusted Markdown structure and contained output.
- Feature flags / toggles: none. Retention days and per-section item limit are validated inputs with bounded ranges.

### Data / configuration

- Data model / schema changes: schema v1 is the accepted durable contract; derived correlation fields are rebuilt on every commit.
- Config changes: default retention is 30 days; brief timezone defaults to `America/New_York`; outputs remain beneath the caller-supplied exact `.codex/state` root.
- Backwards compatibility strategy: v1 rejects unknown versions; future versions use new directories and explicit migration readers rather than silent coercion.

### Documentation

- Feature docs to update: FEATURE-03 and FEATURE-04 should link this ADR and record regression evidence.
- Testing docs to update: retain the schema/brief fixture matrices and commands as the authoritative local persistence checks.
- Architecture docs to update: no new storage service is introduced; this ADR resolves the JSONL policy already anticipated by the design and plan.
- `docs/Architecture/Overview.md` updates: not applicable; the repository has no such file.
- Notes for `AGENTS.md`: none; current local-state containment and evidence rules remain valid.

---

## Verification

### Objectives

- Prove valid v1 records commit, restart, replay, sort, correlate, expire, and render deterministically.
- Prove malformed, unsupported, sensitive, overbroad, path-escaping, or corrupt input cannot replace prior valid state or brief output.
- Prove one-sided or similarity-only correlation remains unlinked.
- Prove Markdown displays partial/failed coverage and hostile text as inert escaped content.
- Prove future schema input is rejected until an explicit side-by-side migration is approved.

### Test environment

- Environment: local Windows PowerShell with isolated temporary roots whose final path is `.codex/state`.
- Data and reset strategy: skill-local synthetic fixtures copied beneath temporary state roots; tests remove only their resolved temporary directories.
- External dependencies: none. These tests must not call Gmail, Calendar, network, or scheduling tools.

### Test commands

- build: not applicable; deterministic PowerShell helpers are invoked directly.
- test: `& ./.codex/skills/email-manager/local-correlated-state/scripts/Test-LocalCorrelatedState.ps1`
- test: `& ./.codex/skills/email-manager/markdown-daily-brief/scripts/Test-MarkdownDailyBrief.ps1`
- format: validate JSONL/JSON parsing and inspect Markdown/PowerShell syntax; no formatter is currently mandated.
- coverage: not applicable as a numeric threshold; the named fixture suites cover positive, negative, privacy, replay, migration-boundary, and traversal cases.

### New or changed tests

| ID | Scenario | Level (Unit / Int / API / UI) | Expected result | Notes / Data |
| --- | --- | --- | --- | --- |
| ADR003-TST-001 | Valid commit, restart, and repeated input | Integration | One deterministic logical record per stable key | `valid-mixed-v1.jsonl` |
| ADR003-TST-002 | Weak or one-sided correlation evidence | Integration | Records remain unlinked and uncertain | `weak-correlation-v1.jsonl` |
| ADR003-TST-003 | Sensitive, malformed, unsupported, or traversing input | Security | Rejected with safe code; prior state/output preserved | Negative fixtures |
| ADR003-TST-004 | Records cross the 30-day boundary | Integration | Expired records removed using explicit retention reference | Fixed clock |
| ADR003-TST-005 | Hostile/partial state rendered twice | Integration | Escaped warnings and byte-equivalent contained Markdown | Hostile/partial fixtures |
| ADR003-TST-006 | Future schema migration fails validation | Integration | v1 remains selected and unchanged | Side-by-side temporary target |

### Regression and analysis

- Regression suites to run: both skill-local PowerShell suites and FEATURE-03/FEATURE-04 scenario matrices.
- Static analysis: PowerShell parsing, closed-schema inspection, path-containment review, fixture parsing, Markdown link/render review.
- Monitoring during rollout: safe commit counts, deduplicated/expired/correlated counts, warning/error codes, replacement result, and contained relative paths only.

---

## Rollout and migration

- Migration steps: schema v1 is the initial accepted format. A future schema change must define a versioned reader/writer, transform v1 into a new `correlated/vN/` temporary target, validate all transformed records and renderer compatibility, then atomically select the new version without modifying v1.
- Backwards compatibility: retain the v1 file and v1-capable helper until the new version's release gate and rollback test pass. Unknown versions are rejected rather than silently downgraded.
- Rollback: reselect the untouched v1 reader/path and preserve the last complete brief. If v1 was never valid, stop with visible failed status; do not reconstruct from live connectors without separate authorization.

---

## References

- [Design](../01-DESIGN/DESIGN.md)
- [PLAN-01](../03-PLAN/PLAN-01-PHASE1-read-only-briefing.md)
- [State schema v1](../../.codex/skills/email-manager/local-correlated-state/references/state-schema-v1.md)
- [Markdown brief contract v1](../../.codex/skills/email-manager/markdown-daily-brief/references/brief-contract-v1.md)
- [ADR-001](ADR-001-codex-native-project-runtime.md)
- [ADR-002](ADR-002-installed-read-only-connectors.md)

---

## Filing checklist

- [x] File saved under `.swe/02-ADR/ADR-003-schema-v1-local-state-and-markdown.md`.
- [x] Status reflects the accepted PLAN-01 decision.
- [x] Links to related features, tests, and ADRs are filled in.
- [x] Diagram section contains a Mermaid diagram.
- [x] No design boundary changed; the existing local JSONL/Markdown boundary is made explicit.
