# MIRA

**Mission-scoped Intelligent Reasoning Agent** — A structured task execution system for Claude Code that turns vague goals into verified outcomes through parallel subagent orchestration.

---

## Overview

MIRA transforms Claude Code from a conversational assistant into a self-directing, self-verifying execution system. Instead of relying on behavioral instructions that decay as context windows fill, MIRA enforces its rules through structural constraints: a contract written to disk before any work begins, file-based state that persists across sessions, and verification gates that require tool-call evidence before any outcome can be declared complete.

The system is contract-first by design. Before a single line of work is executed, `/mira:start` articulates the raw user input into a structured goal block, then writes an immutable success contract to disk. Every subagent that executes work must read this contract before acting. The orchestrator never performs domain reasoning — it routes to subagents and verifies that expected files exist on disk. Completion is not a return message. It is a file.

MIRA is subagent-orchestrated throughout. Verification spawns parallel per-criterion subagents. Execution groups steps into parallel rounds by dependency order. Blocker recovery runs a dedicated research subagent before generating alternatives. The synthesis subagent produces the final verdict. At no point does the orchestrator infer, assume, or shortcut — every signal it trusts is a file it can read.

---

## Architecture

```
User input -> /mira:start
  |
  +-- Phase 0: CLAUDE.md Self-Injection
  |     Reads {CLAUDE_GLOBAL}/skills/mira/CLAUDE.md and treats it as the
  |     governing system context for the session. Ensures mira enforcement
  |     rules are active regardless of which project the user is working in.
  |
  +-- Phase 1: Articulate Subagent
  |     Spawns a subagent that reads the bundled articulate skill and
  |     transforms raw user input into a structured goal block. Writes
  |     output to mira/articulated-goal.md. Parent verifies file exists
  |     on disk before proceeding (return message not trusted).
  |
  +-- /mira:contract
  |     Writes the success contract to mira/contracts/{task_id}-contract.md.
  |     Each criterion must have a tool-call verification method. After writing,
  |     spawns a post-contract validation subagent that scores each criterion
  |     for verifiability, unambiguity, and goal-mapping. Gate opens only at
  |     HIGH confidence (95%+). MEDIUM/LOW triggers one targeted clarification,
  |     contract revision, and re-validation.
  |
  +-- Execution: Parallel Round Model
  |     Steps are grouped into rounds by dependency order.
  |     All steps in a round are spawned simultaneously as parallel Agent calls.
  |     Every worker prompt begins with a GOAL ANCHOR block containing the
  |     full articulated goal, step ID, success contract path, and hard
  |     MUST-write / MUST-NOT-declare-success instructions.
  |     After each round: file-existence check for every step's output_file.
  |     One-time re-spawn with CRITICAL prefix for any missing file.
  |     /mira:blocker invoked for any step that fails after re-spawn.
  |
  +-- /mira:verify
        Spawns N parallel per-criterion verification subagents simultaneously.
        Each writes mira/verify/{task_id}/criterion-N.json with evidence.
        Synthesis subagent reads all criterion files and produces
        mira/verify/{task_id}/synthesis.md with the final verdict:
        VERIFIED | PARTIAL | NOT_ACHIEVED, and confidence HIGH | MEDIUM | LOW.
```

---

## Commands

| Command | Description |
|---------|-------------|
| `/mira:start` | Entry point. Injects CLAUDE.md, runs articulate subagent, orchestrates full pipeline |
| `/mira:contract` | Writes verifiable success contract; validation subagent gates at HIGH confidence |
| `/mira:verify` | Spawns parallel per-criterion verification subagents; synthesis produces final verdict |
| `/mira:blocker` | Research subagent investigates failure; generates 3 structured alternatives in sequence |
| `/mira:handoff` | Generates self-contained session handoff for context continuity across sessions |
| `/mira:resume` | Resumes from saved state; reads mira-state.json to reconstruct full task context |
| `/mira:status` | Reports current task state, COMPLETION signal, CONFIDENCE signal, and active blockers |
| `/mira:report` | Final completion report produced after /mira:verify returns VERIFIED |

---

## Subagent Architecture

Every major decision in MIRA is verified by a dedicated subagent before the pipeline proceeds. This is not a stylistic choice — it is a structural guarantee.

**Articulate subagent (Phase 1 of /mira:start):** Raw user input is never fed directly to contract generation. The articulate subagent transforms any input — brain dump, rough notes, scattered requirements — into a structured goal block with a precise end-state declaration, explicit bug and feature decomposition, exact file paths, and hard constraints. Only structured input produces verifiable contract criteria.

**Post-contract validation subagent (/mira:contract Step 4):** After writing the contract, a validation subagent reads it and scores every criterion for three properties: verifiability (can it be confirmed by a tool call?), unambiguity (could two people read it differently?), and goal-mapping (does it trace to a stated requirement?). The gate does not open until all criteria pass at HIGH confidence. This prevents execution from beginning against a contract that cannot be verified.

