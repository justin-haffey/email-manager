# PLAN-02: Phase 2 Reminder and Summary Emails Plan

**Plan ID:** PLAN-02
**Phase:** Phase 2 - Reminder and Summary Emails
**Status:** Approved
**Owner:** Ghostworx.ai
**Target release:** Unscheduled; runtime, implementation, source-policy, and scheduler-registration gates remain open
**Last updated:** 2026-07-22

Related documents:

- [Design](../01-DESIGN/DESIGN.md)
- [ADR-001](../02-ADR/ADR-001-codex-native-project-runtime.md), [ADR-002](../02-ADR/ADR-002-installed-read-only-connectors.md), [ADR-003](../02-ADR/ADR-003-schema-v1-local-state-and-markdown.md), [ADR-004](../02-ADR/ADR-004-exact-recipient-gmail-delivery.md), [ADR-005](../02-ADR/ADR-005-versioned-reminder-audit-state.md), and [ADR-006](../02-ADR/ADR-006-manual-only-phase2-runtime.md)
- [PLAN-01](PLAN-01-PHASE1-read-only-briefing.md)
- [FEATURE-05](../04-FEATURE/FEATURE-05-reminder-policy-and-state.md), [FEATURE-06](../04-FEATURE/FEATURE-06-reminder-composition.md), [FEATURE-07](../04-FEATURE/FEATURE-07-self-reminder-gmail-delivery.md), [FEATURE-08](../04-FEATURE/FEATURE-08-reminder-scheduling-and-reconciliation.md), [FEATURE-13](../04-FEATURE/FEATURE-13-daily-summary-email.md), and [FEATURE-14](../04-FEATURE/FEATURE-14-weekly-summary-email.md)
- [PLAN-03](PLAN-03-PHASE3-human-approved-drafting.md) and [FEATURE-15](../04-FEATURE/FEATURE-15-approval-queue-summary-projection.md) for the optional, local-only approval-queue rollup

---

## Summary

Phase 2 converts completed Phase 1 state into deduplicated reminder decisions and independently verifiable daily and weekly summary batches. It can deliver only validated self-addressed reminder/summary payloads to the explicitly authorized exact mailbox `justinhaffey5@gmail.com`; it adds no external replies and no Calendar mutation.

### Phase objectives

1. Derive deterministic reminder records for urgent client/ops, reply/follow-up, meeting-prep, conflict, and waiting states without rereading connectors.
2. Compose concise self-reminders plus daily and weekly summaries with explicit source coverage, period identity, due time, reason codes, and no sensitive source content.
3. Prove at-most-once delivery, bounded retry, deduplication, restart recovery, and visible partial/failed status for manual and approved scheduled runs.

### Non-goals

- Replies to recruiters, clients, organizers, or any recipient other than the exact configured user-owned reminder mailbox.
- Calendar responses or mutations, resume/attachment handling, link opening, mailbox organization, or adaptive scoring.
- Registering a schedule during planning or implementation without separate explicit authorization; planning itself performs no send.

---

## Scope and boundaries

### In scope

- Reminder policy, deterministic due-state derivation, local reminder/delivery audit state, message composition, exact-recipient delivery adapter, and manual/scheduled orchestration contracts.
- Morning brief, urgent-only, end-of-day follow-up, and event-prep reminder modes defined by checked-in policy.
- Daily-summary and weekly-summary orchestration, deterministic batch identity, bounded trusted sections, and delivery eligibility that are distinct from generic reminder modes.

### Out of scope

- Phase 3 response drafting, Phase 4 Calendar automation, external-recipient sends, and production deployment.
- Phase 3 approval-queue content other than the optional minimized FEATURE-15 projection; a missing projection remains visible as unavailable.

### Constraints and invariants

- Existing Phase 1 connector reads, minimization, and `.codex/state` containment remain authoritative.
- Delivery is authorized only to exact canonical recipient `justinhaffey5@gmail.com`, idempotent, and never inferred from message content. Any other recipient remains denied.
- A schedule may be described and tested with fixtures before registration; registration is a separate external-state action.
- Raw bodies, descriptions, attachments, credentials, identity data, access codes, and provider tokens never enter reminder state or output.
- ADR-003 forbids silently extending schema v1; a reviewed storage/version decision is required before durable reminder records are implemented.

---

## Implementation changes

1. **Reminder policy and durable decisions**

   - Change: add bounded reminder rules, deterministic IDs/due times, lifecycle states, suppression, retention, and audit records.
   - Boundaries: Phase 1 correlated state in; versioned local reminder state out.
   - Configuration/data: exact policy file, frozen run clock, timezone, cadence, quiet hours, retention, and schema decision.
   - Verification: `REMSTATE-POS-001`, `REMSTATE-NEG-001`, `REMSTATE-EDGE-001`.
2. **Privacy-minimized composition**

   - Change: render daily, urgent, follow-up, and event-prep self-reminders from approved minimized fields.
   - Boundaries: no connector access and no delivery side effect.
   - Configuration/data: exact recipient is metadata only; content remains inert and escaped.
   - Verification: `REMCOMP-POS-001`, `REMCOMP-NEG-001`, `REMCOMP-EDGE-001`.
