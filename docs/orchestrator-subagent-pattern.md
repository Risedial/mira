# MIRA Architecture: Orchestrator-Subagent Pattern

## Overview

MIRA separates task execution into two distinct roles: the **orchestrator**, which routes and maintains state; and **subagents**, which perform domain work. This separation is structural, not advisory — the orchestrator is explicitly forbidden from performing domain reasoning or executing work steps directly.

This document explains why this separation exists, how it is enforced, and how information flows between the orchestrator and its subagents.

---

## The Core Problem: Goal Drift

Claude Code's context window fills as a session progresses. As it fills, goal drift accelerates — the original objective is gradually replaced by the nearest approximation that the system can produce at this context depth. The problem is not intelligence; it is architecture. A system that holds the goal only in its context window will eventually lose the goal to context pressure.

MIRA solves this by externalizing the goal. The success contract is written to disk before any work begins. Every subagent reads it from disk before acting. The goal is never held only in memory — it is always retrievable from a file.

---

## The Orchestrator's Role

The orchestrator has exactly three responsibilities:

1. **Read the success contract and route to subagents.** It does not evaluate whether the contract is correct. It does not decide how to solve the task. It routes.
2. **Maintain `mira-state.json`.** After every subagent step, the orchestrator updates `mira-state.json` with the step's completion status. The state file is the orchestrator's only output.
3. **Verify subagent outputs via file-existence check.** The orchestrator confirms that the subagent wrote its expected output file. It does not trust the subagent's return message. If the file does not exist, the orchestrator invokes `/mira:blocker`.

### What the Orchestrator NEVER Does

- **Never performs domain reasoning.** It does not evaluate whether a solution is correct, choose between implementation approaches, or execute work steps.
- **Never executes work steps directly.** All work is delegated to subagents.
- **Never declares success.** Success is declared only by `/mira:verify` through tool-call evidence.

This constraint prevents goal drift at the routing layer. An orchestrator that can reason about domain problems will eventually substitute its own judgment for the success contract. An orchestrator that can only route has no judgment to substitute.

---

## The Subagent Pattern

Each subagent is a scoped Claude Code task (invoked via the Task tool) that:

1. **Begins with the goal anchor block** — the success contract injected as structural constraint.
2. **Does exactly one step.**
3. **Writes its output to a file** — output is on disk, not in the return message.
4. **Writes a JSON status update** — completion and confidence signals before returning.

### The Goal Anchor Block

Every subagent prompt begins with:

```
## GOAL ANCHOR (do not skip — read before acting)
Task: {task_title}
Success Contract: {path_to_contract_file}
You MUST read the success contract before taking any action.
You MUST NOT declare success without a VERIFIED completion status from tool-call evidence.
## END GOAL ANCHOR
```

This is goal anchoring as structural injection, not conversational context. The subagent is not asked to remember the goal — it is required to read it from disk before acting.

### Why File Writes Matter

When a subagent's context closes, its reasoning evaporates. If the subagent returned results only in its return message, that reasoning is gone when the context closes. If the subagent wrote its output to a file, the reasoning is on disk — readable by the orchestrator, embeddable in the handoff file, restorable in a fresh session.

The orchestrator checks for file existence, not return message content. This is the structural enforcement of the write-to-file requirement.

---

## Information Flow

```
/mira:start
    │
    ├─→ /mira:contract (writes contract to disk, updates mira-state.json)
    │
    └─→ Orchestrator
            │
            ├─→ [reads success contract from disk]
            ├─→ [decomposes task into steps, updates mira-state.json]
            │
            ├─→ Subagent 1
            │       ├─ reads goal anchor (success contract from disk)
            │       ├─ does step work
            │       ├─ writes output to file
            │       └─ writes JSON status
            │
            ├─→ [orchestrator: file-existence check]
            ├─→ [orchestrator: updates mira-state.json with step result]
            │
            ├─→ Subagent 2
            │       └─ [same pattern]
            │
            └─→ [all steps complete]
                    │
                    └─→ /mira:verify (checks actual outcomes against contract)
```

### Cross-Subagent State

Subagents do not share context. Subagent 2 does not have access to Subagent 1's reasoning. This is by design — subagent boundaries are context boundaries, and cross-context state must be preserved via file writes.

The orchestrator is the integration point. After each subagent step:
- The subagent's output file is on disk
- mira-state.json records the step's completion status, COMPLETION signal, and CONFIDENCE level
- The next subagent reads mira-state.json (and its relevant predecessor output files) to understand where the task stands

No reasoning that needs to survive context close should exist only in context. It must be written to disk.

---

## The Success Contract as Structural Constraint

The success contract is not a reminder. It is the immutable reference artifact that every subagent reads before acting. It contains:

- The actual goal (one sentence, precise)
- Verifiable success criteria with exact verification methods (tool calls)
- Anti-success statements (what would look like success but is not)
- A do-not-declare-success checklist

The contract is written once, before any work begins. It is not modified during task execution — if the goal changes, a new contract is required. This immutability is what makes the contract a reliable reference: a subagent reading the contract 20 steps into a task is reading the same contract that was written before step 1.

---

## Orchestrator State After Each Step

After every subagent step, the orchestrator updates mira-state.json with:

```json
{
  "orchestrator": {
    "current_step": {n},
    "routing_history": [
      {
        "step_number": {n},
        "subagent_id": "{subagent_id}",
        "completion_status": "VERIFIED|ASSUMED|PARTIAL|FAILED",
        "confidence": "HIGH|MEDIUM|LOW",
        "output_file": "{path_to_output_file}",
        "blocker_count": 0
      }
    ]
  },
  "task": {
    "last_updated": "{iso8601_timestamp}"
  }
}
```

This record is the orchestrator's audit trail. It enables `/mira:status` to report current task state without reading any file other than mira-state.json. It enables `/mira:handoff` to embed the full execution history in the handoff file. It enables `/mira:resume` to restore routing context in a fresh session.

---

## Why This Architecture Prevents Goal Drift

Goal drift occurs when the system loses sight of the original objective and substitutes an easier or more proximate goal. In MIRA's architecture:

1. **The goal is always on disk.** The success contract is not in context — it is a file that every subagent reads before acting.
2. **The orchestrator cannot substitute its judgment.** It routes to subagents. It does not decide what to build.
3. **Each subagent scope is narrow.** One step. One output file. One JSON status. No accumulated context pressure.
4. **Verification is external.** `/mira:verify` checks actual outcomes against the contract's criteria using tool calls. Successful routing is not sufficient for VERIFIED status.

The pattern does not prevent Claude from having incorrect judgment. It prevents incorrect judgment from becoming an undetected substitution that reaches the user as a false VERIFIED signal.
