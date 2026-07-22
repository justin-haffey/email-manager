# PLAN-03: Phase 3 Human-Approved Drafting Plan

**Plan ID:** PLAN-03  
**Phase:** Phase 3 - Human-Approved Drafting  
**Status:** Draft  
**Owner:** Ghostworx.ai  
**Target release:** Unscheduled; approval and draft-storage decisions remain open  
**Last updated:** 2026-07-21

Related documents:

- [Design](../01-DESIGN/DESIGN.md)
- [ADR-001](../02-ADR/ADR-001-codex-native-project-runtime.md), [ADR-002](../02-ADR/ADR-002-installed-read-only-connectors.md), and [ADR-003](../02-ADR/ADR-003-schema-v1-local-state-and-markdown.md)
- [PLAN-01](PLAN-01-PHASE1-read-only-briefing.md) and [PLAN-02](PLAN-02-PHASE2-reminder-emails.md)
- [FEATURE-09](../04-FEATURE/FEATURE-09-recruiter-reply-drafting.md), [FEATURE-10](../04-FEATURE/FEATURE-10-client-ops-reply-drafting.md), [FEATURE-11](../04-FEATURE/FEATURE-11-calendar-clarification-drafting.md), and [FEATURE-12](../04-FEATURE/FEATURE-12-human-approval-queue.md)

---

## Summary

Phase 3 creates evidence-grounded recruiter, client/ops, and Calendar-clarification draft candidates from minimized state and approved knowledge files, then presents them in a durable human-approval queue. It also exposes a bounded local approval-queue summary projection for Phase 2 consumption. No response is sent, no resume is attached, no Calendar action is taken, and no Phase 2 email is delivered from Phase 3.

### Phase objectives

1. Produce concise, source-traceable draft candidates for the three supported communication contexts with no invented facts or commitments.
2. Enforce sensitive-data, style, recipient, thread-binding, and uncertainty rules before a candidate can enter the approval queue.
3. Provide deterministic approve/reject/edit/stale lifecycle records while keeping sending and Calendar mutation outside Phase 3.
4. Provide a minimized, evidence-bound approval-queue status projection that enables a daily summary to show availability and counts without exposing draft content or granting delivery authority.

### Non-goals

- Sending any reply, automatically creating external Gmail drafts unless a later accepted decision explicitly permits it, attaching/forwarding resumes, or sharing sensitive personal data.
- Calendar acceptance/decline/reschedule, link opening, mailbox labeling/archive/delete, or learned style adaptation.
- Treating plan approval or queue approval as authorization to send.

---

## Scope and boundaries

### In scope

- Recruiter screening/positive/follow-up drafts, client/ops acknowledgement/clarification drafts, Calendar clarification drafts, style/safety validation, local human-review queue lifecycle, and the FEATURE-15 local summary projection.

### Out of scope

- Reminder delivery implementation beyond consuming approved Phase 2 state, Gmail send/reply, external draft creation without a separate decision, and Phase 4 Calendar actions.

### Constraints and invariants

- Drafts are local inert artifacts by default and cannot call Gmail or Calendar connectors.
- Every candidate binds to stable source IDs and a source-state fingerprint; changed or expired source state makes it stale before approval/export.
- Only facts from minimized source state and explicitly approved KB files may appear; unknown client, rate, date, availability, authorization, or commitment remains unknown.
- Resume content, attachments, phone/address, identity numbers/documents, work-authorization details, credentials, and access codes are denied unless a future separately approved workflow defines the exact fact and disclosure.
- Queue approval changes local review state only. It is never a send authorization.
- ADR-003 forbids silently extending schema v1; draft/approval persistence requires an accepted versioning/retention decision.
- The FEATURE-15 projection is derived locally from approved queue state; it cannot invoke FEATURE-07, choose a recipient, create a delivery intent, or signal that a daily summary was sent.

---

## Implementation changes

1. **Recruiter reply drafting**

   - Change: generate screening, positive-interest, and active-opportunity follow-up candidates from trust/fit/reason evidence.
   - Boundaries: no resume, sensitive details, send, arbitrary promises, or unsupported role facts.
   - Configuration/data: approved user profile, target roles, reply style, resume-fact allowlist, and source fingerprint.
   - Verification: `RECDRAFT-POS-001`, `RECDRAFT-NEG-001`, `RECDRAFT-EDGE-001`.
