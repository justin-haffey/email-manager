---
name: local-correlated-state
description: Validate, minimize, deduplicate, conservatively correlate, retain, and atomically persist Phase 1 email/calendar JSONL state. Use when normalized Gmail and Calendar records must be committed beneath a caller-supplied .codex/state root. Do not use for connector reads, raw mailbox exports, secrets, external actions, or nonlocal databases.
---

# Local Correlated State

Create replay-safe local Phase 1 state from already-normalized synthetic or connector-produced records. This skill performs no Gmail, Calendar, network, or scheduling action.

## Core Contract

- Accept only schema v1 envelopes and the minimized fields documented in `references/state-schema-v1.md`.
- Deduplicate by `record_type + source + source_id`; the newest `observed_at` wins, with canonical JSON as the deterministic tie-breaker.
- Correlate a thread and event only when each explicitly names the other. Similar titles, companies, participants, or times are never enough.
- Reject malformed, unsupported, sensitive, overbroad, or path-escaping input before replacing valid state.
- Enforce retention using `observed_at`; the default is 30 days and callers may select 1-365 days.
- Persist only `correlated/v1/records.jsonl` beneath the supplied `.codex/state` root, using an atomic same-directory replacement.

## Workflow

1. Read `references/state-schema-v1.md` before preparing records or interpreting a rejection. For Gmail/Calendar intake output, also read `references/intake-adapter-v1.md` and run `scripts/Convert-IntakeToStateCandidate.ps1`; do not hand-map records.
2. Use a caller-owned temporary candidate file outside `.codex/state`. Keep it only long enough to invoke the helper.
3. Run the helper inside a `try`/`finally` cleanup boundary:

   ```powershell
   $candidatePath = "<caller-owned-temp>/normalized-run.jsonl"
   try {
     & "<skill-root>/scripts/Commit-CorrelatedState.ps1" `
       -StateRoot "<repo>/.codex/state" `
       -InputPath $candidatePath
   } finally {
     Remove-Item -LiteralPath $candidatePath -Force -ErrorAction SilentlyContinue
   }
   ```

4. Confirm the candidate no longer exists, then inspect the safe JSON result. On rejection, correct the reported line/code in a new temporary candidate; never copy raw rejected content into logs, chat, or durable state.
5. Use `correlated/v1/records.jsonl` as the input to `$markdown-daily-brief`.

For repeatable tests or historical replays, pass `-RetentionReferenceUtc` explicitly. Production callers may omit it to use the current UTC clock.

## Resource Routing

- Read `references/state-schema-v1.md` for the authoritative v1 record, correlation, retention, and error contracts.
- Read `references/intake-adapter-v1.md` and run `scripts/Convert-IntakeToStateCandidate.ps1` whenever FEATURE-01/02 normalized output must become a state candidate.
- Use `fixtures/*.jsonl` only as synthetic examples and test inputs; copy them to a caller-owned temporary path outside the test `.codex/state` root and delete the copy in `finally`.
- Run `scripts/Test-LocalCorrelatedState.ps1` after changing the helper, schema, fixtures, or skill instructions.

## Safety and Permissions

- Do not call connectors, send messages, mutate calendars, register schedules, or access external systems.
- Do not persist raw bodies, HTML bodies, attachments, tokens, passwords, API keys, identity-document fields, or SSN-like values.
- Do not accept a state root unless its normalized final path is exactly `.codex/state`.
- Reject candidate input contained anywhere beneath the durable state root before opening it. Accept only an existing caller-owned file outside the root.
- The caller must delete the candidate in `finally`, whether commit succeeds or fails.
- Do not retry rejected or side-effecting work unchanged. Fix the record/path, then invoke once more.

## Validation

Run:

```powershell
& "<skill-root>/scripts/Test-LocalCorrelatedState.ps1"
```

The suite must pass positive commit/restart, replay, reason-coded explicit correlation, required-field validation, weak correlation, privacy, deterministic ordering, atomic fault recovery, malformed input/state, future-schema migration/rollback guidance, retention, and traversal scenarios. Use `-FaultInjection before_replace` only inside isolated tests.

## Output

Report the committed relative path, input/stored/deduplicated/expired/correlated counts, retention days, and safe warning/error codes. Never echo record content.
