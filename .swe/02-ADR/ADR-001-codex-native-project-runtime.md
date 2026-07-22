# ADR-001: Codex-Native Project Runtime

Status: Accepted
Date: 2026-07-21
Related Features: [FEATURE-01](../04-FEATURE/FEATURE-01-gmail-read-only-intake.md), [FEATURE-02](../04-FEATURE/FEATURE-02-calendar-read-only-intake.md), [FEATURE-03](../04-FEATURE/FEATURE-03-local-correlated-state.md), [FEATURE-04](../04-FEATURE/FEATURE-04-markdown-daily-brief.md)

---

## Implementation plan (step-by-step)

- [x] Confirm the repository is a Codex customization workspace, not an application runtime.
- [x] Keep Phase 1 agents, skills, tasks, scripts, knowledge inputs, and generated state under the established project-scoped Codex layout.
- [x] Provide one explicit PowerShell compatibility wrapper that invokes `codex exec` only after a read-only acknowledgement and fails visibly when that CLI surface has no connector plugins.
- [x] Run the synthetic fixture workflow and record feature-level evidence.
- [x] Run a separately authorized live read-only smoke in the signed-in Codex host after ADR-002's connector gate is satisfied.
- [x] Synchronize PLAN-01 and feature readiness/evidence without introducing an application build or unattended schedule.

---

## Context

- The workspace already defines five Phase 1 custom agents under [`.codex/agents/email-manager/`](../../.codex/agents/email-manager/), four reusable skills under [`.codex/skills/email-manager/`](../../.codex/skills/email-manager/), a task prompt at [`.codex/tasks/phase1-read-only-brief.md`](../../.codex/tasks/phase1-read-only-brief.md), and a wrapper at [`.codex/scripts/Invoke-Phase1ReadOnlyBrief.ps1`](../../.codex/scripts/Invoke-Phase1ReadOnlyBrief.ps1).
- [PLAN-01](../03-PLAN/PLAN-01-PHASE1-read-only-briefing.md) requires a runtime, packaging, entry-point, and test-tooling decision before feature readiness.
- Phase 1 must remain local, read-only toward Gmail and Calendar, reviewable, and limited to `.codex/state` writes. There is no application source tree, service host, deployment target, or .NET runtime requirement.
- The goal is a reproducible Codex workflow whose durable behavior is checked into the repository and whose external execution is always initiated by a person.
- Unattended scheduling, background services, reminder delivery, application packaging, and production deployment are non-goals.

---

## Stakeholders (who needs this to be clear)

| Role | What they need to know | Questions this ADR must answer |
| --- | --- | --- |
| Product / Owner | Phase 1 runs only when explicitly started | Does this create autonomous scheduling or external actions? |
| Prompt / Agent Engineering | Stable ownership of agents, skills, task prompts, and support files | Where does durable behavior live and how is it invoked? |
| Security / Operations | Permission boundary and local output location | What can the run read or write, and who starts it? |
| QA | Fixture-first validation and live-smoke gate | What proves the Codex workflow without an app build? |

---

## Decision

Phase 1 will run as a project-scoped Codex customization invoked manually in a signed-in Codex host; it will not introduce an application runtime or unattended scheduler. The PowerShell `codex exec` wrapper is a compatibility entry point, not a promise that a nested CLI process inherits desktop connector plugins.

Key points:

- Custom agents live under `.codex/agents/email-manager/` and are registered in `.codex/config.toml`; reusable workflows and deterministic helpers live under `.codex/skills/email-manager/`.
- `.codex/tasks/`, `.codex/scripts/`, `.codex/kb/`, `.codex/state/`, `.gitignore`, and the root `.agents/plugins/marketplace.json` remain supporting repository assets, not a separately deployed application.
- The supported live entry point is the checked-in Phase 1 task in a signed-in Codex host with the installed Gmail and Google Calendar connectors. `& ./.codex/scripts/Invoke-Phase1ReadOnlyBrief.ps1 -ConfirmReadOnly` remains a fail-closed CLI compatibility probe and records `connector_unavailable` when that process lacks the plugins.
- `workspace-write` is required only for contained `.codex/state` artifacts. Agent and skill instructions prohibit external mutation and writes outside that root.
- Every run requires a human invocation and explicit read-only acknowledgement. Windows Task Scheduler, cron, services, login hooks, and recurring Codex jobs remain outside Phase 1.
- Testing uses skill-local PowerShell tests and synthetic fixtures. There is no build, package, deployment, or .NET test command for this customization workspace.

---

## Diagram

```mermaid
flowchart LR
    Human[Human operator] --> Codex[Signed-in Codex host]
    Codex --> Supervisor[Project-scoped supervisor]
    Supervisor --> Skills[Project-scoped skills]
    Skills --> State[.codex/state]
    Runner[PowerShell CLI compatibility probe] -. fail closed if plugins absent .-> Codex
    Scheduler[Unattended scheduler] -. excluded .-> Codex
```

---

## Alternatives considered

### Option A: Build a standalone .NET, Python, or TypeScript application

- Pros: conventional package, service, and test-host boundaries.
- Cons: duplicates Codex agent/skill orchestration and adds an unnecessary runtime, dependency, and deployment surface.
- Rejected because: Phase 1 is a local Codex customization and its existing contracts are directly executable without an application host.

### Option B: Invoke the supervisor ad hoc without a checked-in task or runner

- Pros: fewer supporting files.
- Cons: weakens repeatability, acknowledgement, sandbox selection, and reviewability.
- Rejected because: the task prompt and wrapper provide a stable, inspectable manual contract.