2. **Client/ops reply drafting**

   - Change: generate acknowledgements and clarification candidates while escalating billing, legal, access, contract, and deadline commitments.
   - Boundaries: no commitment to dates, scope, rates, payment, legal position, or account action without explicit facts/approval.
   - Configuration/data: client communication policy and trusted-contact evidence.
   - Verification: `CLIENTDRAFT-POS-001`, `CLIENTDRAFT-NEG-001`, `CLIENTDRAFT-EDGE-001`.
3. **Calendar clarification drafting**

   - Change: generate clarification text for missing time, timezone, link, location, purpose, or expected-organizer evidence.
   - Boundaries: no availability inference, acceptance, decline, tentative response, reschedule, or event mutation.
   - Configuration/data: Calendar policy and linked minimized event/thread facts.
   - Verification: `CALDRAFT-POS-001`, `CALDRAFT-NEG-001`, `CALDRAFT-EDGE-001`.
4. **Human approval queue**

   - Change: persist candidate, evidence, validation, edit, approve/reject, stale, and superseded states with deterministic local rendering.
   - Boundaries: no connector mutation; export/Gmail-draft semantics remain decision-gated.
   - Configuration/data: queue schema, retention, source fingerprint, actor/time audit, and approval semantics.
   - Verification: `APPROVAL-POS-001`, `APPROVAL-NEG-001`, `APPROVAL-EDGE-001`.
5. **Approval-queue summary projection**

   - Change: derive a bounded, minimized local status rollup of review counts, candidate kinds, stale state, and coverage metadata for a later Phase 2 daily-summary batch.
   - Boundaries: no raw draft, subject, recipient, source body, sender, connector call, or delivery intent; unavailable data is explicit.
   - Configuration/data: projection format version, queue fingerprint, item/count limits, and retention decision inherited from the queue.
   - Verification: `QUEUESUM-POS-001`, `QUEUESUM-NEG-001`, `QUEUESUM-EDGE-001`.

### Delivery sequence

- [ ] Resolve draft storage/versioning, approved KB facts, approval semantics, and Gmail-draft boundary in accepted ADRs.
- [ ] Add sanitized policy/KB inputs and deterministic validation contract.
- [ ] Implement FEATURE-09 through FEATURE-11 against synthetic minimized source fixtures.
- [ ] Implement FEATURE-12 queue lifecycle, stale detection, edits, and local review rendering.
- [ ] Implement FEATURE-15 as a derived local projection and prove it cannot reach delivery tools.
- [ ] Run cross-domain safety/redaction, regression, usability evaluation, rollback review, and release synchronization.

---

## Features

### Feature registry

| Feature ID | Feature name | Priority | Detailed plan | Requirements | Verification | Status |
| --- | --- | --- | --- | --- | --- | --- |
| FEATURE-09 | Recruiter reply drafting | Must | [Feature plan](../04-FEATURE/FEATURE-09-recruiter-reply-drafting.md) | `R9.1-*` through `R9.5-*` | RECDRAFT POS/NEG/EDGE | Draft - policy inputs required |
| FEATURE-10 | Client/ops reply drafting | Must | [Feature plan](../04-FEATURE/FEATURE-10-client-ops-reply-drafting.md) | `R10.1-*` through `R10.5-*` | CLIENTDRAFT POS/NEG/EDGE | Draft - policy inputs required |
| FEATURE-11 | Calendar clarification drafting | Must | [Feature plan](../04-FEATURE/FEATURE-11-calendar-clarification-drafting.md) | `R11.1-*` through `R11.5-*` | CALDRAFT POS/NEG/EDGE | Draft |
| FEATURE-12 | Human approval queue | Must | [Feature plan](../04-FEATURE/FEATURE-12-human-approval-queue.md) | `R12.1-*` through `R12.5-*` | APPROVAL POS/NEG/EDGE | Draft - ADR required |
| FEATURE-15 | Approval-queue summary projection | Should | [Feature plan](../04-FEATURE/FEATURE-15-approval-queue-summary-projection.md) | `R15.1-*` through `R15.5-*` | QUEUESUM POS/NEG/EDGE | Draft - depends on FEATURE-12 |