3. **Exact-recipient Gmail delivery**

   - Change: add a fail-closed Gmail send adapter restricted to one configured self-address and one approved reminder payload.
   - Boundaries: no reply/thread send, attachments, CC/BCC, forwarding, labels, or arbitrary recipients.
   - Configuration/data: send disabled by default; authorization and connector-surface decision required.
   - Verification: `REMMAIL-POS-001`, `REMMAIL-NEG-001`, `REMMAIL-EDGE-001`.
4. **Scheduling and reconciliation**

   - Change: define manual modes, deterministic scheduled-task inputs, locking, missed-run behavior, retry caps, and restart reconciliation.
   - Boundaries: schedule creation/removal remains separately authorized and is not part of plan approval.
   - Configuration/data: named modes and `America/New_York` schedule policy; no secrets in task definitions.
   - Verification: `REMSCHED-POS-001`, `REMSCHED-NEG-001`, `REMSCHED-EDGE-001`.
5. **Daily summary email workflow**

   - Change: assemble one coverage-explicit daily batch from Phase 1 state, Phase 2 reminder state, and an optional local approval-queue projection.
   - Boundaries: it reuses FEATURE-06 composition, FEATURE-07 delivery, and FEATURE-08 orchestration; it does not reread raw connectors, send externally, or grant Phase 3 delivery authority.
   - Configuration/data: canonical recipient, America/New_York date boundary, deterministic item limits, batch fingerprint, and safe unavailable-source display.
   - Verification: `DAILYSUM-POS-001`, `DAILYSUM-NEG-001`, `DAILYSUM-EDGE-001`.
6. **Weekly summary email workflow**

   - Change: assemble one weekly trend/follow-up batch with an explicit preceding-week window and the same constrained delivery path.
   - Boundaries: it does not learn from outcomes, mutate mailbox/calendar state, or infer data from missing daily records.
   - Configuration/data: America/New_York week boundary, period key, bounded aggregate sections, batch fingerprint, and schedule-policy entry.
   - Verification: `WEEKLYSUM-POS-001`, `WEEKLYSUM-NEG-001`, `WEEKLYSUM-EDGE-001`.

### Delivery sequence

- [ ] Resolve the scheduler runtime in an accepted successor to rejected ADR-006; ADR-004 delivery and ADR-005 reminder-state remain accepted.
- [ ] Implement FEATURE-05 policy/state and its migration/rollback boundary.
- [ ] Implement FEATURE-06 composition against synthetic minimized state.
- [ ] Implement FEATURE-07 with send disabled and negative authorization tests before any live smoke.
- [ ] Implement FEATURE-08 manual orchestration, then separately approve any schedule registration.
- [ ] Implement FEATURE-13 daily-summary batch construction and its coverage/deduplication fixtures.
- [ ] Implement FEATURE-14 weekly-summary batch construction and its period-boundary fixtures.
- [ ] Run regression, authorized exact-recipient smoke, recovery review, and release evidence synchronization.

---

## Features

### Feature registry

| Feature ID | Feature name                  | Priority | Detailed plan                                                                     | Requirements                    | Verification           | Status                                                                                 |
| ---------- | ----------------------------- | -------- | --------------------------------------------------------------------------------- | ------------------------------- | ---------------------- | -------------------------------------------------------------------------------------- |
| FEATURE-05 | Reminder policy and state     | Must     | [Feature plan](../04-FEATURE/FEATURE-05-reminder-policy-and-state.md)              | `R5.1-*` through `R5.5-*`   | REMSTATE POS/NEG/EDGE  | Approved - ADR-005 accepted; implementation and verification remain                   |
| FEATURE-06 | Reminder composition          | Must     | [Feature plan](../04-FEATURE/FEATURE-06-reminder-composition.md)                   | `R6.1-*` through `R6.5-*`   | REMCOMP POS/NEG/EDGE   | Draft                                                                                  |
| FEATURE-07 | Self-reminder Gmail delivery  | Must     | [Feature plan](../04-FEATURE/FEATURE-07-self-reminder-gmail-delivery.md)           | `R7.1-*` through `R7.5-*`   | REMMAIL POS/NEG/EDGE   | Draft - ADR-004 accepted; state, connector-inspection, and implementation gates remain |
| FEATURE-08 | Scheduling and reconciliation | Should   | [Feature plan](../04-FEATURE/FEATURE-08-reminder-scheduling-and-reconciliation.md) | `R8.1-*` through `R8.5-*`   | REMSCHED POS/NEG/EDGE  | Approved - runtime ADR required; ADR-006 rejected                                      |
| FEATURE-13 | Daily summary email           | Must     | [Feature plan](../04-FEATURE/FEATURE-13-daily-summary-email.md)                    | `R13.1-*` through `R13.5-*` | DAILYSUM POS/NEG/EDGE  | Draft - depends on FEATURE-05 through FEATURE-08                                       |
| FEATURE-14 | Weekly summary email          | Should   | [Feature plan](../04-FEATURE/FEATURE-14-weekly-summary-email.md)                   | `R14.1-*` through `R14.5-*` | WEEKLYSUM POS/NEG/EDGE | Draft - depends on FEATURE-05 through FEATURE-08                                       |

### Feature blocks

#### FEATURE-05 - Reminder policy and state

**Purpose:** Turn minimized Phase 1 facts into deterministic, auditable reminder lifecycle records.
**Detailed plan:** [FEATURE-05](../04-FEATURE/FEATURE-05-reminder-policy-and-state.md)