**Parallel per-criterion verification subagents (/mira:verify):** All N criterion subagents are spawned simultaneously in a single message. Each investigates exactly one criterion using the tool calls specified in the contract and writes its findings to a JSON file. The orchestrator does not read return messages — it Globs for the output files.

**Synthesis subagent (/mira:verify Step 1b):** One synthesis subagent reads all criterion JSON files and produces a single synthesis.md with the consolidated verdict. The orchestrator reads one file to determine the final COMPLETION and CONFIDENCE signals. This keeps the orchestrator as a router, not a reasoner.

**Research subagent (/mira:blocker Step 2):** Before generating alternatives, a research subagent investigates the failure: reads files the failed step was supposed to touch, greps for related patterns, checks system state, and reads prior blocker entries. All three alternatives must cite specific findings from the research JSON. This prevents alternatives from being naive retries of the failed approach.

**Parallel execution rounds (/mira:start Step 6):** Steps with no mutual dependencies are grouped into rounds and spawned simultaneously. Every worker prompt begins with a GOAL ANCHOR block that contains the full articulated goal, the step ID, the success contract path, and explicit instructions: write the output file before returning, do not declare success without writing the status file. After each round, file existence is the only signal the orchestrator trusts.

**One-time re-spawn with CRITICAL prefix:** If an expected file is missing after a subagent returns, the orchestrator re-spawns exactly once with "CRITICAL: write {file} before returning" prepended. This gives each subagent one recovery attempt without creating infinite retry loops.

---

## Installation

### Quick install (recommended)

**Windows (PowerShell):**
```powershell
# Clone or download the repo, then run:
.\install.ps1
```

**Mac/Linux:**
```bash
# Clone or download the repo, then run:
chmod +x install.sh && ./install.sh
```

The install scripts perform a two-part copy:
1. Skill files → `~/.claude/skills/mira/` (patterns, templates, docs, bundled articulate skill)
2. Command files → `~/.claude/commands/mira/` (the 8 slash commands Claude Code registers)

### Manual install

Claude Code registers global slash commands from `~/.claude/commands/`, not from skill subdirectories. Both parts are required.

**Windows (PowerShell):**
```powershell
# Part 1: copy skill files
$src = "path\to\mira"
Copy-Item -Path $src -Destination "$env:USERPROFILE\.claude\skills\mira" -Recurse -Force

# Part 2: copy command files so Claude Code can find them
$cmdSrc = "$src\.claude\commands\mira"
$cmdDst = "$env:USERPROFILE\.claude\commands\mira"
New-Item -ItemType Directory -Path $cmdDst -Force | Out-Null
Copy-Item -Path "$cmdSrc\*" -Destination $cmdDst -Force
```

**Mac/Linux:**
```bash
# Part 1: copy skill files
cp -r path/to/mira ~/.claude/skills/mira

# Part 2: copy command files so Claude Code can find them
mkdir -p ~/.claude/commands/mira
cp path/to/mira/.claude/commands/mira/* ~/.claude/commands/mira/
```

Once both parts are in place, `/mira:start` and all other `/mira:*` commands are available in any Claude Code session.

**No other dependencies required.** The bundled articulate skill lives at `skills/mira/skills/articulate/SKILL.md` inside the mira directory. The system self-locates CLAUDE.md and the articulate skill at runtime using platform-specific path resolution.

---

## Usage

```
/mira:start your goal here
```

What happens, step by step:

1. **Phase 0 — CLAUDE.md injection.** MIRA reads its own CLAUDE.md from the global skill directory and treats it as the governing system context. The eight enforcement rules become active: contract-first gate, tool-call evidence required for VERIFIED, orchestrator-only routing, and so on.

2. **Phase 1 — Articulate subagent.** Your input is passed to a dedicated subagent that reads the bundled articulate skill and transforms your raw text into a structured goal block. The result is written to `mira/articulated-goal.md`. The parent verifies the file exists on disk before reading it.

3. **Triage.** The structured goal block is evaluated for MIRA suitability. Simple tasks (single-step, immediately verifiable, no file output) proceed without MIRA overhead. Tasks with more than 3 meaningful steps, required real-world verification, or multi-session scope activate the full pipeline.

4. **/mira:contract.** A success contract is written to `mira/contracts/{task_id}-contract.md`. Every criterion includes the tool call that will verify it. A post-contract validation subagent gates the pipeline — work does not begin until all criteria pass at HIGH confidence.

5. **Step planning.** The task is decomposed into discrete steps grouped into parallel rounds. A `step-plan.json` is written with dependencies, output files, and status fields for every step.