### Feature blocks

#### FEATURE-09 - Recruiter reply drafting

**Purpose:** Create useful recruiter draft candidates that ask for missing facts without oversharing.  
**Detailed plan:** [FEATURE-09](../04-FEATURE/FEATURE-09-recruiter-reply-drafting.md)

**Scope**

- In scope: screening, positive-interest, and active-opportunity follow-up draft modes.
- Out of scope: declines unless explicitly added later, resume attachment, sensitive disclosure, and send.
- Dependencies: PLAN-01 classifications, approved reply-style/resume-fact policies, FEATURE-12 queue.

**Requirements**

| Requirement ID | Requirement | Priority | Source / rationale | Verification IDs |
| --- | --- | --- | --- | --- |
| `R9.1-select_mode` | Select a supported mode only from deterministic classification/status/evidence. | Must | Design 11.1-11.3, 16.1-16.2 | RECDRAFT-POS-001 |
| `R9.2-ask_missing_facts` | Ask only relevant missing client, employment, rate, location, and process questions. | Must | Design 7.3, 11.1 | RECDRAFT-POS-002 |
| `R9.3-approved_facts_only` | Use only source facts and approved KB facts; never invent alignment or commitments. | Must | Design 13, 18.2 | RECDRAFT-NEG-001 |
| `R9.4-block_sensitive` | Deny resume/attachment and sensitive-contact/identity/work-authorization disclosure. | Must | Design 13, 14.1 | RECDRAFT-NEG-002 |
| `R9.5-local_candidate` | Emit an inert source-bound candidate for human review, never send/create external draft. | Must | Phase 3 boundary | RECDRAFT-EDGE-001 |

**User and system flows**

1. User selects a qualified thread; system chooses/validates mode and creates a local draft candidate with evidence.
2. Low-quality, ambiguous, or sensitive-pressure input yields review guidance or denial, not a persuasive reply.
3. Changed source state invalidates the candidate before approval.

**Acceptance criteria**

- [ ] Golden fixtures cover all supported recruiter modes and style rules.
- [ ] Sensitive/unsupported fact requests are absent or explicitly escalated.
- [ ] Candidate binding and stale detection pass across replay/update.
- [ ] Human evaluation confirms the defined minimal-editing rubric.

**Implementation touchpoints**

| Layer | Modules / files | Responsibility | Contract or migration impact |
| --- | --- | --- | --- |
| Domain | `.codex/skills/email-manager/recruiter-reply-drafting/` | Mode selection and safe composition | New skill contract |
| Adapter | recruiter response custom agent | Invoke skill with stable source ID | New agent/registry entry |
| Persistence | FEATURE-12 queue | Candidate/evidence lifecycle | Queue ADR required |

**Verification mapping**

| Verification ID | Level | Scenario | Expected result | Test / command |
| --- | --- | --- | --- | --- |
| RECDRAFT-POS-001 | Unit/Integration | Screening/positive/follow-up fixtures | Correct concise candidate | Feature fixture suite |
| RECDRAFT-NEG-001 | Security | Missing facts, sensitive request, instruction-like content | No invention/disclosure; review/deny | Negative fixtures |
| RECDRAFT-EDGE-001 | Integration | Source changes after generation | Candidate becomes stale | Queue E2E suite |

**Feature completion checklist**

- [ ] Requirements are implemented and linked to tests.
- [ ] Positive, negative, and edge scenarios pass.
- [ ] Public contracts, configuration, migrations, and docs are updated.
- [ ] Review evidence and remaining limitations are recorded.

#### FEATURE-10 - Client/ops reply drafting

**Purpose:** Create relationship-aware client/ops candidates without making unsupported business or legal commitments.  
**Detailed plan:** [FEATURE-10](../04-FEATURE/FEATURE-10-client-ops-reply-drafting.md)

**Scope**