**Scope**

- In scope: rule evaluation, due times, stable IDs, suppression, lifecycle, retention, and safe audit state.
- Out of scope: rendering, sending, and schedule registration.
- Dependencies: PLAN-01 state contracts and an accepted versioned reminder-state ADR.

**Requirements**

| Requirement ID                | Requirement                                                                                           | Priority | Source / rationale       | Verification IDs  |
| ----------------------------- | ----------------------------------------------------------------------------------------------------- | -------- | ------------------------ | ----------------- |
| `R5.1-derive_reminders`     | Derive only supported reminder kinds from minimized current state and a frozen clock.                 | Must     | Design 6.5, 16           | REMSTATE-POS-001  |
| `R5.2-deterministic_due`    | Produce stable IDs and offset-aware due times from checked-in policy.                                 | Must     | Design 12.3, 18.6        | REMSTATE-POS-002  |
| `R5.3-suppress_duplicates`  | Suppress equivalent active/delivered reminders across replay and restart.                             | Must     | Phase 2 success criteria | REMSTATE-EDGE-001 |
| `R5.4-preserve_uncertainty` | Missing, partial, conflicted, or stale facts never become invented urgency.                           | Must     | Design 13                | REMSTATE-NEG-001  |
| `R5.5-audit_lifecycle`      | Persist pending/approved/delivering/delivered/failed/suppressed state with rollback-safe replacement. | Must     | ADR-003 boundary         | REMSTATE-EDGE-002 |

**User and system flows**

1. Manual run reads canonical minimized state and policy, derives reminder candidates, and atomically commits canonical reminder state.
2. Partial or malformed input preserves prior valid reminders and reports safe warning codes.
3. Replay at the same clock produces byte-equivalent logical state and no duplicate candidate.

**Acceptance criteria**

- [ ] Supported reminder types and due times map to executable fixtures.
- [ ] Sensitive, unsupported, stale, and uncertain input fails closed.
- [ ] Replay, retention, suppression, and atomic recovery pass.
- [ ] Schema/version and rollback decisions are accepted and documented.

**Implementation touchpoints**

| Layer       | Modules / files                                  | Responsibility                          | Contract or migration impact |
| ----------- | ------------------------------------------------ | --------------------------------------- | ---------------------------- |
| Domain      | `.codex/skills/email-manager/reminder-policy/` | Deterministic candidate/lifecycle rules | New skill contract           |
| Adapter     | `.codex/scripts/` and supervisor agent         | Frozen run input and orchestration      | New task inputs              |
| Persistence | `.codex/state/` and versioned state helper     | Atomic reminder/audit state             | Accepted ADR required        |

**Verification mapping**

| Verification ID   | Level            | Scenario                                   | Expected result                           | Test / command        |
| ----------------- | ---------------- | ------------------------------------------ | ----------------------------------------- | --------------------- |
| REMSTATE-POS-001  | Unit/Integration | Supported source states                    | Correct reminder kinds and priorities     | Feature fixture suite |
| REMSTATE-NEG-001  | Security         | Sensitive, malformed, or unsupported facts | Rejected or review-only without invention | Negative fixtures     |
| REMSTATE-EDGE-001 | Integration      | Replay/restart/duplicate source            | One logical reminder                      | Feature fixture suite |

**Feature completion checklist**

- [ ] Requirements are implemented and linked to tests.
- [ ] Positive, negative, and edge scenarios pass.
- [ ] Public contracts, configuration, migrations, and docs are updated.
- [ ] Review evidence and remaining limitations are recorded.

#### FEATURE-06 - Reminder composition

**Purpose:** Produce concise, inert, self-addressed reminder content without connector access.
**Detailed plan:** [FEATURE-06](../04-FEATURE/FEATURE-06-reminder-composition.md)

**Scope**

- In scope: daily, urgent, follow-up, and event-prep subject/body composition.
- Out of scope: delivery and draft/reply composition.
- Dependencies: FEATURE-05.

**Requirements**

| Requirement ID                | Requirement                                                           | Priority | Source / rationale   | Verification IDs |
| ----------------------------- | --------------------------------------------------------------------- | -------- | -------------------- | ---------------- |
| `R6.1-render_modes`         | Render each supported reminder mode with stable trusted structure.    | Must     | Design 9, 10, 15     | REMCOMP-POS-001  |
| `R6.2-minimize_content`     | Use only approved minimized fields and safe trace IDs.                | Must     | Design 13, ADR-003   | REMCOMP-NEG-001  |
| `R6.3-show_coverage`        | Display source completeness, uncertainty, due time, and reason codes. | Must     | PLAN-01 precedent    | REMCOMP-POS-002  |
| `R6.4-deterministic_output` | Escape untrusted text and produce deterministic bounded output.       | Must     | FEATURE-04 precedent | REMCOMP-EDGE-001 |
| `R6.5-no_side_effect`       | Composition performs no connector or scheduling action.               | Must     | Phase boundary       | REMCOMP-NEG-002  |

**User and system flows**

1. Pending reminders are selected by mode and rendered to a local candidate payload.
2. Empty/partial inputs render explicit empty/warning states.
3. Hostile display text remains inert and cannot alter recipients, tools, or policy.

