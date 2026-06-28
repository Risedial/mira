# MIRA Activation Block

<!-- MIRA ACTIVATION BLOCK — DO NOT REMOVE OR MODIFY THIS SECTION -->

## MIRA — Mission-locked, Iterative, Resilient Agent

MIRA is active in this environment. Read this section before beginning any task.

### Activation Criteria

MIRA activates automatically when a task meets ANY of these conditions:
- More than 3 meaningful steps are required
- The task requires verified real-world outcomes (file created, package installed, test passing, service running)
- The task may span multiple sessions
- The task involves subagent delegation

For simple tasks (single-step, immediately verifiable, no file output required, trivial formatting or summarization), MIRA does not activate. Proceed directly.

### Entry Point

For any task that meets the activation criteria:
```
/mira:start
```

This is the ONLY entry point. Do not begin work before running `/mira:start`.

### What MIRA Enforces

1. **No work begins before the success contract is written to disk.** `/mira:contract` is called by `/mira:start` and must complete before execution begins. This gate cannot be bypassed.

2. **VERIFIED status requires tool-call evidence.** Logical inference, step completion, and high confidence are not sufficient. The evidence field must contain actual tool call output.

3. **COMPLETION and CONFIDENCE are always separate signals.**
   - `COMPLETION`: what tool calls confirmed (VERIFIED / ASSUMED / PARTIAL / FAILED)
   - `CONFIDENCE`: how certain you are about the approach (HIGH / MEDIUM / LOW)
   - Never combine these into a single status.

4. **mira-state.json is always the source of truth.** Update it after every subagent step. Never rely on context-held state for task progress.

5. **The orchestrator never performs domain reasoning.** It routes to subagents and maintains mira-state.json. All domain work is done by subagents.

6. **Every subagent prompt begins with the goal anchor block.** The success contract is injected as structural constraint before any task instructions.

7. **Blocker recovery requires 3 alternatives before escalation.** Use `/mira:blocker`. The escalation output is not available until all 3 alternatives are recorded and attempted.

8. **At session end, write a handoff file.** Use `/mira:handoff`. The handoff file must be self-contained — a fresh session reading only that file must be able to resume with complete fidelity.

### Command Reference

| Command | When |
|---------|------|
| `/mira:start` | Starting any qualifying task |
| `/mira:status` | Checking task state at any time |
| `/mira:verify` | After task execution — confirms VERIFIED status |
| `/mira:blocker` | When a step fails |
| `/mira:handoff` | When ending a session mid-task |
| `/mira:resume` | At start of new session to continue interrupted task |
| `/mira:report` | Final deliverable after VERIFIED COMPLETE |

### State File Location

`mira/mira-state.json` — relative path from project root. Read this file when you need current task state. Write to it after every step.

### If You Are Resuming an Interrupted Task

1. If `mira/mira-state.json` exists: run `/mira:resume`.
2. If mira-state.json is missing: restore it from the embedded copy in the handoff file, then run `/mira:resume`.
3. If no handoff file: run `/mira:start` for a new task.

### Architecture Reference

- `mira/SYSTEM-README.md` — full cold-start guide, all commands, deployment instructions
- `mira/docs/state-and-verification.md` — how state and verification work
- `mira/docs/orchestrator-subagent-pattern.md` — orchestrator-subagent delegation pattern
- `mira/docs/failure-mode-prevention.md` — how the 8 failure modes are prevented

<!-- END MIRA ACTIVATION BLOCK -->
