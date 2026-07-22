# Feature: Markdown Daily Brief

Status: Complete

Links:

- Plan: [PLAN-01](../03-PLAN/PLAN-01-PHASE1-read-only-briefing.md)
- Modules: [markdown-daily-brief](../../.codex/skills/email-manager/markdown-daily-brief/), [daily-briefing-agent](../../.codex/agents/email-manager/daily-briefing-agent.toml), and [email-calendar-supervisor](../../.codex/agents/email-manager/email-calendar-supervisor.toml)
- ADRs: [ADR-001](../02-ADR/ADR-001-codex-native-project-runtime.md), [ADR-002](../02-ADR/ADR-002-installed-read-only-connectors.md), and [ADR-003](../02-ADR/ADR-003-schema-v1-local-state-and-markdown.md)

---

## Implementation plan (step-by-step)

- [x] Accept the Codex-native runtime and contained schema-v1 Markdown decisions; define fixed-clock, output-path, ordering, escaping, status, and atomic replacement contracts.
- [x] Add representative mixed, empty, partial-source, uncertain, hostile-content, malformed-state, nullable-E2E, deterministic, item-limit, and path/write-failure fixtures.
- [x] Implement fixed trusted sections, priority/time ordering, Markdown-safe rendering, safe status derivation, deterministic truncation, and same-directory atomic replacement.
- [x] Add executable golden, partial-source, uncertainty, escaping, deterministic-rerun, malformed-state, item-limit, and path/write-failure checks.
- [x] Run the feature suite and current aggregate Phase 1 regression/security suite.
- [x] Inspect the exact generated golden Markdown and verify byte-equivalent rerendering.
- [x] Synchronize this feature and PLAN-01 with implementation evidence and residual limitations.

---

## Purpose

Produce a concise, trustworthy local daily brief that surfaces urgent mail, opportunities, upcoming events, conflicts, low-quality noise, and uncertainty without sending or publishing anything.

---

## Stakeholders (who needs this to be clear)

| Role | What they need from this spec |
| --- | --- |
| Product / Owner | Useful sections, ordering, traceability, uncertainty, and an inspected exact artifact. |
| Agent Engineering | Schema-v1 briefing input, deterministic ordering, escaping, status derivation, atomic write, and path safety. |
| Security / Operations | Contained output, safe logs/results, prior-artifact preservation, and no external delivery. |
| QA | Executable golden, empty, partial, hostile, malformed, deterministic, limit, and filesystem-failure fixtures. |

---

## Scope

### In scope

- Local Markdown with coverage, urgent items, conflicts, calendar, active opportunities, recruiter review, low-quality digest, and uncertainty sections.
- Safe source trace, why-it-matters, suggested next action, confidence/risk fields when available, explicit source status, deterministic ordering/truncation, and atomic replacement.

### Out of scope

- Emailing, uploading, publishing, or otherwise delivering the brief externally.
- Connector reads, reminder delivery, response drafts, interactive UI, weekly summaries, and calendar/mail mutation.
- Production deployment or unattended scheduling.

---

## Business Rules

- `R4.1-render_sections`: render the fixed Phase 1 section set; urgent/conflicted items precede other work and every empty section has an explicit state.
- `R4.2-trace_sources`: actionable items carry safe source identity and available rationale, suggested action, confidence, and risk flags without raw sensitive content.
- `R4.3-expose_uncertainty`: partial/failed/missing/contradictory source status and uncertain classifications are prominent and never presented as complete/certain.
- `R4.4-render_safely`: encode/escape untrusted strings so headings, links, HTML, and instruction-like content cannot alter trusted Markdown structure.
- `R4.5-deterministic_output`: equivalent schema-v1 state and fixed date produce byte-equivalent content/order; replacement is atomic and path-contained.

---

## User Flows

### Primary flows

1. The renderer reads canonical FEATURE-03 schema-v1 state.
2. It derives a safe overall/source status, selects bounded items, sorts deterministically, escapes display data, and renders trusted sections.
3. It validates the requested `.md` target beneath `.codex/state/daily-briefs` and atomically replaces that target.
4. It returns only safe status, warning codes, counts, and a contained relative path.

### Edge cases

- No actionable items render explicit empty states, date, and coverage.
- One source failed/partial/missing renders available data plus a prominent warning.
- Invalid or contradictory source status derives a conservative safe status and warning code.
- Hostile Markdown/HTML is inert display text and cannot create trusted headings/actions.
- Same state/date rerender is byte-equivalent with no temporary artifact.
- Traversal or injected pre-replace failure preserves the prior complete brief.

---

## System Behaviour

- Entry point: [New-MarkdownDailyBrief.ps1](../../.codex/skills/email-manager/markdown-daily-brief/scripts/New-MarkdownDailyBrief.ps1), invoked through the daily-brief skill/agent and manual Phase 1 workflow.
- Reads from: `.codex/state/correlated/v1/records.jsonl` beneath the exact caller-supplied state root.
- Writes to: only caller-selected `.md` files beneath `.codex/state/daily-briefs`.
- Side effects: one contained atomic Markdown replacement; no connector/network/send/publish action.
- Idempotency: fixed date, canonical state, stable ordering, bounded item limit, and atomic replacement.
- Error handling: invalid path fails before write; malformed lines and incomplete status remain warnings where safe; write failure preserves prior output.
- Security: trusted headings are fixed, source values are escaped/encoded, source IDs are validated, and raw bodies/secrets are omitted.
- Performance: item limits are bounded and deterministic; representative-volume time/memory budgets remain unmeasured.
- Observability: safe source/run status, counts, warning codes, duration, and contained relative output path only.