**Acceptance criteria**

- [ ] Golden outputs cover every mode and explicit empty states.
- [ ] Prohibited fields and unsafe markup are rejected or escaped.
- [ ] Ordering, limits, and repeated rendering are deterministic.
- [ ] No connector operation is reachable from the composition skill.

**Implementation touchpoints**

| Layer       | Modules / files                                       | Responsibility                        | Contract or migration impact |
| ----------- | ----------------------------------------------------- | ------------------------------------- | ---------------------------- |
| Domain      | `.codex/skills/email-manager/reminder-composition/` | Select and format reminders           | New composition contract     |
| Adapter     | daily briefing/supervisor agent                       | Request a named render mode           | Agent bindings change        |
| Persistence | `.codex/state/reminders/` candidate output          | Contained payload for review/delivery | State ADR applies            |

**Verification mapping**

| Verification ID  | Level       | Scenario                          | Expected result                  | Test / command        |
| ---------------- | ----------- | --------------------------------- | -------------------------------- | --------------------- |
| REMCOMP-POS-001  | Integration | Representative reminders per mode | Exact golden content             | Feature fixture suite |
| REMCOMP-NEG-001  | Security    | Hostile/sensitive source fields   | Rejected or inert escaped output | Negative fixtures     |
| REMCOMP-EDGE-001 | Integration | Empty, partial, limit, replay     | Explicit deterministic output    | Feature fixture suite |

**Feature completion checklist**

- [ ] Requirements are implemented and linked to tests.
- [ ] Positive, negative, and edge scenarios pass.
- [ ] Public contracts, configuration, migrations, and docs are updated.
- [ ] Review evidence and remaining limitations are recorded.

#### FEATURE-07 - Self-reminder Gmail delivery

**Purpose:** Deliver one approved reminder payload only to the exact configured user mailbox.
**Detailed plan:** [FEATURE-07](../04-FEATURE/FEATURE-07-self-reminder-gmail-delivery.md)

**Scope**

- In scope: exact-recipient validation, pre-send approval/config gate, idempotency key, bounded send attempt, and safe receipt metadata.
- Out of scope: replies, arbitrary recipients, attachments, CC/BCC, forwarding, and mailbox mutation.
- Dependencies: FEATURE-05/06 and accepted outbound-action ADR.

**Requirements**

| Requirement ID            | Requirement                                                                                                                          | Priority | Source / rationale                           | Verification IDs |
| ------------------------- | ------------------------------------------------------------------------------------------------------------------------------------ | -------- | -------------------------------------------- | ---------------- |
| `R7.1-exact_recipient`  | Canonical recipient must exactly equal approved mailbox`justinhaffey5@gmail.com`.                                                  | Must     | User authorization, Design 19 Phase 2        | REMMAIL-NEG-001  |
| `R7.2-authorized_scope` | Send capability is limited to reminder/summary payloads for the exact approved mailbox; all reply/arbitrary-recipient use is denied. | Must     | Explicit user authorization, Design 13, 14.1 | REMMAIL-NEG-002  |
| `R7.3-approved_payload` | Deliver only a validated FEATURE-06 payload bound to one reminder batch.                                                             | Must     | Least privilege                              | REMMAIL-POS-001  |
| `R7.4-at_most_once`     | Persist intent before send and reconcile receipts to prevent duplicate delivery.                                                     | Must     | Phase 2 success criteria                     | REMMAIL-EDGE-001 |
| `R7.5-bounded_failure`  | Retry at most once only when delivery status is safely knowable; otherwise require review.                                           | Must     | Design 13                                    | REMMAIL-EDGE-002 |

**User and system flows**

1. Adapter confirms the configured recipient equals the explicitly authorized address, validates the reminder/summary payload, and sends once.
2. Recipient/config mismatch is denied before a Gmail call.
3. Ambiguous timeout becomes review-required and is not blindly retried.

**Acceptance criteria**

- [ ] Exact-recipient authorized fixture and live smoke succeed.
- [ ] Every other recipient/capability is denied before connector execution.
- [ ] Crash/timeout/replay tests prove at-most-once behavior.
- [ ] Receipt audit stores no body, token, or unnecessary provider metadata.

**Implementation touchpoints**

| Layer       | Modules / files                                         | Responsibility                      | Contract or migration impact |
| ----------- | ------------------------------------------------------- | ----------------------------------- | ---------------------------- |
| Domain      | `.codex/skills/email-manager/self-reminder-delivery/` | Authorization and delivery contract | Mutation-capable skill       |
| Adapter     | Gmail connector app policy                              | Exact minimal send operation        | New allowlist/ADR            |
| Persistence | reminder delivery audit                                 | Intent/receipt reconciliation       | State ADR applies            |

**Verification mapping**

| Verification ID  | Level        | Scenario                                                  | Expected result              | Test / command                  |
| ---------------- | ------------ | --------------------------------------------------------- | ---------------------------- | ------------------------------- |
| REMMAIL-POS-001  | Contract/API | Authorized reminder/summary to`justinhaffey5@gmail.com` | One send and safe receipt    | Fake then authorized live smoke |
| REMMAIL-NEG-001  | Security     | Wrong recipient, reply, attachment, CC/BCC                | Denied before connector call | Tool-policy tests               |
| REMMAIL-EDGE-001 | Integration  | Restart after intent/receipt                              | No duplicate delivery        | Fault-injection suite           |