6. **Parallel execution.** Each round spawns all its steps simultaneously. Every worker begins with a GOAL ANCHOR block. After each round, file existence is confirmed for every step before the next round begins.

7. **/mira:verify.** Parallel per-criterion verification subagents run against the success contract. The synthesis subagent produces the final verdict. The result is VERIFIED, PARTIAL, or NOT_ACHIEVED — each with a separate CONFIDENCE signal (HIGH, MEDIUM, or LOW).

---

## File Structure

```
mira/
+-- CLAUDE.md                          -- Activation block: system rules and command reference
+-- README.md                          -- This file
+-- SYSTEM-README.md                   -- Cold-start guide for fresh Claude sessions
+-- .claude/
|   +-- commands/
|       +-- mira/
|           +-- start.md               -- /mira:start (entry point, phases 0-1, parallel rounds)
|           +-- contract.md            -- /mira:contract (contract writing + validation subagent)
|           +-- verify.md              -- /mira:verify (parallel subagents + synthesis)
|           +-- blocker.md             -- /mira:blocker (research subagent + 3 alternatives)
|           +-- handoff.md             -- /mira:handoff
|           +-- resume.md              -- /mira:resume
|           +-- status.md              -- /mira:status
|           +-- report.md              -- /mira:report
+-- skills/
|   +-- articulate/
|       +-- SKILL.md                   -- Bundled articulate skill (brain dump -> structured goal)
+-- patterns/
|   +-- install.md                     -- Pattern for installation tasks
|   +-- research.md                    -- Pattern for research tasks
|   +-- codegen.md                     -- Pattern for code generation tasks
|   +-- multipart.md                   -- Pattern for multi-session tasks
+-- templates/
|   +-- success-contract.md            -- Contract file template
|   +-- subagent-prompt.md             -- Subagent prompt template with GOAL ANCHOR
|   +-- blocker-analysis.md            -- Blocker entry template
|   +-- handoff-file.md                -- Handoff document template
|   +-- status-report.md               -- Status output template
|   +-- mira-state-schema.md           -- Annotated schema for mira-state.json
+-- docs/
    +-- state-and-verification.md      -- How mira-state.json and /mira:verify work
    +-- orchestrator-subagent-pattern.md -- Orchestrator-subagent delegation pattern
    +-- failure-mode-prevention.md     -- How MIRA prevents the 8 failure modes
```

Runtime artifacts written during task execution (not part of the installed system):

```
mira/
+-- mira-state.json                    -- Source of truth for all task state
+-- articulated-goal.md                -- Output of the articulate subagent
+-- contracts/
|   +-- {task_id}-contract.md          -- Immutable success contract
|   +-- {task_id}-validation.json      -- Post-contract validation subagent output
+-- verify/
|   +-- {task_id}/
|       +-- criterion-1.json           -- Per-criterion verification evidence
|       +-- criterion-2.json
|       +-- synthesis.md               -- Final verdict from synthesis subagent
+-- blockers/
    +-- {task_id}/
        +-- {blocker_id}-research.json -- Blocker research subagent findings
```

---

## Design Principles

- **Contracts before work.** No step executes without a written, validated success contract on disk. The contract is immutable once written. If requirements change, a new contract is required.

- **Files, not messages.** The only completion signal the orchestrator trusts is a file it can read. Return messages from subagents are not trusted. Every subagent receives explicit instructions to write its output file before returning.

- **Orchestrators route; subagents work.** The orchestrator never performs domain reasoning. It routes to subagents, checks for output files, and updates mira-state.json. All domain knowledge lives in subagents.

- **Parallel where possible.** Execution groups independent steps into rounds and spawns them simultaneously. Verification spawns all per-criterion subagents simultaneously. The system minimizes sequential bottlenecks without sacrificing verification integrity.

- **Evidence over inference.** VERIFIED status requires actual tool-call output in the evidence field. High confidence, logical inference, and step completion are not sufficient. The evidence field is mandatory — an empty field disqualifies VERIFIED status with no exceptions.

- **COMPLETION and CONFIDENCE are always separate.** COMPLETION describes what tool calls confirmed (VERIFIED / PARTIAL / ASSUMED / FAILED). CONFIDENCE describes how certain the approach was (HIGH / MEDIUM / LOW). They are never combined into a single status. A task can be VERIFIED at LOW confidence or ASSUMED at HIGH confidence.

- **Recovery before escalation.** When a step fails, /mira:blocker runs a research subagent to investigate, then generates exactly 3 distinct alternatives ordered by likelihood of success. The escalation path to the user is not available until all 3 alternatives are recorded in mira-state.json and all 3 have been attempted.

- **Self-contained deployment.** The articulate skill is bundled inside the mira directory. No external dependencies. The system self-locates its own CLAUDE.md at runtime using platform-specific path resolution.
