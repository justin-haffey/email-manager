# Collaborative AI/Human Email and Calendar Management System

Version: 2026-07-22
Owner: Ghostworx.ai
Runtime target: Local Codex / VS Code integrated workflow
Primary mailbox context: Gmail
Reminder delivery target: justinhaffey5@gmail.com

## 1. Purpose

Design a local Codex-operated system that helps manage high-volume recruiter email, client/business email, calendar events, reminders, summaries, and important follow-ups while keeping the human in control of sensitive actions.

The system should reduce noise, protect the user's resume and personal information, surface important events, draft useful responses, and maintain an accurate daily operating picture across email and calendar.

## 2. Observed Mailbox Patterns

Recent Gmail analysis showed two distinct streams that should be managed separately.

### 2.1 Recruiter Firehose

The inbox contains a high-volume recruiter stream, including:

- Dice relay addresses.
- Mass-mail language.
- Duplicate vendor outreach.
- Visa/status filters.
- "Share updated resume" requests.
- "DL and Visa needed" or similar sensitive-document asks.
- Roles that often mismatch the user's target profile, seniority, or location.

This stream needs aggressive filtering before the user spends attention on it.

### 2.2 Real Opportunity Threads

Some threads are materially different and should be protected from noise:

- Named recruiters with direct domains.
- Prior calls or actual back-and-forth conversation.
- Concrete job descriptions.
- Interview-process movement.
- Follow-up state that matters.
- Examples observed: A&M/Jobvite, AGM Tech Solutions, Temporal, Cyclotron.

These threads need continuity, response drafting, calendar awareness, and follow-up tracking.

### 2.3 Client and Business Operations

Important non-recruiting mail is also present, such as:

- Client/account issues.
- Billing notices.
- Operational requests.
- Business documents.
- Messages requiring phone calls or immediate attention.

This stream needs a separate client/ops monitor so it is not buried under recruiting noise.

## 3. Design Goals

- Separate recruiter intake from active opportunities and client operations.
- Score recruiters and roles before exposing them as actionable.
- Protect resume, phone number, address, identity documents, and work authorization details.
- Draft replies without automatically sending them.
- Detect calendar invitations, interviews, client meetings, deadlines, and important reminders.
- Auto-accept only low-risk calendar events that match strict rules.
- Send bounded daily and weekly summary emails, plus urgent and event-prep reminders, to `justinhaffey5@gmail.com` only through a separately accepted delivery capability.
- Maintain local auditable state so Codex can explain why an item was classified, accepted, deferred, or escalated.
- Run locally under Codex with explicit permission boundaries.

## 4. Non-Goals

- Fully autonomous email sending.
- Fully autonomous resume submission.
- Fully autonomous calendar decline/cancel actions.
- Clicking recruiter links without review.
- Replacing the user's judgment on high-stakes opportunities.
- Acting as a CRM, ATS, or accounting system in the first version.

## 5. Recommended Local Architecture

```text
.codex/
  AGENTS.md
  skills/
    gmail-intake/SKILL.md
    calendar-intake/SKILL.md
    recruiter-fit-scoring/SKILL.md
    email-draft-response/SKILL.md
    reminder-generation/SKILL.md
    client-ops-monitor/SKILL.md
  agents/
    email-calendar-supervisor.toml
    recruiter-triage-agent.toml
    recruiter-response-agent.toml
    client-response-agent.toml
    calendar-coordinator-agent.toml
    followup-monitor-agent.toml
    daily-briefing-agent.toml
  kb/
    user-profile.md
    resume-facts.md
    target-roles.md
    recruiter-red-flags.md
    trusted-companies.md
    reply-style-guide.md
    client-communication-guide.md
    calendar-policy.md
    reminder-policy.md
  state/
    threads.jsonl
    events.jsonl
    contacts.jsonl
    decisions.jsonl
    reminders.jsonl
    daily-briefs/
```

## 6. Core Components

### 6.1 Email Intake

Pulls recent Gmail messages on a schedule and normalizes them into local records.

Default scope:

- Inbox messages from the last 24 hours.
- Unread messages.
- Important/starred messages.
- Threads with recent sent replies.
- Active opportunity labels, if configured later.