**Feature completion checklist**

- [ ] Requirements are implemented and linked to tests.
- [ ] Positive, negative, and edge scenarios pass.
- [ ] Public contracts, configuration, migrations, and docs are updated.
- [ ] Review evidence and remaining limitations are recorded.

#### FEATURE-08 - Reminder scheduling and reconciliation

**Purpose:** Make reminder modes repeatable and recoverable without widening connector or filesystem authority.
**Detailed plan:** [FEATURE-08](../04-FEATURE/FEATURE-08-reminder-scheduling-and-reconciliation.md)

**Scope**

- In scope: manual mode runner, schedule specification, locking, missed-run policy, recovery, and health evidence.
- Out of scope: registering/removing a real task without separate approval and any Phase 3/4 action.
- Dependencies: FEATURE-05 through FEATURE-07, Codex-host availability decision, and scheduler ADR.

**Requirements**

| Requirement ID                 | Requirement                                                                                    | Priority | Source / rationale  | Verification IDs  |
| ------------------------------ | ---------------------------------------------------------------------------------------------- | -------- | ------------------- | ----------------- |
| `R8.1-named_modes`           | Expose morning, urgent, follow-up, and event-prep modes with frozen bounded inputs.            | Must     | Design 15           | REMSCHED-POS-001  |
| `R8.2-single_run_lock`       | Prevent overlapping runs from delivering the same batch.                                       | Must     | Reliability         | REMSCHED-EDGE-001 |
| `R8.3-missed_run_policy`     | Reconcile missed/late runs without replaying stale reminders.                                  | Must     | Phase 2 reliability | REMSCHED-EDGE-002 |
| `R8.4-no_secret_task`        | Task definitions contain no OAuth material, message content, or broad command authority.       | Must     | Security boundary   | REMSCHED-NEG-001  |
| `R8.5-separate_registration` | Creating, changing, enabling, or deleting a schedule requires separate explicit authorization. | Must     | External-state rule | REMSCHED-NEG-002  |

**User and system flows**

1. Manual mode runs the same deterministic pipeline used by any later scheduler.
2. Concurrent invocation acquires one bounded lock; the loser exits safely.
3. A missed or failed run records health state and resumes only eligible unsent reminders.

**Acceptance criteria**

- [ ] Every mode has deterministic fixture coverage and safe status.
- [ ] Concurrency, restart, missed-run, and clock-change tests pass.
- [ ] Task specification contains no secrets or content and is disabled until approved.
- [ ] Registration/live execution evidence is separately authorized and recorded.

**Implementation touchpoints**

| Layer       | Modules / files                                    | Responsibility                   | Contract or migration impact |
| ----------- | -------------------------------------------------- | -------------------------------- | ---------------------------- |
| Domain      | reminder supervisor/task prompt                    | Run-mode orchestration           | New mode contract            |
| Adapter     | `.codex/scripts/` and optional `.codex/tasks/` | Manual runner/task specification | Runtime ADR required         |
| Persistence | run lock and health records under`.codex/state`  | Reconciliation                   | State ADR applies            |

**Verification mapping**

| Verification ID   | Level       | Scenario                        | Expected result                  | Test / command           |
| ----------------- | ----------- | ------------------------------- | -------------------------------- | ------------------------ |
| REMSCHED-POS-001  | Integration | Each named mode at fixed clock  | Correct bounded batch            | Feature fixture suite    |
| REMSCHED-NEG-001  | Security    | Secret/content/broad task input | Rejected before registration/run | Static and fixture tests |
| REMSCHED-EDGE-001 | Integration | Concurrent/restarted invocation | One delivery owner               | Fault-injection suite    |

**Feature completion checklist**

- [ ] Requirements are implemented and linked to tests.
- [ ] Positive, negative, and edge scenarios pass.
- [ ] Public contracts, configuration, migrations, and docs are updated.
- [ ] Review evidence and remaining limitations are recorded.

#### FEATURE-13 - Daily summary email

**Purpose:** Deliver a concise daily operating picture as an independently identifiable, coverage-explicit self-email batch.
**Detailed plan:** [FEATURE-13](../04-FEATURE/FEATURE-13-daily-summary-email.md)

**Scope**

- In scope: daily period selection, trusted section ordering, coverage/status display, stable daily batch identity, optional safe approval-queue rollup, and reuse of Phase 2 composition/delivery/scheduling contracts.
- Out of scope: rereading raw connectors, exporting Phase 3 draft content, external recipients, reply generation, or Calendar mutation.
- Dependencies: FEATURE-05 through FEATURE-08; FEATURE-15 is optional and must surface as unavailable when absent.

**Requirements**