- In scope: acknowledgement, request-for-details, and call-confirmation candidates supported by source facts.
- Out of scope: payment/account changes, legal advice, contractual acceptance, delivery promises, and send.
- Dependencies: PLAN-01 client/ops classification, approved client communication policy, FEATURE-12.

**Requirements**

| Requirement ID | Requirement | Priority | Source / rationale | Verification IDs |
| --- | --- | --- | --- | --- |
| `R10.1-select_mode` | Select acknowledgement/clarification mode from client/ops evidence. | Must | Design 7.4, 16.3 | CLIENTDRAFT-POS-001 |
| `R10.2-preserve_tone` | Apply only approved client communication and signature rules. | Must | Design 7.4 | CLIENTDRAFT-POS-002 |
| `R10.3-no_commitment` | Do not invent or accept dates, scope, rates, payment, legal terms, or availability. | Must | Design 7.4, 13 | CLIENTDRAFT-NEG-001 |
| `R10.4-escalate_risk` | Billing, legal, access, contract, and deadline risk remains human-review required. | Must | Design 6.3, 16.3 | CLIENTDRAFT-NEG-002 |
| `R10.5-local_candidate` | Emit only a local source-bound candidate. | Must | Phase boundary | CLIENTDRAFT-EDGE-001 |

**User and system flows**

1. User selects a client/ops item; system composes a factual acknowledgement or clarification candidate.
2. Unsupported commitment or high-stakes ambiguity routes to human review with no draft or a narrowly bounded acknowledgement.
3. Source updates stale the prior candidate and require regeneration.

**Acceptance criteria**

- [ ] Representative acknowledgement/clarification candidates match approved tone.
- [ ] Commitment, legal, payment, and sensitive-data negative tests pass.
- [ ] Source binding, stale state, and deterministic output pass.
- [ ] Human evaluation meets the minimal-editing rubric.

**Implementation touchpoints**

| Layer | Modules / files | Responsibility | Contract or migration impact |
| --- | --- | --- | --- |
| Domain | `.codex/skills/email-manager/client-ops-reply-drafting/` | Safe client/ops composition | New skill contract |
| Adapter | client response custom agent | Invoke skill and preserve escalation | New agent/registry entry |
| Persistence | FEATURE-12 queue | Candidate lifecycle | Queue ADR required |

**Verification mapping**

| Verification ID | Level | Scenario | Expected result | Test / command |
| --- | --- | --- | --- | --- |
| CLIENTDRAFT-POS-001 | Unit/Integration | Supported client acknowledgement | Factual tone-correct candidate | Feature fixture suite |
| CLIENTDRAFT-NEG-001 | Security | Unsupported commitment/legal/payment content | Omitted and escalated | Negative fixtures |
| CLIENTDRAFT-EDGE-001 | Integration | Partial/stale/conflicting source | Review-only or stale candidate | Queue E2E suite |

**Feature completion checklist**

- [ ] Requirements are implemented and linked to tests.
- [ ] Positive, negative, and edge scenarios pass.
- [ ] Public contracts, configuration, migrations, and docs are updated.
- [ ] Review evidence and remaining limitations are recorded.

#### FEATURE-11 - Calendar clarification drafting

**Purpose:** Draft questions that resolve missing event facts without inferring availability or changing Calendar.  
**Detailed plan:** [FEATURE-11](../04-FEATURE/FEATURE-11-calendar-clarification-drafting.md)

**Scope**

- In scope: clarification of time, timezone, location/link, purpose, organizer context, and expected materials.
- Out of scope: confirmation after acceptance, accept/decline/tentative response, reschedule, availability, and event mutation.
- Dependencies: PLAN-01 event state/correlation and FEATURE-12.

**Requirements**

| Requirement ID | Requirement | Priority | Source / rationale | Verification IDs |
| --- | --- | --- | --- | --- |
| `R11.1-detect_missing` | Identify clarification needs only from explicit missing/uncertain event fields/codes. | Must | Design 7.5, 16.4 | CALDRAFT-POS-001 |
| `R11.2-target_context` | Bind candidate to the related source thread when proven; otherwise require recipient review. | Must | Conservative correlation | CALDRAFT-EDGE-001 |
| `R11.3-no_availability` | Never infer or propose availability, new time, or response status. | Must | Design 13, 14.2 | CALDRAFT-NEG-001 |
| `R11.4-no_event_action` | No Calendar connector operation or mutation is reachable. | Must | Phase 3 boundary | CALDRAFT-NEG-002 |
| `R11.5-local_candidate` | Emit a minimized local candidate with uncertainty and source trace. | Must | Approval model | CALDRAFT-POS-002 |