Output classification:

- `client_ops`
- `active_opportunity`
- `new_recruiter_lead`
- `low_quality_recruiter`
- `newsletter_or_noise`
- `calendar_related`
- `needs_human_review`

### 6.2 Recruiter Trust and Fit Scorer

Scores every new job lead on two independent axes.

`trust_score` signals:

- Direct U.S. company domain.
- Identifiable recruiter name and company.
- Clear company website and contact information.
- Named end client or credible client description.
- Prior successful interaction.
- Message is specific to the user's background.
- No early demand for sensitive documents.
- No suspicious urgency or mass-mail phrasing.

`fit_score` signals:

- AI architecture.
- Agentic AI.
- Platform engineering.
- Microsoft/Azure/OpenAI.
- Codex-like developer tooling or AI engineering work.
- Senior, staff, principal, architect, or lead level.
- Remote or acceptable location.
- Contract/full-time terms acceptable.
- Rate and work authorization compatible.

Example output:

```json
{
  "thread_id": "gmail-thread-id",
  "classification": "new_recruiter_lead",
  "trust_score": 62,
  "fit_score": 84,
  "decision": "draft_screening_reply",
  "reasons": [
    "Role is AI architecture aligned",
    "Recruiter has direct company domain",
    "End client not yet confirmed"
  ],
  "risks": [
    "Needs rate range and employment type before resume submission"
  ]
}
```

### 6.3 Client/Ops Monitor

Separately detects high-value operational messages.

Priority signals:

- Payment or invoice warnings.
- Account access or deprovisioning risk.
- Client asks for a call.
- Contract, SOW, proposal, or scope references.
- Messages from known clients or business contacts.
- Legal, billing, payroll, or compliance language.

Client/ops messages bypass recruiter scoring and go directly to human review unless the action is purely informational.

### 6.4 Calendar Intake

Reads calendar invitations and upcoming events. It should correlate event invites with email threads where possible.

Event classifications:

- `interview`
- `client_meeting`
- `sales_or_business_development`
- `internal_work_block`
- `deadline`
- `billing_or_account_event`
- `tentative_hold`
- `unknown_or_needs_review`

Extracted fields:

- Organizer.
- Attendees.
- Title.
- Date/time/timezone.
- Meeting link.
- Location.
- Related email thread.
- Role/client/company if available.
- Required prep.
- User response status.
- Conflict status.
- Sensitivity level.

### 6.5 Reminder Engine

Creates reminders from both email and calendar.

Reminder types:

- `reply_due`
- `follow_up_due`
- `meeting_prep`
- `calendar_conflict`
- `client_ops_urgent`
- `interview_confirmation`
- `resume_needed`
- `rate_needed`
- `waiting_on_external_party`

Reminder delivery:

- Email reminder to `justinhaffey5@gmail.com`.
- Optional local Markdown daily brief.
- Optional local JSONL state for future review.

Recommended reminder cadence:

- Daily morning briefing.
- Midday urgent-only check.
- End-of-day follow-up review.
- Event-specific reminders at 24 hours, 2 hours, and 30 minutes before important meetings.

### 6.6 Summary Generator

Produces concise summaries in three layers.

Daily summary:

- Top important emails.
- Active opportunities.
- Client/ops items.
- Calendar events today and tomorrow.
- Reminders due today.
- Drafts awaiting approval.

Thread summary:

- Latest status.
- Who owes whom.
- Last user action.
- Suggested next action.
- Related calendar items.
- Risks or missing facts.

Weekly summary:

- Active opportunities by stage.
- Recruiters worth continuing.
- Recruiters/vendors to ignore or label down.
- Client obligations.
- Missed follow-ups.
- Upcoming calendar load.

### 6.7 Summary Coverage and Delivery Boundary

The three summary layers have separate contracts and verification boundaries:

| Summary | Purpose | Planned coverage | Delivery boundary |
| --- | --- | --- | --- |
| Daily summary | Prioritized operating picture for the current day. | PLAN-02 FEATURE-13; Phase 3 may add a minimized approval-queue rollup through FEATURE-15. | Exact self-mailbox only through the Phase 2 delivery contract; no delivery from Phase 3. |
| Weekly summary | Trend and follow-up review for the preceding calendar week. | PLAN-02 FEATURE-14. | Exact self-mailbox only through the Phase 2 delivery contract. |
| Thread summary | Evidence-grounded context for one email/event thread. | Used as local context by Phase 3 draft and Calendar-clarification features. | Local-only; it is not a standalone outbound email in the current roadmap. |

Every delivered summary must show its coverage window and source status. Missing, partial, or stale state is a visible condition, not an empty section or an inferred absence. The daily summary may show a bounded approval-queue status only from the local FEATURE-15 projection; it must not expose raw drafts, recipients, or sensitive content.

## 7. Agent Roles

### 7.1 Email/Calendar Supervisor

Owns the end-to-end run.

Responsibilities:

- Call specialist agents.
- Merge email and calendar context.
- Avoid duplicate reminders.
- Enforce safety policies.
- Produce final daily brief.
- Decide what requires human review.

### 7.2 Recruiter Triage Agent

Responsibilities:

- Classify recruiter leads.
- Score trust and fit.
- Identify red flags.
- Recommend ignore, archive-label, draft reply, or escalate.
- Never submit resume or sensitive details.

### 7.3 Recruiter Response Agent

Responsibilities:

- Draft concise recruiter replies.
- Ask for end client, rate range, employment type, location, interview process, and work authorization requirements when missing.
- Match the user's observed style: warm, direct, low fluff.
- Avoid oversharing.

### 7.4 Client Response Agent

Responsibilities:

- Draft client/business replies.
- Preserve relationship tone.
- Avoid committing to deliverables, dates, rates, or legal terms unless explicitly supported by the thread or KB.
- Escalate billing, legal, access, or urgent operational risk.

### 7.5 Calendar Coordinator Agent

Responsibilities:

- Detect calendar invites and event changes.
- Decide whether an event can be auto-accepted under policy.
- Generate prep reminders.
- Detect conflicts and missing meeting links.
- Correlate interviews and client meetings with email threads.

### 7.6 Follow-Up Monitor Agent

Responsibilities:

- Find unanswered inbound requests.
- Find sent replies where the user is waiting.
- Create follow-up reminders.
- Suggest polite check-ins.
- Avoid nagging when the last external reply says they will follow up later.

### 7.7 Daily Briefing Agent

Responsibilities:

- Assemble the daily summary batch from minimized local state, reminder state, and an optional safe approval-queue projection.
- Include important events and reminders.
- Keep the brief short enough to read quickly.
- Put urgent items first.
- Never send directly; use the constrained Phase 2 delivery capability only after its acceptance gates are satisfied.

## 8. Calendar Auto-Accept Policy

Calendar actions must be conservative. Accepting an event changes external state and may imply commitment.

### 8.1 Auto-Accept Allowed

The system may auto-accept an event only when all conditions are true:

- The organizer is in `trusted-companies.md`, `contacts.jsonl`, or an active approved opportunity/client thread.
- The event title or body clearly matches an expected interview, client meeting, or scheduled follow-up.
- The event has a valid time, timezone, and meeting link or physical location.
- There is no calendar conflict.
- The event is within acceptable working hours unless the user has explicitly allowed otherwise.
- The attendee list does not contain suspicious or unrelated recipients.
- The invite does not request sensitive information in the event description.
- The related email thread indicates the user expected the invite.

Examples likely eligible:

- Jobvite/Greenhouse/Lever interview invite from an active interview process.
- Calendar invite from a known client after an agreed meeting time.
- Follow-up meeting from a named recruiter after the user shared availability.

### 8.2 Auto-Accept Not Allowed

The system must not auto-accept when:

- The organizer is unknown.
- The event is from a mass recruiter or low-trust vendor.
- The invite conflicts with another event.
- The invite requests identity documents, payment, personal details, or links to unknown portals.
- The meeting title is vague, such as "Quick Call" from an untrusted sender.
- The event is outside allowed hours.
- The event has missing or ambiguous timezone data.
- The user has not shown interest in the related opportunity.

### 8.3 Human Review Required

Human review is required for:

- Declining events.
- Proposing new times.
- Accepting conflicted events.
- Accepting recruiter calls from low-trust sources.
- Accepting anything involving legal, billing, client conflict, or contract terms.
- Accepting events that require preparation with missing materials.

## 9. Reminder Email Format

All reminder emails go only to `justinhaffey5@gmail.com` when the Phase 2 exact-recipient delivery capability is explicitly enabled and its acceptance gates have passed.

Subject pattern:

```text
[Codex Reminder] <priority> - <short description>
```

Example reminder:

```text
Subject: [Codex Reminder] High - A&M interview scheduling follow-up

Blake,

You are waiting on Gaby's scheduling invite for the A&M interview process.

Context:
- Lynn said Gaby would schedule via Jobvite.
- You followed up on July 15, 2026.
- No scheduling invite was found in the sampled thread.

Suggested next action:
Wait one more business day, then send a short check-in if no invite arrives.

Draft:
Hi Lynn,

Just checking back in to make sure I did not miss Gaby's scheduling invite.
Still very interested and happy to work around the team's availability.

Best,
Justin
```

## 10. Daily Summary Email Format

The daily-summary contract is distinct from generic reminder composition. A batch is identified by canonical recipient, America/New_York summary date, source-state fingerprint, and format version. It must:

- show the covered email/calendar windows and each source status;
- render fixed trusted sections in priority order with deterministic item limits;
- label unavailable Phase 3 approval-queue data rather than treating it as no pending drafts;
- omit raw bodies, attachments, credentials, identity data, and untrusted instructions; and
- stop before delivery when required source status, recipient authorization, or delivery reconciliation is unavailable.

Subject:

```text
[Codex Daily Brief] Email, Calendar, and Follow-Ups - YYYY-MM-DD
```

Body:

```markdown
# Daily Brief

## Urgent
- [Client/Ops] Microsoft billing warning: deprovisioning risk in 7 days. Status: user replied to John and planned a call.

## Today's Calendar
- 10:00 AM: Interview prep / meeting name. Prep needed: review role notes.

## Tomorrow
- 2:00 PM: Client call. Prep needed: contract/SOW notes.

## Active Opportunities
- A&M: waiting for scheduling invite from Gaby.
- AGM Tech Solutions: recruiter says manager feedback is delayed.

## Recruiter Leads Worth Review
- AI/ML Ops Engineer: good topical fit, but Dice relay and missing end-client verification. Suggested screening reply.

## Low-Quality / Ignore
- Mass-mail roles with poor fit, unclear client, unrelated location, or sensitive-document pressure.

## Drafts Awaiting Approval
- Screening reply to recruiter.
- Follow-up to active opportunity.
```

## 11. Drafting Rules

### 11.1 Recruiter Screening Reply

Use when the role might fit but trust is incomplete.

```text
Hi <name>,

Thanks for reaching out. The role may be relevant.

Before I share a resume, can you confirm:

- End client
- W2/1099/C2C status
- Rate range
- Remote/hybrid expectations
- Interview process
- Whether this is exclusive or direct-to-client

Best,
Justin
```

### 11.2 Recruiter Positive Reply

Use when trust and fit are both high.

```text
Hi <name>,

Thanks for reaching out. This looks aligned with my background in AI architecture, platform engineering, and agentic systems.

I am interested in learning more. Please send the full description, rate range, client details, and interview process.

Best,
Justin
```

### 11.3 Active Opportunity Follow-Up

Use when the user has already engaged and is waiting.

```text
Hi <name>,

Checking in to see if there has been any update on next steps.

Still interested and happy to provide anything else needed on my end.

Best,
Justin
```

### 11.4 Calendar Confirmation Reply

Use after an accepted expected event.

```text
Hi <name>,

Confirmed, thank you. Looking forward to the conversation.

Best,
Justin
```

## 12. Data Model

### 12.1 Thread Record

```json
{
  "thread_id": "string",
  "source": "gmail",
  "last_message_at": "2026-07-16T16:10:00-04:00",
  "classification": "active_opportunity",
  "participants": ["name@example.com"],
  "company": "string|null",
  "role_title": "string|null",
  "status": "waiting_on_external_party",
  "trust_score": 0,
  "fit_score": 0,
  "priority": "low|medium|high|urgent",
  "next_action": "string",
  "human_review_required": true,
  "related_event_ids": ["string"]
}
```