| Requirement ID                   | Requirement                                                                                                                       | Priority | Source / rationale           | Verification IDs  |
| -------------------------------- | --------------------------------------------------------------------------------------------------------------------------------- | -------- | ---------------------------- | ----------------- |
| `R13.1-coverage_explicit`      | Show the canonical daily window and each required source status; missing/partial/stale state is visible.                          | Must     | Design 6.7, 10, 15.1         | DAILYSUM-POS-001  |
| `R13.2-stable_batch`           | Derive one deterministic batch identity from recipient, timezone date, format version, and source fingerprint.                    | Must     | Deduplication/recovery       | DAILYSUM-EDGE-001 |
| `R13.3-trusted_sections`       | Render bounded, escaped urgent, calendar, opportunities, client/ops, reminders, and safe queue-status sections in priority order. | Must     | Design 6.6, 10               | DAILYSUM-POS-002  |
| `R13.4-minimized_queue_rollup` | Include only the FEATURE-15 minimized rollup when present; never render raw drafts, recipients, or sensitive content.             | Must     | Design 6.7, Phase 3 boundary | DAILYSUM-NEG-001  |
| `R13.5-fail_closed_delivery`   | Do not invoke delivery without a valid FEATURE-07 authorization/receipt path and eligible source state.                           | Must     | Exact-recipient safety       | DAILYSUM-NEG-002  |

**User and system flows**

1. A manual daily run reads canonical minimized state at a fixed America/New_York clock, composes one named batch, and exposes its local candidate/coverage status.
2. An eligible batch reaches FEATURE-07 only through the exact-recipient delivery contract; success or ambiguity is reconciled by the shared delivery audit.
3. Missing source state, an unavailable queue projection, a changed fingerprint, or an unavailable delivery contract produces visible local status and no send.

**Acceptance criteria**

- [ ] Exact daily goldens cover full, empty, partial, hostile, and queue-unavailable state.
- [ ] Replay/restart and same-day repeated invocation cannot produce two eligible daily deliveries.
- [ ] Delivery remains unreachable for wrong recipient, invalid state, and missing connector authorization.
- [ ] Cross-phase queue data is bounded, optional, and privacy-minimized.

**Implementation touchpoints**

| Layer       | Modules / files                                        | Responsibility                                       | Contract or migration impact         |
| ----------- | ------------------------------------------------------ | ---------------------------------------------------- | ------------------------------------ |
| Domain      | `.codex/skills/email-manager/daily-summary-email/`   | Batch selection, safe section contract, and identity | New feature skill contract           |
| Adapter     | daily-briefing/supervisor agent and FEATURE-07         | Candidate handoff and constrained delivery           | No direct connector access           |
| Persistence | versioned summary/delivery audit under`.codex/state` | Batch/replay status and receipt binding              | Accepted reminder-state ADR required |

**Verification mapping**

| Verification ID   | Level       | Scenario                                                         | Expected result                                     | Test / command           |
| ----------------- | ----------- | ---------------------------------------------------------------- | --------------------------------------------------- | ------------------------ |
| DAILYSUM-POS-001  | Integration | Complete minimized state at fixed clock                          | One deterministic coverage-explicit daily candidate | FEATURE-13 fixture suite |
| DAILYSUM-NEG-001  | Security    | Raw draft, recipient, or hostile content in optional queue input | Omitted/escaped; no recipient change                | Feature policy tests     |
| DAILYSUM-EDGE-001 | Integration | Replay, restart, changed source, partial source                  | One eligible batch or visible no-send status        | Fault-injection E2E      |

**Feature completion checklist**

- [ ] Requirements are implemented and linked to tests.
- [ ] Positive, negative, and edge scenarios pass.
- [ ] Public contracts, configuration, migrations, and docs are updated.
- [ ] Review evidence and remaining limitations are recorded.

#### FEATURE-14 - Weekly summary email

**Purpose:** Deliver a bounded weekly trend and follow-up review without confusing absent data with a quiet week.
**Detailed plan:** [FEATURE-14](../04-FEATURE/FEATURE-14-weekly-summary-email.md)

**Scope**

- In scope: prior-week window selection, trend aggregation from minimized local state, bounded weekly sections, stable weekly batch identity, and reuse of Phase 2 delivery/scheduling safeguards.
- Out of scope: learned scoring, raw history export, thread-by-thread delivery, external recipients, or Calendar mutation.
- Dependencies: FEATURE-05 through FEATURE-08 and the daily-summary field/escaping contract in FEATURE-13.

**Requirements**

| Requirement ID                 | Requirement                                                                                                                                           | Priority | Source / rationale | Verification IDs   |
| ------------------------------ | ----------------------------------------------------------------------------------------------------------------------------------------------------- | -------- | ------------------ | ------------------ |
| `R14.1-period_boundary`      | Use the documented America/New_York Monday-through-Sunday window and show it in the result.                                                           | Must     | Design 6.6, 15.5   | WEEKLYSUM-POS-001  |
| `R14.2-bounded_trends`       | Render bounded active-opportunity, recruiter-quality, client-obligation, missed-follow-up, and upcoming-calendar sections from minimized fields only. | Must     | Design 6.6         | WEEKLYSUM-POS-002  |
| `R14.3-coverage_explicit`    | Distinguish source gaps/partial retention from zero activity.                                                                                         | Must     | Design 6.7         | WEEKLYSUM-NEG-001  |
| `R14.4-stable_batch`         | Deduplicate by recipient, weekly period key, format version, and source fingerprint.                                                                  | Must     | Reliability        | WEEKLYSUM-EDGE-001 |
| `R14.5-constrained_delivery` | Use only the FEATURE-07 exact-recipient handoff and FEATURE-08 approved/manual schedule path.                                                         | Must     | Phase 2 boundary   | WEEKLYSUM-NEG-002  |

**User and system flows**

