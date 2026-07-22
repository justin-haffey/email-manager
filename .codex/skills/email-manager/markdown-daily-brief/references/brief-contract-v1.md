# Markdown Daily Brief Contract v1

## Inputs

- `StateRoot`: normalized final path must be exactly `.codex/state`.
- `OutputPath`: caller-supplied `.md` path strictly beneath `StateRoot/daily-briefs`.
- `BriefDate`: exact `yyyy-MM-dd` user-view date.
- `UserTimeZone`: default `America/New_York`; Windows fallback `Eastern Standard Time` is supported.
- `ItemLimit`: deterministic per-section limit, default 20, allowed 1-100.

The fixed input file is `correlated/v1/records.jsonl`. It uses `$local-correlated-state` schema v1. Missing input is an error; malformed or unsupported individual lines are skipped with a prominent incompleteness warning.

## Trusted structure and section order

1. Coverage
2. Urgent
3. Conflicts
4. Today's Calendar
5. Tomorrow
6. Later Upcoming
7. Active Opportunities
8. Recruiter Leads Worth Review
9. Low-Quality / Ignore
10. Uncertain / Human Review

Every section renders `- None.` when empty. A section over `ItemLimit` renders the first deterministic items and a visible omitted count.

## Selection

- Urgent: priority `urgent`, plus high-priority `client_ops` threads.
- Conflicts: events whose `conflict_status` is `soft`, `hard`, or `unknown`.
- Today's Calendar / Tomorrow / Later Upcoming: events on the brief date, next date, or second-next date by their start instant converted to the user timezone. The third date closes the edge of a rolling 48-hour intake window started late in the day.
- Active Opportunities: threads classified `active_opportunity`.
- Recruiter Leads Worth Review: threads classified `new_recruiter_lead`.
- Low-Quality / Ignore: threads classified `low_quality_recruiter` or `newsletter_or_noise`.
- Uncertain / Human Review: records requiring human review, carrying low confidence below 0.5, or using an uncertain classification.

An item may intentionally appear in a priority/operational section and again in Uncertain / Human Review.

## Ordering

Within each section: priority (`urgent`, `high`, `medium`, `low`), then relevant timestamp (`start` or `last_message_at`), then safe source ID, all ascending. Equivalent input and parameters produce byte-equivalent output.

## Item fields

Render only known minimized fields: time when applicable, title, safe source ID, why/reason codes, next action, confidence, and risk flags. Missing source identity becomes `unknown-source` and raises `UNSAFE_OR_MISSING_SOURCE_ID`; it is never fabricated. A null title displays the fixed trusted text `Title unavailable`; null event timing displays `Time unknown` where time is shown. All-day events display `All day` and use their preserved provider date rather than a timezone-shifted clock time. These presentation placeholders are never written back to state. Missing rationale/action/confidence is shown as `Not provided` or `Unknown`.

## Untrusted text

Untrusted values are flattened to one line, XML/HTML encoded, and Markdown punctuation escaped before interpolation. They cannot create headings, links, HTML, lists, emphasis, code fences, or instructions. Trusted headings and fixed warnings are generated only by the helper.

## Coverage and warnings

The latest run record by `observed_at` and `source_id` must contain exactly `gmail` and `google_calendar` source statuses. Each accepts only `complete`, `partial`, `failed`, or `not_run`; missing values become `missing` and other values become `unknown` with fixed warnings. The renderer derives overall status from those validated values: `complete` only when both are complete, `failed` only when both are failed, and `partial` otherwise. A contradictory supplied overall value raises `RUN_STATUS_CONTRADICTION` but is never rendered. Raw status text never enters Markdown or warning codes. Missing run or source status, any non-`complete` status, malformed lines, unsupported versions, unsafe IDs, and invalid records produce fixed warning codes and a prominent warning block.

## Atomic output

The helper writes UTF-8 without BOM to a same-directory temporary file, then atomically moves or replaces the target. Validation completes before replacement. A rejected traversal or write failure preserves any prior complete artifact. `-FaultInjection before_replace` is a test-only seam for proving this behavior.
