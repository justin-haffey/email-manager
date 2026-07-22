# Phase 1 Calendar Policy

- Read only the configured upcoming window; default to 48 hours.
- Preserve source timezone and offset; render the user view in `America/New_York`.
- Positive-duration overlap is a hard conflict. Boundary adjacency is not a conflict.
- Missing, invalid, ambiguous, all-day, recurrence, or timezone data must remain explicit and route to human review when safe conflict semantics cannot be proven.
- Do not accept, decline, tentatively respond, create, update, delete, reschedule, or notify attendees.
- Do not infer availability, organizer trust, or user intent.