1. A manual weekly run selects the preceding canonical week and creates a local candidate with its coverage.
2. A later approved schedule invokes the same path once for that weekly period.
3. Timezone boundary, incomplete retention, replay, or delivery ambiguity stops or labels the batch without duplicate send.

**Acceptance criteria**

- [ ] Week-boundary and daylight-saving fixtures produce the intended inclusive period.
- [ ] Empty/partial weeks distinguish unavailable coverage from no matching items.
- [ ] Repeated execution preserves one eligible weekly delivery identity.
- [ ] The weekly summary cannot widen recipient, connector, or calendar authority.

**Implementation touchpoints**

| Layer       | Modules / files                                        | Responsibility                                | Contract or migration impact         |
| ----------- | ------------------------------------------------------ | --------------------------------------------- | ------------------------------------ |
| Domain      | `.codex/skills/email-manager/weekly-summary-email/`  | Period selection and safe aggregate rendering | New feature skill contract           |
| Adapter     | reminder supervisor and FEATURE-07/08                  | Candidate handoff and mode scheduling         | Shared constrained contracts         |
| Persistence | versioned summary/delivery audit under`.codex/state` | Period/replay status                          | Accepted reminder-state ADR required |

**Verification mapping**

| Verification ID    | Level       | Scenario                               | Expected result                             | Test / command           |
| ------------------ | ----------- | -------------------------------------- | ------------------------------------------- | ------------------------ |
| WEEKLYSUM-POS-001  | Integration | Complete prior-week minimized fixture  | One deterministic weekly candidate          | FEATURE-14 fixture suite |
| WEEKLYSUM-NEG-001  | Security    | Raw history or partial-retention input | Minimized output with explicit gap          | Feature policy tests     |
| WEEKLYSUM-EDGE-001 | Integration | DST boundary, replay, restart          | Correct period and no duplicate eligibility | Fault-injection E2E      |

**Feature completion checklist**

- [ ] Requirements are implemented and linked to tests.
- [ ] Positive, negative, and edge scenarios pass.
- [ ] Public contracts, configuration, migrations, and docs are updated.
- [ ] Review evidence and remaining limitations are recorded.

---

## Cross-cutting requirements

| Area               | Requirement                                                                                                                                               | Verification                                                    |
| ------------------ | --------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------- |
| Security / privacy | Exact authorized self-recipient, no external replies, minimized content, no secrets in state/tasks, and no raw Phase 3 draft/recipient data in summaries. | Policy inspection and REMMAIL/REMSCHED/DAILYSUM negative suites |
| Reliability        | Deterministic IDs, period/batch fingerprints, intent-before-send, at-most-once delivery, bounded retry, locking, restart reconciliation.                  | Fault injection and replay suites                               |
| Performance        | Process at most Phase 1 bounded state and configured section limits; no unbounded catch-up.                                                               | Boundary fixtures and measured local run                        |
| Observability      | Safe counts, batch IDs, mode, status, duration, retry count, and warning codes only.                                                                      | Log/state assertions                                            |
| Compatibility      | Version reminder state side-by-side and preserve PLAN-01 state/brief rollback.                                                                            | Migration/rollback tests and ADR review                         |

---

## Test plan

### Test environment

- Runtime / platform: local Windows PowerShell and signed-in Codex host; isolated temporary `.codex/state` roots for automated tests.
- Data and reset strategy: synthetic Phase 1 state, reminder fixtures, daily/weekly summary goldens, optional queue-rollup fixtures, fake send adapter, fixed clocks, fault injection, and exact contained cleanup.
- External dependencies: none until a separately authorized Gmail exact-recipient smoke and optional schedule-registration verification.
- Required environment variables / secrets: none in repository; connector credentials stay externally managed.

### Test commands

- Build: not applicable; this is a Codex customization.
- Unit/integration: feature-local PowerShell suites to be added for FEATURE-05 through FEATURE-08 and FEATURE-13 through FEATURE-14.
- End-to-end: aggregate Phase 1+2 synthetic pipeline for daily and weekly candidates, then separately authorized exact-recipient Gmail smoke.
- Format/static analysis: PowerShell parsing, TOML/Markdown/JSON validation, exact tool-set inspection, path/task containment.
- Coverage/release smoke: named POS/NEG/EDGE matrix plus safe live counts/status only.

### Scenario matrix

| ID          | Scenario                                                                   | Level           | Expected result                                                                     | Evidence                            |
| ----------- | -------------------------------------------------------------------------- | --------------- | ----------------------------------------------------------------------------------- | ----------------------------------- |
| P2-POS-001  | Phase 1 state to due reminders to approved self-email                      | Integration/API | One correct reminder batch and safe receipt                                         | Synthetic E2E plus authorized smoke |
| P2-POS-002  | Full daily and weekly source fixtures                                      | Integration     | Coverage-explicit, deterministic summary candidates with safe optional queue status | FEATURE-13/14 goldens               |
| P2-NEG-001  | Wrong recipient, external reply, attachment, mutation, or missing approval | Security        | Denied before connector call                                                        | Policy/fixture tests                |
| P2-NEG-002  | Raw draft/recipient data or unavailable source/queue status                | Security        | Omitted or explicitly unavailable; no send on unsafe required state                 | FEATURE-13/14 policy tests          |
| P2-EDGE-001 | Replay, crash, timeout, overlap, missed run, DST, partial source           | Integration     | No duplicate send; explicit recoverable status                                      | Fault-injection suite               |