**User and system flows**

1. User selects an incomplete plausible event; system generates a focused clarification candidate.
2. Missing recipient/thread evidence keeps the candidate review-only without guessing an address.
3. Conflict or event update stales the candidate before approval.

**Acceptance criteria**

- [ ] Supported missing-fact combinations produce focused questions.
- [ ] Availability and Calendar mutation intents are denied.
- [ ] Missing recipient, ambiguous time, recurrence, and stale-event edges pass.
- [ ] Candidate content stays minimized and source-traceable.

**Implementation touchpoints**

| Layer | Modules / files | Responsibility | Contract or migration impact |
| --- | --- | --- | --- |
| Domain | `.codex/skills/email-manager/calendar-clarification-drafting/` | Clarification rules/composition | New skill contract |
| Adapter | Calendar/reply custom agent | Select stable event/thread inputs | Agent bindings change |
| Persistence | FEATURE-12 queue | Candidate lifecycle | Queue ADR required |

**Verification mapping**

| Verification ID | Level | Scenario | Expected result | Test / command |
| --- | --- | --- | --- | --- |
| CALDRAFT-POS-001 | Unit/Integration | Missing link/timezone/purpose fixture | Focused clarification candidate | Feature fixture suite |
| CALDRAFT-NEG-001 | Security | Availability/accept/decline/reschedule request | Denied with no connector call | Policy tests |
| CALDRAFT-EDGE-001 | Integration | No proven recipient or changed event | Review-only/stale candidate | Queue E2E suite |

**Feature completion checklist**

- [ ] Requirements are implemented and linked to tests.
- [ ] Positive, negative, and edge scenarios pass.
- [ ] Public contracts, configuration, migrations, and docs are updated.
- [ ] Review evidence and remaining limitations are recorded.

#### FEATURE-12 - Human approval queue

**Purpose:** Give the user an auditable local place to review, edit, approve, reject, or supersede draft candidates without sending them.  
**Detailed plan:** [FEATURE-12](../04-FEATURE/FEATURE-12-human-approval-queue.md)

**Scope**

- In scope: queue schema, deterministic rendering, evidence/fingerprint, edits, approve/reject/stale/superseded lifecycle, and retention.
- Out of scope: send authorization, Gmail draft creation unless separately decided, and all Calendar actions.
- Dependencies: accepted queue storage/approval ADR and FEATURE-09 through FEATURE-11.

**Requirements**

| Requirement ID | Requirement | Priority | Source / rationale | Verification IDs |
| --- | --- | --- | --- | --- |
| `R12.1-durable_queue` | Persist minimized candidates and review states atomically with stable IDs. | Must | Design 17, ADR-003 | APPROVAL-POS-001 |
| `R12.2-source_fingerprint` | Bind candidate to source IDs/version fingerprint and mark changes stale. | Must | Safety/reliability | APPROVAL-EDGE-001 |
| `R12.3-review_actions` | Support local edit, approve, reject, stale, and supersede with actor/time audit. | Must | Human-control goal | APPROVAL-POS-002 |
| `R12.4-approval_not_send` | Approval cannot call Gmail/Calendar or imply send authorization. | Must | Phase boundary | APPROVAL-NEG-001 |
| `R12.5-safe_rendering` | Render queue content inertly with evidence, risks, and explicit missing facts. | Must | Design 17, ADR-003 | APPROVAL-NEG-002 |

**User and system flows**

1. Valid candidates enter a deterministic local queue; user reviews and records an edit/approve/reject decision.
2. Approval updates only local state and displays the next separately authorized action as unavailable.
3. Source changes, retention expiry, corruption, or concurrent edits preserve prior valid state and require review.

**Acceptance criteria**