---

## Diagrams

```mermaid
flowchart LR
    S[Schema-v1 correlated state] --> V[Validate and derive status]
    V --> O[Select and order]
    O --> E[Escape untrusted display data]
    E --> W[Atomic contained Markdown]
```

---

## Verification

Local implementation, E2E handoff, security, filesystem, and visual-text inspection are complete. No live connector or external delivery is required by this feature.

### Test environment

- Local Windows PowerShell with fixed-date synthetic schema-v1 state under per-test temporary `.codex/state` roots.
- Reviewed golden Markdown plus empty, partial, hostile, malformed, nullable, and filesystem fixtures.
- No Gmail/Calendar connector call and no external send, upload, or publish action.

### Test commands and evidence

- Feature suite: `powershell -NoProfile -ExecutionPolicy Bypass -File .codex/skills/email-manager/markdown-daily-brief/scripts/Test-MarkdownDailyBrief.ps1`
  - Result: `Markdown daily brief verification passed: 15 tests.`
- Aggregate suite: `powershell -NoProfile -ExecutionPolicy Bypass -File .codex/scripts/Test-Phase1Customizations.ps1`
  - Current green evidence: 119 structural checks, Gmail 15/15, Calendar 17/17, State 18/18, and Brief 15/15.
- Build/format/coverage: not applicable as separate gates; PowerShell parsing, skill structure, fixture parsing, exact golden comparison, security, determinism, and containment are executable assertions.

### Test flows

| ID | Level | Verified result |
| --- | --- | --- |
| BRIEF-POS-001 | Integration | Mixed sections and ordering match the exact golden Markdown. |
| BRIEF-POS-002 | Unit | Safe source, rationale, next action, confidence, and risks render when available. |
| BRIEF-POS-003 | Integration | Same state/date renders byte-equivalent output and atomically replaces the same target. |
| BRIEF-NEG-001 | Unit | Missing source identity remains explicit and is not fabricated. |
| BRIEF-NEG-002 | Integration | Failed/partial source yields a prominent warning while available data remains useful. |
| BRIEF-NEG-003 | Security | Hostile headings, links, HTML, and instructions remain inert. |
| BRIEF-EDGE-001 | Integration | Empty state renders date, coverage, and explicit empty sections. |
| BRIEF-EDGE-002 | Integration | Traversal and injected write failure preserve the prior artifact and leave no partial files. |
| BRIEF-EDGE-003 | Unit | Deterministic item limit renders an exact omitted count. |

### E2E and inspection evidence

- [x] Intake adapter -> schema-v1 commit -> Markdown render preserves nullable uncertainty and partial Calendar coverage.
- [x] A deterministic `Later Upcoming` section surfaces the second-next calendar date reached by a rolling 48-hour window started late in the day.
- [x] All-day date semantics remain unshifted in the rendered brief.
- [x] Malformed state lines surface warning codes while valid records still render.
- [x] Invalid, missing, and contradictory run/source status values derive conservative safe displays.
- [x] Exact golden file `fixtures/golden/daily-brief-2026-07-21.md` was inspected after the passing comparison.
- [x] Repeated rendering was byte-compared and temporary/backup artifacts were checked absent.
- [x] External send, upload, publication, and schedule registration were not performed.

---

## Definition of Done

- [x] `R4.1-render_sections` through `R4.5-deterministic_output` are implemented and mapped to executable checks.
- [x] Mixed, empty, partial, uncertain, hostile, malformed, deterministic, limit, traversal, and write-failure scenarios pass.
- [x] Static structure, privacy, path containment, atomic replacement, and prior-artifact preservation pass.
- [x] The exact generated golden Markdown was inspected and performs no external delivery.
- [x] Fixture intake-to-state-to-brief E2E passes; PLAN-01 evidence and limitations are synchronized.

### Residual risks

- Representative-volume rendering performance is not benchmarked, although item limits are bounded.
- Local ignored briefs have no automatic backup, delivery, or cross-device synchronization.
- Live connector data quality is outside this completed renderer feature and remains gated by FEATURE-01/02 smoke verification.

---

## References

- [Design](../01-DESIGN/DESIGN.md)
- [Brief skill](../../.codex/skills/email-manager/markdown-daily-brief/SKILL.md)
- [Brief contract v1](../../.codex/skills/email-manager/markdown-daily-brief/references/brief-contract-v1.md)
- [Golden Markdown](../../.codex/skills/email-manager/markdown-daily-brief/fixtures/golden/daily-brief-2026-07-21.md)
- [Feature test](../../.codex/skills/email-manager/markdown-daily-brief/scripts/Test-MarkdownDailyBrief.ps1)