### Release gate

- [ ] ADR-004 delivery reconciliation and ADR-005 reminder/audit state are accepted; a successor scheduler-runtime ADR is accepted.
- [ ] All feature requirements map to passing tests and the PLAN-01 regression remains green.
- [ ] Gmail delivery is tested only after explicit exact-recipient authorization; optional schedule registration is separately approved.
- [ ] At-most-once, retry, lock, rollback, privacy, and connector-policy evidence is recorded.
- [ ] Known failures, deferred work, and residual risks are documented.

---

## Acceptance criteria

The phase is complete only when:

1. Supported reminder types are derived deterministically and duplicate reminders are suppressed across replay/restart.
2. Daily and weekly summaries have distinct, concise, coverage-explicit, minimized, and safely rendered batch contracts.
3. Only an explicitly enabled exact user-owned mailbox can receive a reminder; external replies remain unreachable.
4. Delivery and orchestration recover safely from ambiguous failure, concurrency, missed runs, and clock boundaries.
5. Automated evidence, separately authorized live delivery evidence, ADRs, rollback, and final review all pass.

---

## Assumptions, risks, and decisions

### Assumptions

- PLAN-01 remains the canonical source-intake boundary; Phase 2 consumes minimized local state rather than broadening connector reads.
- Reminder and summary sends are explicitly authorized only to `justinhaffey5@gmail.com`; schedule registration remains separately authorized.

### Risks and mitigations

| Risk                                         | Likelihood | Impact | Mitigation                                                                                       | Owner / residual risk                        |
| -------------------------------------------- | ---------- | ------ | ------------------------------------------------------------------------------------------------ | -------------------------------------------- |
| Duplicate reminder send                      | Medium     | High   | Intent-before-send, idempotency key, receipt reconciliation, ambiguous-failure stop              | Agent engineering; provider semantics remain |
| Wrong recipient                              | Low        | High   | Exact canonical match and no CC/BCC/arbitrary recipient fields                                   | Security; config ownership remains           |
| Noisy reminders                              | Medium     | Medium | Policy thresholds, dedupe, quiet hours, per-mode limits, user review                             | Product owner                                |
| Summary hides incomplete coverage            | Medium     | High   | Required source-status sections, unavailable queue label, no-send rule for unsafe required state | Product/QA owner                             |
| Scheduler cannot access signed-in connectors | High       | High   | Resolve runtime ADR and prove manual path first; do not register unusable schedule               | Runtime owner                                |
| State-version conflict                       | Medium     | High   | Side-by-side version/rollback ADR; never mutate v1 silently                                      | State owner                                  |

### Open decisions

| Decision                                    | Options                                                                      | Decision owner       | Due date                   | Result / linked ADR                                                                                                                                |
| ------------------------------------------- | ---------------------------------------------------------------------------- | -------------------- | -------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------- |
| Canonical reminder recipient and send scope | Exact`justinhaffey5@gmail.com`; reminder and summary emails only           | User                 | Resolved 2026-07-21        | Explicitly authorized in this planning session; DESIGN now uses the same canonical address                                                         |
| Scheduler runtime                           | ChatGPT desktop Scheduled, Codex surface, Windows Task Scheduler wrapper, or another supported runtime | User/Runtime | Before FEATURE-08 Ready | ADR-006 rejected; a successor must prove task-list visibility, project access, connector availability, and rollback. |
| Reminder/audit storage                      | Side-by-side reminder schema v1 vs broader correlated schema v2              | Architecture         | Resolved 2026-07-22        | ADR-005 selects side-by-side `reminders/v1` with minimized records, terminal retention, and rollback-safe replacement.                             |
| Ambiguous send reconciliation               | Provider lookup/receipt support versus stop-and-review                       | Architecture         | Resolved 2026-07-22        | ADR-004 requires definitive receipt evidence; otherwise stop as review-required. Connector semantics remain to be inspected before implementation. |
| Daily/weekly required-source policy         | Which source statuses permit a local candidate versus delivery               | Product/Architecture | Before FEATURE-13/14 Ready | Record in reminder policy and verification fixtures                                                                                                |
| Summary schedule registration               | Supported desktop scheduled-task surface versus separately approved runtime | User/Runtime | Before FEATURE-08 Ready | Reopened with ADR-006 rejection; no registration has been authorized. |

---

## References

- [Design sections 6.5-6.7, 9-10, 12.3, 13-16, 18.6, and Phase 2](../01-DESIGN/DESIGN.md)
- [PLAN-01](PLAN-01-PHASE1-read-only-briefing.md)
- [ADR-001](../02-ADR/ADR-001-codex-native-project-runtime.md)
- [ADR-002](../02-ADR/ADR-002-installed-read-only-connectors.md)
- [ADR-003](../02-ADR/ADR-003-schema-v1-local-state-and-markdown.md)
- [ADR-004](../02-ADR/ADR-004-exact-recipient-gmail-delivery.md)
- [ADR-005](../02-ADR/ADR-005-versioned-reminder-audit-state.md)
- [ADR-006](../02-ADR/ADR-006-manual-only-phase2-runtime.md)