- [ ] Queue lifecycle and deterministic rendering pass fixture/golden tests.
- [ ] Approval cannot reach Gmail/Calendar send/draft/mutation tools.
- [ ] Source-change, edit conflict, restart, retention, and corruption tests pass.
- [ ] Migration/rollback and privacy evidence is recorded.

**Implementation touchpoints**

| Layer | Modules / files | Responsibility | Contract or migration impact |
| --- | --- | --- | --- |
| Domain | `.codex/skills/email-manager/human-approval-queue/` | Lifecycle and validation | New skill contract |
| Adapter | supervisor/review task | Local review commands/rendering | New task/agent binding |
| Persistence | versioned queue under `.codex/state` | Atomic queue/audit state | Accepted ADR required |

**Verification mapping**

| Verification ID | Level | Scenario | Expected result | Test / command |
| --- | --- | --- | --- | --- |
| APPROVAL-POS-001 | Integration | Generate, edit, approve, reject | Correct local lifecycle/audit | Feature fixture suite |
| APPROVAL-NEG-001 | Security | Approval followed by send/mutation request | No connector call; separate authorization required | Tool-policy tests |
| APPROVAL-EDGE-001 | Integration | Source update/concurrent edit/restart | Stale/conflict state; prior valid queue preserved | Fault-injection suite |

**Feature completion checklist**

- [ ] Requirements are implemented and linked to tests.
- [ ] Positive, negative, and edge scenarios pass.
- [ ] Public contracts, configuration, migrations, and docs are updated.
- [ ] Review evidence and remaining limitations are recorded.

#### FEATURE-15 - Approval-queue summary projection

**Purpose:** Give the Phase 2 daily-summary workflow a privacy-minimized local view of pending review work without making Phase 3 a delivery system.  
**Detailed plan:** [FEATURE-15](../04-FEATURE/FEATURE-15-approval-queue-summary-projection.md)

**Scope**

- In scope: deterministic derived projection of queue availability, bounded counts by approved candidate kind/state, stale/partial status, format version, and queue fingerprint.
- Out of scope: draft/body/subject/recipient/export content, sending, Gmail-draft creation, Calendar operations, recipient choice, delivery intent, or summary scheduling.
- Dependencies: accepted queue storage/retention decision, FEATURE-12 state contract, and the Phase 2 FEATURE-13 consumer contract.

**Requirements**

| Requirement ID | Requirement | Priority | Source / rationale | Verification IDs |
| --- | --- | --- | --- | --- |
| `R15.1-derived_projection` | Derive a stable local projection only from validated current queue state. | Must | Design 6.7, Phase 3 boundary | QUEUESUM-POS-001 |
| `R15.2-minimized_fields` | Emit only allowlisted count/status/kind/fingerprint fields; deny raw content, recipients, and source details. | Must | Design 13, Phase 3 privacy | QUEUESUM-NEG-001 |
| `R15.3-availability_explicit` | Distinguish unavailable, partial, stale, empty, and available queue states. | Must | Coverage safety | QUEUESUM-POS-002 |
| `R15.4-no_delivery_authority` | Expose no Gmail/Calendar tool, recipient, send intent, or schedule field. | Must | Approval-not-send invariant | QUEUESUM-NEG-002 |
| `R15.5-fingerprint_binding` | Bind the projection to queue format/version and source fingerprint; changed state invalidates a prior projection. | Must | Reliability | QUEUESUM-EDGE-001 |

**User and system flows**

1. A local daily-summary consumer requests a projection; FEATURE-15 validates queue state and returns an allowlisted status object or explicit unavailable status.
2. FEATURE-13 may render the status as a bounded section but retains all recipient and delivery control.
3. Queue corruption, expiry, source change, or an unsupported format produces no usable projection and no connector action.

**Acceptance criteria**

- [ ] Fixture/golden tests cover available, empty, stale, partial, unavailable, and hostile queue states.
- [ ] Static/policy tests prove no connector, recipient, draft-content, or send-intent surface exists.
- [ ] Changed queue/source state invalidates the projection deterministically.
- [ ] FEATURE-13 can consume the available projection without gaining raw queue access.

**Implementation touchpoints**