### 12.2 Calendar Event Record

```json
{
  "event_id": "string",
  "source": "google_calendar",
  "title": "string",
  "start": "2026-07-17T10:00:00-04:00",
  "end": "2026-07-17T10:30:00-04:00",
  "timezone": "America/New_York",
  "organizer": "name@example.com",
  "attendees": ["string"],
  "classification": "interview",
  "response_status": "needsAction|accepted|declined|tentative",
  "conflict_status": "none|soft|hard|unknown",
  "auto_accept_eligible": false,
  "human_review_required": true,
  "related_thread_id": "string|null",
  "prep_notes": ["string"]
}
```

### 12.3 Reminder Record

```json
{
  "reminder_id": "string",
  "created_at": "2026-07-16T16:10:00-04:00",
  "due_at": "2026-07-17T09:00:00-04:00",
  "delivery": "email",
  "to": "justinhaffey5@gmail.com",
  "priority": "low|medium|high|urgent",
  "kind": "meeting_prep",
  "subject": "string",
  "body": "string",
  "related_thread_id": "string|null",
  "related_event_id": "string|null",
  "sent": false
}
```

## 13. Safety and Permission Boundaries

The system may do automatically:

- Read configured Gmail and calendar data.
- Classify messages and events.
- Generate local summaries.
- Generate draft replies.
- Generate reminder emails.
- Send reminder emails only to `justinhaffey5@gmail.com`, if this is explicitly enabled in config.
- Auto-accept calendar events that satisfy the strict auto-accept policy.

The system must require human approval before:

- Sending replies to recruiters, clients, or external parties.
- Attaching or forwarding a resume.
- Sending phone number, address, identity documents, work authorization, DL, visa, or SSN.
- Declining calendar events.
- Rescheduling calendar events.
- Accepting conflicted calendar events.
- Opening unknown recruiter links.
- Applying destructive labels, deleting, archiving, or marking large groups as spam.

The system must never:

- Send sensitive documents to recruiters automatically.
- Claim a company is reputable without evidence.
- Invent client names, rates, dates, or commitments.
- Hide uncertainty in summaries.
- Continue retrying failed actions without a retry cap.

## 14. Tool and Connector Policy

### 14.1 Gmail

Use Gmail tools to:

- Search recent messages.
- Read specific shortlisted threads.
- Create drafts if user approval workflow supports it.
- Send reminder emails only to `justinhaffey5@gmail.com` when enabled.

The Phase 2 exception is governed by [ADR-004](../02-ADR/ADR-004-exact-recipient-gmail-delivery.md): a separate, disabled-by-default delivery capability may expose one exact send operation only after its implementation and authorization gates. Existing Phase 1 Gmail agents stay read-only; no other Gmail or Calendar operation is included in the exception.

Do not use Gmail tools to:

- Send external replies without approval.
- Bulk archive/delete/label without explicit policy.
- Treat Gmail importance labels as the source of truth for importance.

### 14.2 Calendar

Use calendar tools to:

- Read upcoming events.
- Inspect new invitations.
- Accept events only when strict policy passes.
- Create local reminder records.

Do not use calendar tools to:

- Decline or reschedule without approval.
- Modify event details without approval.
- Auto-accept unknown recruiter calls.

### 14.3 Local Files

Use local files to:

- Store durable preferences.
- Store scoring rules.
- Store trusted and blocked contacts.
- Store audit state.
- Store daily briefs and decision logs.

Phase 2 reminder/audit records use the separate, versioned `.codex/state/reminders/v1/` boundary in [ADR-005](../02-ADR/ADR-005-versioned-reminder-audit-state.md); the Phase 1 correlated v1 schema remains unchanged.

Do not store:

- Raw secrets.
- OAuth tokens.
- Full mailbox exports unless encrypted and explicitly approved.
- Sensitive identity documents.

## 15. Scheduling Model

ADR-006 is rejected. The cadence below remains a policy and test-window definition until a successor scheduler ADR establishes a supported desktop task surface, repository-access boundary, and separate task-registration authorization.

