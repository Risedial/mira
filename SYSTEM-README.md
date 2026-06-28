# MIRA System README — Cold-Start Activation Guide

This file enables a fresh Claude Code session to activate and use MIRA with zero prior context. Read this file and nothing else to get started.

---

## What is MIRA?

MIRA (Mission-locked, Iterative, Resilient Agent) is a folder-based architecture that transforms Claude Code into a self-directing, self-verifying, goal-persistent agent. It replaces behavioral instructions (which decay as context windows fill) with structural constraints (enforced by file system state).

MIRA prevents eight structural failure modes in Claude Code: premature success declaration, goal substitution, step-completion confusion, hallucinated completion, blocker retreat, surface-level interpretation, context window decay, and absent confidence calibration.

It does this through three mechanisms:
1. A **success contract** written to disk before any work begins — an immutable reference that every subagent reads before acting.
2. **File-based state** (`mira-state.json`) updated after every step — the source of truth for task progress, never Claude's context window.
3. **Verification gates** that require tool-call evidence before any criterion can be marked VERIFIED.

---

## First Command: Always `/mira:start`

For any new task, run:
```
/mira:start
```

This is the single entry point. It will:
1. Triage whether your task warrants full MIRA overhead (simple tasks proceed without it)
2. Ask you one question: what is the actual goal?
3. Write a success contract to disk
4. Plan and execute the task via orchestrator and subagents
5. Run `/mira:verify` when complete

You will not be asked for input again during the task.

---

## The Full Command Suite

| Command | Purpose | When to Use |
|---------|---------|-------------|
| `/mira:start` | Entry point for any new task | Starting any new task |
| `/mira:contract` | Write success contract to disk | Called by `/mira:start` — rarely called directly |
| `/mira:verify` | Check actual outcomes against contract criteria | After task execution to confirm VERIFIED status |
| `/mira:status` | Report current task state and check state file integrity | Any time you want to know where the task stands |
| `/mira:blocker` | Systematic failure recovery — generates 3 alternatives | When a step fails; also called automatically by orchestrator |
| `/mira:handoff` | Write self-contained handoff file at session end | When ending a session mid-task |
| `/mira:resume` | Resume from last verified checkpoint | At the start of a new session to continue an interrupted task |
| `/mira:report` | Final completion report against success contract | After `/mira:verify` reports VERIFIED COMPLETE |

---

## Folder Structure

```
mira/
├── SYSTEM-README.md          ← this file
├── README.md                 ← user-facing overview
├── CLAUDE.md                 ← activation block (global deployment)
├── mira-state.json           ← source of truth for all task state
├── .claude/
│   └── commands/
│       └── mira/
│           ├── start.md      ← /mira:start
│           ├── contract.md   ← /mira:contract
│           ├── verify.md     ← /mira:verify
│           ├── status.md     ← /mira:status
│           ├── blocker.md    ← /mira:blocker
│           ├── handoff.md    ← /mira:handoff
│           ├── resume.md     ← /mira:resume
│           └── report.md     ← /mira:report
├── contracts/                ← success contract files (written by /mira:contract)
├── handoffs/                 ← handoff files (written by /mira:handoff)
├── patterns/
│   ├── install.md            ← pattern for installation tasks
│   ├── research.md           ← pattern for research tasks
│   ├── codegen.md            ← pattern for code generation tasks
│   └── multipart.md          ← pattern for multi-session tasks
├── templates/
│   ├── success-contract.md   ← template for writing contracts
│   ├── subagent-prompt.md    ← template for scoped subagent prompts
│   ├── blocker-analysis.md   ← template for blocker entries
│   ├── handoff-file.md       ← template for handoff documents
│   ├── status-report.md      ← template for status output
│   └── mira-state-schema.md  ← annotated schema for mira-state.json
└── docs/
    ├── state-and-verification.md       ← how mira-state.json and /mira:verify work
    ├── orchestrator-subagent-pattern.md ← how orchestrator-subagent delegation works
    └── failure-mode-prevention.md      ← how MIRA prevents the 8 failure modes
```

---

## Typical Task Flow

```
/mira:start
  └── user answers one question: "what is the actual goal?"
      └── /mira:contract writes success contract to disk
          └── orchestrator plans steps, routes to subagents
              └── each subagent: reads contract → does one step → writes output file → writes JSON status
                  └── orchestrator: verifies file exists, updates mira-state.json
                      └── /mira:verify checks actual outcomes against contract criteria
                          └── /mira:report produces final completion report
```

If a step fails at any point: `/mira:blocker` generates 3 alternatives and executes them in sequence.
If the session ends mid-task: `/mira:handoff` writes a self-contained file. Resume with `/mira:resume` in the next session.

---

## Resuming an Interrupted Task

If you are resuming a task that was interrupted (session ended, context window exhausted, or handoff received):

1. If `mira/mira-state.json` exists: run `/mira:resume` immediately.
2. If `mira-state.json` is missing but a handoff file exists: restore mira-state.json from the embedded copy in the handoff file, then run `/mira:resume`.
3. If neither exists: the task cannot be resumed. Run `/mira:start` to begin a new task.

`/mira:resume` will show you exactly where the task left off and what the next step is.

---

## Key Concepts

**COMPLETION vs CONFIDENCE** — always separate signals:
- `COMPLETION`: what has been confirmed by tool-call evidence (VERIFIED / ASSUMED / PARTIAL / FAILED)
- `CONFIDENCE`: how certain Claude is that the approach was correct (HIGH / MEDIUM / LOW)
- VERIFIED requires tool-call evidence. High CONFIDENCE is not sufficient.

**Success Contract** — written before work begins, immutable after writing:
- Contains the actual goal, verifiable criteria with tool-call verification methods, anti-success statements, and a do-not-declare-success checklist
- Every subagent reads the contract before acting
- If the goal changes mid-task, a new contract is required

**mira-state.json** — the source of truth:
- Updated after every subagent step
- Never held only in context — always on disk
- Read by every command that needs current task state

**Relative paths throughout** — all MIRA files use relative paths from the project root. No hardcoded machine or OS paths.

---

## Deployment

**Project-level** (scoped to one project):
- Place the `mira/` folder in the project root
- Commands accessible via `/mira:` from within that project

**Global** (default for all Claude Code sessions):
- Copy `mira/CLAUDE.md` content to `{CLAUDE_GLOBAL}/CLAUDE.md`
  (`{CLAUDE_GLOBAL}` = `~/.claude` on Mac/Linux, `%USERPROFILE%\.claude` on Windows)
- MIRA activates automatically for qualifying tasks (more than 3 meaningful steps, verified real-world outcomes required, or multi-session span)

---

## Checking Task Status

At any time, run `/mira:status` to see:
- Current task ID and progress
- COMPLETION and CONFIDENCE signals
- State file integrity check
- Active blockers
- Handoff file location (if written)

This command is read-only. It never modifies mira-state.json.
