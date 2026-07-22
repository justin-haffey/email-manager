# Intake-to-State Adapter Contract v1

`scripts/Convert-IntakeToStateCandidate.ps1` converts already-normalized Phase 1 intake output into a minimized state-schema-v1 JSONL candidate. It performs no connector calls and writes outside durable state only.

## Invocation

```powershell
& "<skill-root>/scripts/Convert-IntakeToStateCandidate.ps1" `
  -StateRoot "<repo>/.codex/state" `
  -InputPath "<caller-temp>/intake-handoff.json" `
  -OutputPath "<caller-temp>/state-candidate.jsonl"
```

Both input and output must be caller-owned temporary files outside `.codex/state`. Delete both in `finally` after committing the candidate with `Commit-CorrelatedState.ps1`.

## Handoff object

The JSON object uses `schema_version: intake-handoff-v1`, `run_id`, `observed_at`, and `gmail` / `google_calendar` objects. Each source contains `status`, optional stable-code `warnings`, and `threads` or `events` arrays.

- Gmail maps `thread_id` to the stable state source ID, `subject` directly to nullable `title`, `last_message_at`, classification, intake-supplied priority, thread status, reasons to `reason_codes`, risks to `risk_flags`, and review state.
- Calendar maps provider identity, nullable title/start/end/timezone, classification, intake-supplied priority, conflict/review state, reasons, risks, response/sensitivity/review status, cancellation, and all-day semantics. Resolved `instance_key` is preserved in data and deterministically hashed for a safe envelope ID; incomplete events use the stable `calendar_id:event_id` pair.
- Provider calendar and event identifiers may be up to 1024 characters. The adapter preserves them in event data while hashing a resolved instance key into the schema's 128-character envelope identifier.
- Timed RFC-3339 values preserve their original text and resolved instant. All-day `yyyy-MM-dd` boundaries are resolved at midnight using the supplied provider zone; supported cross-platform mappings include New York, Chicago, Denver, Los Angeles, and UTC. Malformed text, a missing boundary, or `end <= start` on an uncertain event makes both resolved instants null so it cannot enter calendar-day selection; safe originals may remain only when parseable, and reason/risk evidence remains authoritative.
- A resolved timed event may preserve `timezone: null` when the connector supplies explicit numeric offsets but no named provider zone. All-day events still require a provider timezone.
- Priority is required from intake and is never inferred by the adapter.
- Overall run status is derived from the two source statuses using the state v1 rule.

Raw bodies, descriptions, attachments, tokens, secrets, identity-document fields, bearer/token-like strings, credential assignments, and SSN-shaped values are rejected before candidate replacement. The adapter never creates placeholder titles, times, timezones, identities, reasons, or priorities.

An event may contain null title/start/end/timezone only as `unknown_or_needs_review` with `conflict_status: unknown` and human review true. Other nullable combinations fail as `INCONSISTENT_NULLABLE_EVENT` before candidate replacement.