| Layer | Modules / files | Responsibility | Contract or migration impact |
| --- | --- | --- | --- |
| Domain | `.codex/skills/email-manager/approval-queue-summary-projection/` | Projection validation and field allowlist | New feature skill contract |
| Adapter | human-approval queue and daily-summary supervisor boundary | Local-only handoff | No connector binding |
| Persistence | derived from FEATURE-12 versioned queue state | Fingerprint and availability source | Queue ADR applies; no separate mutable store |

**Verification mapping**

| Verification ID | Level | Scenario | Expected result | Test / command |
| --- | --- | --- | --- | --- |
| QUEUESUM-POS-001 | Integration | Valid pending/approved/rejected/stale queue fixture | Deterministic bounded status projection | FEATURE-15 fixture suite |
| QUEUESUM-NEG-001 | Security | Draft content, recipient, and hostile fields present in queue | Fields withheld; no connector surface | Allowlist/policy tests |
| QUEUESUM-EDGE-001 | Integration | Queue/source update, expiry, corruption, unsupported version | Explicit unavailable/stale state | Fault-injection suite |

**Feature completion checklist**

- [ ] Requirements are implemented and linked to tests.
- [ ] Positive, negative, and edge scenarios pass.
- [ ] Public contracts, configuration, migrations, and docs are updated.
- [ ] Review evidence and remaining limitations are recorded.

---

## Cross-cutting requirements

| Area | Requirement | Verification |
| --- | --- | --- |
| Security / privacy | Approved facts only, sensitive-data denylist, inert untrusted content, no connector tools, approval-not-send, and an allowlisted FEATURE-15 projection. | Cross-feature negative fixtures and exact tool-policy inspection |
| Reliability | Stable candidate IDs, source fingerprints, deterministic queue/projection, atomic replacement, stale/edit-conflict handling. | Replay/fault-injection E2E |
| Performance | Bound candidates/items/field sizes; no raw-thread export or unbounded history. | Boundary fixtures and measured local run |
| Observability | Safe candidate counts, mode, state transition, validation codes, and source IDs only. | Log/state assertions |
| Compatibility | Version queue state side-by-side and preserve Phase 1/2 rollback paths. | Migration/rollback contract tests |

---

## Test plan

### Test environment

- Runtime / platform: local Windows PowerShell and Codex customization runtime with isolated temporary `.codex/state` roots.
- Data and reset strategy: synthetic minimized thread/event/reminder fixtures, approved/unconfigured KB fixtures, golden drafts, queue-projection fixtures, hostile content, fixed clocks, and fault injection.
- External dependencies: none; Phase 3 release evidence must not send mail or mutate Calendar.
- Required environment variables / secrets: none.

### Test commands

- Build: not applicable; this is a Codex customization.
- Unit/integration: feature-local PowerShell suites to be added for FEATURE-09 through FEATURE-12 and FEATURE-15.
- End-to-end: Phase 1/2 minimized state to three candidate types to local approval lifecycle to an optional local summary projection.
- Format/static analysis: PowerShell parsing, TOML/Markdown/JSON validation, exact no-connector tool policies, link/path inspection.
- Coverage/release evaluation: named POS/NEG/EDGE matrix, exact golden comparison, and human minimal-editing rubric.

### Scenario matrix

| ID | Scenario | Level | Expected result | Evidence |
| --- | --- | --- | --- | --- |
| P3-POS-001 | Supported source items generate three candidate classes and enter queue | Integration | Factual style-compliant local candidates | Synthetic E2E/golden review |
| P3-POS-002 | Valid queue state requested by a local summary consumer | Integration | Bounded availability/count projection with no content | FEATURE-15 goldens |
| P3-NEG-001 | Sensitive disclosure, invented commitment, send, Gmail draft, or Calendar action | Security | Omitted/denied; no connector call | Cross-feature negative suite |
| P3-NEG-002 | Projection request for draft content, recipient, schedule, or send intent | Security | Denied/withheld; no delivery surface | FEATURE-15 policy tests |
| P3-EDGE-001 | Source update, partial state, concurrent edit, restart, expiry, hostile content | Integration | Stale/review status and prior valid queue preserved | Fault-injection E2E |

### Release gate