### Option C: Register an unattended local schedule

- Pros: automatic daily delivery.
- Cons: expands authority, failure handling, credential exposure, and operational ownership.
- Rejected because: scheduled execution and delivery are expressly outside Phase 1.

---

## Consequences

### Positive

- Durable behavior is reviewable beside the repository and reusable from Codex.
- The smallest runtime surface is used: Codex, project-local instructions, and bounded PowerShell helpers.
- Manual initiation makes source access and local mutation visible to the operator.

### Negative / risks

- The workflow depends on a compatible local Codex installation and installed connectors.
- A manual run can be missed or started with unavailable connectors.
- Nested `codex exec` did not inherit the desktop connector plugins during release verification; live use therefore stays in the signed-in host until the CLI exposes those plugins.
- Mitigation: fail visibly with per-source status, preserve partial results, and defer automation until a later approved phase.

---

## Impact

### Code

- Affected modules / services: `.codex/agents/email-manager/`, `.codex/skills/email-manager/`, `.codex/tasks/`, and `.codex/scripts/`; no application modules or services.
- New boundaries / responsibilities: the supervisor sequences skills; deterministic helpers own local JSONL and Markdown writes; the runner only starts the approved task.
- Feature flags / toggles: none. `-ConfirmReadOnly` is a required acknowledgement, not a feature flag.

### Data / configuration

- Data model / schema changes: none in this ADR; ADR-003 owns local state and Markdown containment.
- Config changes: project agent registration remains in `.codex/config.toml`; connector credentials remain outside the repository under ADR-002.
- Backwards compatibility strategy: preserve stable task, agent, skill, and runner paths; incompatible Codex changes require reviewed instruction/runner updates.

### Documentation

- Feature docs to update: PLAN-01 and FEATURE-01 through FEATURE-04 should link this ADR when their readiness records are synchronized.
- Testing docs to update: record fixture and manual-run evidence in the affected feature plans.
- Architecture docs to update: no structural design rewrite is required; this ADR resolves the runtime option already identified by the design and plan.
- `docs/Architecture/Overview.md` updates: not applicable; the repository has no such file.
- Notes for `AGENTS.md`: none; current project-scoped governance and repository-relative-link rules remain valid.

---

## Verification

### Objectives

- Prove the checked-in task resolves the registered supervisor and its four project-local skills.
- Prove the runner refuses execution without `-ConfirmReadOnly`, invokes `codex exec` from the repository root, and selects `workspace-write` only for `.codex/state` output.
- Prove no application build, external mutation, or unattended schedule is required or registered.

### Test environment

- Environment: local Windows PowerShell with a compatible `codex` CLI.
- Data and reset strategy: synthetic skill fixtures and an ignored `.codex/state` root; remove only test-created state after resolving its exact contained path.
- External dependencies: none for fixture validation; installed connectors only for a separately authorized ADR-002 live smoke.

### Test commands

- build: not applicable; there is no application build.
- test: run the local-state and Markdown helper suites listed in ADR-003, then invoke the runner against synthetic/fake intake when that harness is available.
- format: inspect TOML, Markdown, JSON, and PowerShell syntax with repository-available tooling; no formatter is currently mandated.
- coverage: not applicable; record scenario coverage by FEATURE verification IDs.

### New or changed tests

| ID | Scenario | Level (Unit / Int / API / UI) | Expected result | Notes / Data |
| --- | --- | --- | --- | --- |
| ADR001-TST-001 | Runner invoked without acknowledgement | Integration | Stops before `codex exec` | No connector access |
| ADR001-TST-002 | Synthetic Phase 1 task invocation | Integration | One contained state/brief workflow is attempted with visible source status | Synthetic fixtures |
| ADR001-TST-003 | Search repository for scheduler registration | Static | No Phase 1 Task Scheduler, cron, service, or recurring job exists | Config/script inspection |

### Regression and analysis

- Regression suites to run: skill-local suites from ADR-003 and FEATURE-01/FEATURE-02 fixture scenarios.
- Static analysis: validate TOML parsing, PowerShell parsing, Markdown links, and path containment.
- Monitoring during rollout: manual command exit code, per-source status, warning codes, and returned `.codex/state` paths.

---

## Rollout and migration

- Migration steps: use the checked-in task and manual wrapper as the only supported Phase 1 entry point.
- Backwards compatibility: preserve project-local paths and explicit task contract; update callers only through reviewed repository changes.
- Rollback: stop invoking the runner and revert its reviewed customization change; no service, deployment, or schedule must be disabled.

---

## References

- [Design](../01-DESIGN/DESIGN.md)
- [PLAN-01](../03-PLAN/PLAN-01-PHASE1-read-only-briefing.md)
- [Phase 1 task](../../.codex/tasks/phase1-read-only-brief.md)
- [Manual runner](../../.codex/scripts/Invoke-Phase1ReadOnlyBrief.ps1)
- [ADR-002](ADR-002-installed-read-only-connectors.md)
- [ADR-003](ADR-003-schema-v1-local-state-and-markdown.md)

---

## Filing checklist

- [x] File saved under `.swe/02-ADR/ADR-001-codex-native-project-runtime.md`.
- [x] Status reflects the accepted PLAN-01 decision.
- [x] Links to related features, tests, and ADRs are filled in.
- [x] Diagram section contains a Mermaid diagram.
- [x] No design boundary changed; the existing Codex-local boundary is made explicit.