Recommended local jobs:

### 15.1 Morning Brief

Time: 8:00 AM America/New_York
Scope: last 24 hours plus upcoming 48 hours
Output: daily summary email to `justinhaffey5@gmail.com`

### 15.2 Midday Urgent Scan

Time: 12:30 PM America/New_York
Scope: unread inbox, active calendar day, urgent client/ops keywords
Output: urgent-only reminders

### 15.3 End-of-Day Follow-Up Scan

Time: 5:00 PM America/New_York
Scope: sent mail awaiting response, interviews, client threads, next-day events
Output: follow-up list and next-day prep reminders

### 15.4 Event Prep Reminders

Trigger:

- 24 hours before important event.
- 2 hours before important event.
- 30 minutes before important event.

Output:

- Prep reminder email to `justinhaffey5@gmail.com`.
- Related email-thread summary.
- Missing prep materials.

### 15.5 Weekly Summary

Time: Monday 8:00 AM America/New_York, covering the preceding Monday through Sunday.

Output: bounded weekly summary email to `justinhaffey5@gmail.com` when the Phase 2 schedule and delivery gates are accepted. Until then, it is a manually runnable local candidate only.

## 16. Decision Logic

### 16.1 New Recruiter Lead

```text
If low trust and low fit:
  classify as low_quality_recruiter
  include only in low-priority digest

If low trust and high fit:
  draft screening reply
  require human approval before sending

If high trust and low fit:
  draft polite decline or ignore recommendation
  require human approval before sending

If high trust and high fit:
  mark as worth review
  draft positive reply
  check for calendar invitation or suggested scheduling
```

### 16.2 Active Opportunity

```text
If user owes a reply:
  draft reply
  add reminder if not handled within 24 hours

If external party owes a reply:
  mark waiting
  create follow-up reminder based on elapsed business days

If interview invite appears:
  evaluate auto-accept policy
  create prep reminder
```

### 16.3 Client/Ops

```text
If account, billing, legal, contract, or data-loss risk:
  classify urgent
  email reminder to justinhaffey5@gmail.com
  require human action

If client asks for call:
  classify urgent or high depending on relationship and deadline
  correlate calendar availability
  draft concise confirmation
```

### 16.4 Calendar Invite

```text
If invite matches strict auto-accept policy:
  accept event
  send confirmation reminder to justinhaffey5@gmail.com
  create prep reminders

If invite is plausible but incomplete:
  do not accept
  draft clarification reply
  add human-review reminder

If invite is suspicious or low-trust:
  do not accept
  classify as needs_human_review or low_quality_recruiter
```

## 17. Human Review Queue

Each run should produce a queue with these buckets:

- `urgent_client_ops`
- `calendar_actions_needing_approval`
- `drafts_ready_to_send`
- `opportunities_worth_review`
- `waiting_on_external_party`
- `low_quality_recruiter_digest`
- `unclassified_or_uncertain`

Each item should include:

- Sender/organizer.
- Subject/title.
- Why it matters.
- Suggested action.
- Confidence.
- Risk flags.
- Related thread/event link if available.

## 18. Knowledge Base Files

### 18.1 `kb/user-profile.md`

Stores stable user facts:

- Preferred name/signature.
- Timezone.
- Working hours.
- Preferred meeting lengths.
- Communication style.
- Personal contact-sharing policy.

### 18.2 `kb/resume-facts.md`

Stores approved resume facts agents may reference.

Important rule:

- Agents may summarize approved facts.
- Agents may not attach or send the resume without approval.

### 18.3 `kb/target-roles.md`

Defines ideal roles:

- AI Architect.
- Agentic AI Engineer.
- Platform Architect.
- Forward Deployed AI Engineer.
- Microsoft/Azure/OpenAI ecosystem roles.
- Senior/staff/principal engineering roles.

### 18.4 `kb/recruiter-red-flags.md`

Defines low-trust signals:

- Requests for DL, visa, SSN, DOB, full address, or references before validation.
- No end client.
- Unclear employment type.
- Mismatch between subject and body.
- Mass mail language.
- Urgency without substance.
- Unrelated roles.
- Multiple duplicate messages from same vendor.

