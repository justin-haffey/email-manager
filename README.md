# Email Manager

Email Manager is a local, Codex-operated workflow for reviewing a bounded Gmail and Google Calendar view and producing a private daily operating brief. The implemented Phase 1 workflow is deliberately read-only: it classifies and minimizes recent email and upcoming calendar data, correlates only explicit links between them, and writes local JSONL state and Markdown under `.codex/state/`.

It is a Codex customization project, not a conventional application service. Its working runtime lives primarily in `.codex/`.

## What is available now

Phase 1 is complete for a manually started, read-only briefing run:

- Gmail intake classifies bounded threads into client/operations, opportunities, recruiter leads, low-quality recruiter mail, noise, calendar-related items, and human-review cases.
- Calendar intake reads bounded upcoming events, preserves source time zones and offsets, and identifies positive-duration conflicts without changing events.
- Local state validates, minimizes, deduplicates, and conservatively correlates only records that explicitly identify each other.
- The daily brief renders deterministic, Markdown-safe sections for coverage, urgent work, conflicts, calendar, opportunities, recruiter review, noise, and uncertainty.

The system does not send or draft email, alter Gmail labels, open attachments or links, accept/decline or edit calendar events, register schedules, or make external deliveries. Those capabilities remain planned and require separate acceptance and explicit authorization.

## How it works

```text
Bounded Gmail reads ──┐
                      ├─> normalized, minimized records ─> correlated JSONL ─> local Markdown brief
Bounded Calendar reads┘                                      .codex/state/       .codex/state/daily-briefs/
```

The project-specific runtime is organized as follows:

| Path | Responsibility |
| --- | --- |
| [`.codex/skills/email-manager/`](.codex/skills/email-manager/) | Read-only Gmail and Calendar intake, local correlated state, and daily-brief contracts and PowerShell helpers. |
| [`.codex/agents/email-manager/`](.codex/agents/email-manager/) | Supervisor and specialist roles for email/calendar coordination, recruiter triage, client/operations monitoring, and briefing. |
| [`.codex/kb/`](.codex/kb/) | Checked-in policy inputs such as target roles, recruiter red flags, trusted companies, and calendar policy. |
| [`.codex/scripts/`](.codex/scripts/) | The manual Phase 1 runner and aggregate verification script. |
| [`.codex/state/`](.codex/state/) | Ignored, contained local state and generated briefs. |
| [`.swe/`](.swe/) | Reviewable design, ADR, plan, and feature evidence. |

## Prerequisites

- Windows PowerShell.
- Codex CLI available on `PATH` and a signed-in Codex host with the Gmail and Google Calendar connectors available and authorized for the intended account.
- An explicit Gmail account, one to ten approved Calendar IDs, and a fixed RFC 3339 run timestamp.

No separate application build or deployment is required.

## Run a read-only brief

From the repository root, start a manual run with explicit source scope and bounds:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .codex/scripts/Invoke-Phase1ReadOnlyBrief.ps1 `
  -GmailAccount <account@example.com> `
  -CalendarIds <calendar-id> `
  -RunClock <2026-07-25T09:00:00-04:00> `
  -ConfirmReadOnly
```

The runner requires `-ConfirmReadOnly`, limits Gmail lookback and Calendar lookahead to 168 hours, limits pages to five, items to 100, retries to one, and writes durable results only under `.codex/state/`. Use only calendar IDs you have explicitly approved; do not treat a Google Tasks list as a Calendar ID.

## Verify the customization

Run the aggregate local suite after changing the Phase 1 customization:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .codex/scripts/Test-Phase1Customizations.ps1
```

This parses the project configuration and runner, checks the exact read-only tool allowlists and agent bindings, and executes the Gmail, Calendar, local-state, and daily-brief fixture suites. The Phase 1 release evidence records 119 structural checks plus Gmail 15/15, Calendar 17/17, state 18/18, and brief 15/15 fixture checks.

## Safety boundaries

- Connector access is fail-closed: each intake skill exposes an exact read allowlist and rejects non-allowlisted or mutation intent before a connector call.
- Reads are bounded by a caller-supplied account/calendar scope, fixed clock, lookback/lookahead window, pages, items, and retry count. Partial or failed sources are shown as such rather than represented as complete.
- State uses a minimized schema: no raw message bodies, HTML, attachments, credentials, access codes, or identity-document data are persisted.
- Briefs escape untrusted source text, use fixed trusted headings, and atomically replace only contained Markdown files beneath `.codex/state/daily-briefs/`.
- Live connector access is manual and separately authorized per run. No unattended schedules or provider mutations are part of Phase 1.

## Roadmap and governance

The implemented Phase 1 scope is documented in [PLAN-01](.swe/03-PLAN/PLAN-01-PHASE1-read-only-briefing.md) and its completed features for Gmail intake, Calendar intake, local correlated state, and Markdown briefing. The project design and accepted runtime, connector, and local-state decisions are in [`.swe/01-DESIGN/`](.swe/01-DESIGN/) and [`.swe/02-ADR/`](.swe/02-ADR/).

Later reminder delivery, drafting, scheduling, calendar automation, and feedback-learning work are recorded as planned phases and features. They are not enabled by this README or by the Phase 1 runner; implementation requires the applicable reviewed artifacts and explicit authorization.

## Contributing

Read [`.codex/AGENTS.md`](.codex/AGENTS.md) before changing the customization. It defines the durable `.swe/` lifecycle, evidence expectations, state-path boundary, and the command used to validate Phase 1.
