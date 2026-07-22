# Local Correlated State Schema v1

## Envelope

Every UTF-8 JSONL line is one object:

```json
{
  "schema_version": "1",
  "record_type": "thread",
  "source": "gmail",
  "source_id": "thread-001",
  "observed_at": "2026-07-21T12:00:00Z",
  "data": {}
}
```

`source_id` is a provider-stable identifier using 1-128 characters from `A-Z a-z 0-9 . _ : @ -`. The logical key is `record_type|source|source_id`.

Supported type/source pairs:

| record_type | source |
| --- | --- |
| `thread` | `gmail` |
| `event` | `google_calendar` |
| `run` | `coordinator` |
| `decision` | `local` |

Unknown envelope or data fields are rejected. Timestamps must be ISO-8601 values with an offset.

## Minimized data fields

### `thread`

Required: `title`, `last_message_at`, `classification`, `priority`, `human_review_required`. `title` must be present but may be `null`; no placeholder is stored.

Optional: `status`, `review_status`, stable `message_ids`, `company`, `role_title`, `why`, `next_action`, `confidence`, `reason_codes`, `risk_flags`, `explicit_event_ids`.

Classifications: `client_ops`, `active_opportunity`, `new_recruiter_lead`, `low_quality_recruiter`, `newsletter_or_noise`, `calendar_related`, `needs_human_review`.

### `event`

Required: `title`, `start`, `end`, `timezone`, `classification`, `priority`, `conflict_status`, `human_review_required`. The four display/time fields must be present. Unknown events may keep them `null` only when classification is `unknown_or_needs_review`, conflict is `unknown`, and human review is true. Known timed events require a non-null title, parseable offset-bearing start/end, and `end > start`; `timezone` may remain `null` when the provider supplies offsets but no named zone. Known all-day events require a provider timezone. The state never inserts placeholder source facts.

Optional: `why`, `next_action`, `confidence`, `reason_codes`, `risk_flags`, `explicit_thread_ids`, `conflict_with`, `calendar_id`, `event_id`, `instance_key`, `response_status`, `sensitivity`, `review_status`, `cancelled`, `is_all_day`, and validated `start_original` / `end_original`. All-day date boundaries are resolved with the provider timezone; malformed non-null source time text on an uncertain event maps to null resolved/original fields and remains evidenced by safe reason/risk codes.

Classifications: `interview`, `client_meeting`, `sales_or_business_development`, `internal_work_block`, `deadline`, `billing_or_account_event`, `tentative_hold`, `unknown_or_needs_review`.

Conflict status: `none`, `soft`, `hard`, `unknown`.

### `run`

Required: `status`, `sources`.

Optional: `started_at`, `completed_at`, `warnings`.

`sources` must contain exactly `gmail` and `google_calendar`, each set to `complete`, `partial`, `failed`, or `not_run`. Overall status is derived: `complete` only when both are complete, `failed` only when both are failed, and `partial` otherwise. A supplied `status` that contradicts the derived value is rejected as `RUN_STATUS_CONTRADICTION`; the stored value is always derived.

### `decision`

Required: `decision_type`, `reason_code`, `subject_source_id`.

Optional: `target_source_id`, `confidence`, `risk_flags`.

Decision records carry safe codes, not free-form message content.

## Correlation rule

A thread-event link is created only when both are true:

1. the thread's `explicit_event_ids` contains the event `source_id`; and
2. the event's `explicit_thread_ids` contains the thread `source_id`.

The stored helper-derived fields `related_event_ids`, `related_thread_ids`, and `correlation_evidence` are rebuilt on every commit. Each evidence entry names the related stable source ID and reason code `RECIPROCAL_EXPLICIT_SOURCE_REFERENCE`. One-sided references and inferred similarity remain unlinked.

## Merge and retention

- A replay merges on the logical key.
- Higher `observed_at` wins. Equal timestamps use the lexically larger canonical JSON value, making input order irrelevant.
- Output records are sorted by logical key and serialized with fixed property order.
- Records older than `RetentionReferenceUtc - RetentionDays` are removed. The default is 30 days; allowed values are 1-365.
- This retention value is a Phase 1 local default pending broader repository governance. Callers must explicitly change it when policy changes.

## Privacy boundary

Forbidden field names include bodies, HTML bodies, attachments, tokens, secrets, passwords, API keys, SSNs, driver's-license fields, visa-document fields, and identity-document fields. Bearer/token-like strings and SSN-shaped values are rejected anywhere in the record. Diagnostics contain only line numbers and stable reason codes.

## Paths and atomicity

- The caller supplies a root whose normalized final two segments are `.codex/state`.
- The candidate input file must be caller-owned and outside that root. A contained candidate is rejected before it is opened.
- The caller must remove the temporary candidate in `finally` after success or rejection; candidate data never becomes a durable inbox/staging file.
- The only durable target is `correlated/v1/records.jsonl` beneath that root.
- The helper writes a same-directory temporary file and atomically moves or replaces the target. Invalid input or invalid existing state is rejected before replacement.
- `-FaultInjection before_replace` is a test-only seam that fails after the temporary write but before replacement; cleanup and a replay without the seam must preserve/recover the prior state.

## Stable error codes

`MALFORMED_JSON`, `UNSUPPORTED_SCHEMA`, `INVALID_ENVELOPE`, `UNKNOWN_FIELD`, `INVALID_SOURCE_ID`, `INVALID_TIMESTAMP`, `INVALID_TYPE_SOURCE`, `INVALID_DATA`, `RUN_STATUS_CONTRADICTION`, `PROHIBITED_FIELD`, `PROHIBITED_VALUE`, `INPUT_INSIDE_STATE_ROOT`, `INVALID_STATE_ROOT`, `EXISTING_STATE_INVALID`, and test-only `FAULT_INJECTED_BEFORE_REPLACE`. Unsupported versions also return `MIGRATE_OR_ROLL_BACK` with migration/restore guidance.