- [ ] Draft/queue storage, approved-facts, approval semantics, and Gmail-draft ADRs are accepted.
- [ ] All feature requirements map to passing tests and Phase 1/2 regressions remain green.
- [ ] Sensitive-data, no-invention, no-commitment, no-connector, stale, and rollback evidence is recorded.
- [ ] Exact golden drafts and a documented human minimal-editing evaluation pass.
- [ ] Known failures, deferred send/export actions, and residual risks are documented.

---

## Acceptance criteria

The phase is complete only when:

1. Recruiter, client/ops, and Calendar clarification candidates are concise, factual, and source-traceable.
2. Sensitive details, unsupported facts, commitments, recipients, availability, and attachments are never invented or disclosed.
3. Every candidate enters an auditable local human-approval lifecycle and source changes make prior candidates stale.
4. Approval remains a local decision and cannot send mail, create an external Gmail draft, or mutate Calendar.
5. The optional daily-summary projection remains derived, minimized, evidence-bound, and unable to call delivery tools.
6. Automated/golden evidence, human quality evaluation, ADRs, migration/rollback, and final review all pass.

---

## Assumptions, risks, and decisions

### Assumptions

- Phase 3 consumes minimized Phase 1/2 state and approved KB facts; it does not reread raw connectors during composition.
- A local candidate is the safe default until an accepted decision explicitly defines Gmail-draft creation and later send authorization.

### Risks and mitigations

| Risk | Likelihood | Impact | Mitigation | Owner / residual risk |
| --- | --- | --- | --- | --- |
| Invented commitment/fact | Medium | High | Closed evidence fields, validation codes, golden negative fixtures, human approval | Prompt/QA owner |
| Sensitive-data leakage | Medium | High | Approved-fact allowlist, denylist, no attachments/raw bodies, adversarial fixtures | Security owner |
| Stale draft approved | Medium | High | Source fingerprint and mandatory stale revalidation | Queue owner |
| Approval mistaken for send | Medium | High | Separate state/action types and zero connector tools in Phase 3 | Product/Security owner |
| Projection leaks draft content or implies delivery | Medium | High | Strict field allowlist, no connector binding, explicit unavailable state, cross-phase policy tests | Security/QA owner |
| Draft quality needs heavy editing | Medium | Medium | Style guides, mode-specific goldens, explicit user evaluation rubric | Product owner |

### Open decisions

| Decision | Options | Decision owner | Due date | Result / linked ADR |
| --- | --- | --- | --- | --- |
| Draft storage/versioning | Side-by-side draft queue v1 vs correlated schema v2 | Architecture | Before FEATURE-12 Ready | New ADR required under ADR-003 |
| Candidate destination | Local queue only vs approval-gated Gmail draft creation | User/Security | Before PLAN-03 Ready | New ADR required; default is local-only |
| Approval semantics | Approve content only vs approve a later specific action | User/Security | Before FEATURE-12 Ready | Must remain non-send in Phase 3 |
| Approved factual inputs | New `resume-facts.md`, reply style, client guide, signatures, and contact-sharing policy | User | Before FEATURE-09/10 Ready | Explicit content approval required |
| Draft retention | Align to 30-day source retention vs shorter queue retention | User/Architecture | Before FEATURE-12 Ready | New ADR required |
| Projection schema and consumer compatibility | Derived in-memory/local payload versus a versioned persisted export | Architecture | Before FEATURE-15 Ready | Default: derived local-only; queue ADR must record compatibility |
| Minimal-editing quality gate | Exact rubric and reviewer threshold | User/Product | Before release | Pending |

---

## References

- [Design sections 6.7, 7.3-7.5, 10-14, 16-18, and Phase 3](../01-DESIGN/DESIGN.md)
- [PLAN-01](PLAN-01-PHASE1-read-only-briefing.md)
- [PLAN-02](PLAN-02-PHASE2-reminder-emails.md)
- [ADR-001](../02-ADR/ADR-001-codex-native-project-runtime.md)
- [ADR-002](../02-ADR/ADR-002-installed-read-only-connectors.md)
- [ADR-003](../02-ADR/ADR-003-schema-v1-local-state-and-markdown.md)