### 18.5 `kb/calendar-policy.md`

Defines:

- Working hours.
- Auto-accept rules.
- Never-accept rules.
- Prep reminder cadence.
- Conflict policy.
- Trusted organizers.

### 18.6 `kb/reminder-policy.md`

Defines:

- Which reminders are sent by email.
- Priority thresholds.
- Deduplication rules.
- Quiet hours.
- Escalation rules.

## 19. Implementation Phases

### Phase 1: Read-Only Briefing

Capabilities:

- Read Gmail.
- Read calendar.
- Classify messages and events.
- Produce local Markdown daily brief.
- No sends.
- No calendar mutations.

Success criteria:

- Correctly separates recruiter, active opportunity, and client/ops messages.
- Produces useful daily summaries.
- Identifies obvious calendar conflicts and important events.

### Phase 2: Reminder Emails

Capabilities:

- Send summaries/reminders to `justinhaffey5@gmail.com`.
- Deliver an independently verified daily summary email and weekly summary email, not merely a generic reminder mode.
- Still no external replies.
- Still no calendar mutations.

Success criteria:

- Morning brief arrives reliably.
- Daily and weekly batches are coverage-explicit, deterministic, deduplicated, and fail closed on unavailable delivery prerequisites.
- Urgent reminders are not noisy.
- Duplicate reminders are suppressed.

### Phase 3: Drafting

Capabilities:

- Draft recruiter replies.
- Draft client replies.
- Draft calendar clarification replies.
- Maintain human approval queue.
- Produce a local, minimized approval-queue rollup that a Phase 2 daily summary may consume without granting Phase 3 delivery authority.

Success criteria:

- Drafts require minimal editing.
- Sensitive data is not leaked.
- Replies match the user's style.

### Phase 4: Conservative Calendar Automation

Capabilities:

- Auto-accept only policy-approved events.
- Send confirmation reminder after acceptance.
- Create prep reminders.

Planning coverage: [PLAN-04](../03-PLAN/PLAN-04-PHASE4-conservative-calendar-automation.md) and [FEATURE-16](../04-FEATURE/FEATURE-16-conservative-calendar-automation.md). The current accepted read-only connector ADR remains in force until a separately accepted mutation decision and explicit implementation authorization exist.

Success criteria:

- Zero auto-accepts for unknown or suspicious senders.
- No conflicted event accepted automatically.
- All accepted events have audit records.

### Phase 5: Feedback Learning

Capabilities:

- User marks decisions as correct/incorrect.
- Trust and fit rules update from explicit feedback.
- Trusted and blocked contacts improve over time.

Planning coverage: [PLAN-05](../03-PLAN/PLAN-05-PHASE5-explicit-feedback-learning.md) and [FEATURE-17](../04-FEATURE/FEATURE-17-explicit-feedback-learning.md). Learning is limited to explicit, auditable user feedback; no autonomous policy mutation or external action is authorized.

Success criteria:

- Fewer false positives in daily review.
- Better opportunity prioritization.
- Safer handling of repeated vendors.

## 20. Validation Checklist

Before enabling automation:

- Gmail read/search works.
- Calendar read works.
- Reminder email to `justinhaffey5@gmail.com` works.
- Daily brief renders clearly.
- Recruiter scoring catches known red flags.
- Active opportunity detection catches real threads.
- Client/ops detection catches urgent billing/account/client messages.
- Auto-accept dry run produces expected decisions.
- No external email send path runs without approval.
- No resume attachment path runs without approval.
- Calendar auto-accept is disabled until dry-run validation passes.

## 21. Recommended First Build

Build the system in this order:

1. Read-only Gmail and calendar scanner.
2. Local state store in JSONL.
3. Daily Markdown brief.
4. Reminder email sender limited to `justinhaffey5@gmail.com`.
5. Recruiter trust/fit scoring.
6. Draft response generator.
7. Calendar auto-accept dry run.
8. Calendar auto-accept for trusted, conflict-free, expected events only.

The first production version should be a disciplined assistant, not a free-running autonomous agent. Its job is to filter the recruiter pile, protect sensitive information, surface important events, draft good replies, and keep the user ahead of meetings and follow-ups.
