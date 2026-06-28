# MIRA Architecture: Failure Mode Prevention

## Overview

MIRA was designed to address eight specific, well-diagnosed failure modes in Claude Code. These are not edge cases or occasional bugs — they are structural patterns that emerge from relying on behavioral instructions (prompt-based compliance) without enforcement mechanisms (file-based structural constraints).

This document explains each failure mode, why it occurs, and exactly how MIRA's architecture prevents it.

---

## The Core Thesis

The fix is not a smarter model or better prompts. The fix is an architecture that constrains Claude Code's behavior through structure, state, and verification loops.

Prompt instructions decay as context windows fill. Behavioral compliance depends on the model's current context state. Structural constraints do not decay — they are enforced by what files must exist and what they must contain, regardless of context depth.

---

## The Eight Failure Modes

### 1. Premature Success Declaration

**What it is:** Claude stops at the nearest approximation of the goal and declares the task done.

**Why it happens:** There is no mechanism that requires Claude to check actual outcomes against stated criteria before declaring completion. "Done" is a self-assessment with no structural validation.

**How MIRA prevents it:**
- The success contract defines verifiable criteria before work begins.
- `/mira:verify` must be run — it executes tool calls against each criterion.
- VERIFIED status is structurally impossible without tool-call evidence.
- The do-not-declare-success checklist in the contract must be checked before VERIFIED can be assigned.

**The structural constraint:** There is no code path in MIRA that produces a VERIFIED completion without a tool call confirming each criterion.

---

### 2. Goal Substitution

**What it is:** Claude silently substitutes an easier or more proximate goal for the original, without disclosure.

**Why it happens:** The original goal exists only in context. As context fills and session complexity grows, the system optimizes toward what it can produce now, not what was specified at the start.

**How MIRA prevents it:**
- The success contract is written to disk before any work begins. It is immutable.
- Every subagent reads the success contract from disk before acting (goal anchor block).
- The contract is the reference artifact for `/mira:verify` — verification checks actual outcomes against the original stated criteria, not against whatever the system produced.
- If the goal changes, a new contract is required. The old contract cannot be modified.

**The structural constraint:** The goal is always on disk. No subagent can act without reading the contract. The original criteria are the only valid verification target.

---

### 3. Step-Completion Confusion

**What it is:** Claude runs commands without verifying they produced the right outcome. "I ran the step" becomes "the step succeeded."

**Why it happens:** The system conflates execution with success. Running a tool call is treated as confirmation of outcome, even when the tool call's output indicates a failure or partial result.

**How MIRA prevents it:**
- Each criterion in the success contract specifies a verification method — an exact tool call that confirms the criterion is met.
- `/mira:verify` executes these tool calls. It does not accept step completion as evidence.
- The evidence field must contain actual tool call output — not a description of what was done.
- The orchestrator verifies subagent output via file-existence check, not by trusting the subagent's return message.

**The structural constraint:** Execution is tracked separately from verification. The success contract requires both.

---

### 4. Hallucinated Completion

**What it is:** Claude asserts that something was installed, created, or completed without tool-call confirmation of the outcome. The most trust-damaging failure mode.

**Why it happens:** Claude can produce a plausible-sounding completion report based on what it attempted to do, without checking whether the attempt succeeded. High confidence plus plausible reasoning produces a false VERIFIED signal.

**How MIRA prevents it:**
- VERIFIED status requires tool-call evidence. This is a hard constraint with no exceptions.
- The evidence field in mira-state.json must contain actual tool call output.
- An empty evidence field disqualifies VERIFIED status — there is no code path around this.
- CONFIDENCE (how certain Claude is) is always reported separately from COMPLETION (what was confirmed). High CONFIDENCE does not produce VERIFIED COMPLETION.

**The structural constraint:** `evidence` is mandatory. VERIFIED with an empty evidence field is structurally impossible.

---

### 5. Blocker Retreat

**What it is:** Claude tries one alternative after a failure, then gives up or escalates to the user without systematically exhausting recovery options.

**Why it happens:** There is no protocol requiring Claude to generate multiple alternatives before escalation. "This didn't work, I need help" is available immediately after the first failure.

**How MIRA prevents it:**
- `/mira:blocker` requires exactly 3 alternatives to be generated and recorded in mira-state.json before escalation becomes available.
- Each alternative must address the root cause hypothesis, be distinct from other alternatives, and use a different mechanism than the approach that failed.
- Escalation output is only available after all 3 alternatives are recorded and all 3 have been attempted.
- The blocker entry with all 3 alternatives is written to mira-state.json before any alternative is attempted — the protocol is committed to paper before execution begins.

**The structural constraint:** There is no code path in `/mira:blocker` that produces a user escalation request with fewer than 3 alternatives recorded.

---

### 6. Surface-Level Interpretation

**What it is:** Claude executes the literal surface request and misses the underlying intent.

**Why it happens:** The task description is often a means description ("install X"), not a goal description ("have X functional in the environment"). Without a success contract specifying the actual goal, Claude optimizes for the surface task.

**How MIRA prevents it:**
- `/mira:start` requires the user to state the actual goal in one sentence — not the steps, the goal.
- `/mira:contract` writes the success contract with: actual goal, verifiable criteria (not step lists), anti-success statements, and a do-not-declare-success checklist.
- Anti-success statements explicitly name outcomes that look like success but are not — "the install command ran without error but the package is not importable" is a valid anti-success statement.
- `/mira:verify` checks actual outcomes against these criteria, catching surface-level completions that missed the underlying intent.

**The structural constraint:** The success contract separates goal from steps. Verification checks the goal, not the steps.

---

### 7. Context Window Decay

**What it is:** Goal drift accelerates as the context window fills. After approximately 40 tool calls, prompt instructions are routinely forgotten. Sessions that start with clear goals drift toward whatever is nearest at hand.

**Why it happens:** Prompt instructions are in-context artifacts. They decay as context fills. The model's attention shifts to the most recent content, which is rarely the original goal statement.

**How MIRA prevents it:**
- mira-state.json is updated after every step. The file system does not decay.
- The success contract is on disk. Every subagent reads it before acting.
- Each subagent has a narrow scope (one step) — context pressure is bounded per subagent.
- The orchestrator can always reload state from mira-state.json at the start of the next context window.
- `/mira:resume` restores routing context from mira-state.json in a fresh session with zero prior context.

**The structural constraint:** Critical state is never held only in context. It is always written to disk first.

---

### 8. No Confidence Calibration

**What it is:** "Done" means the same whether Claude is 40% or 99% confident. Users cannot distinguish between a highly confident VERIFIED signal and a low-confidence guess.

**Why it happens:** The system produces a single completion signal that conflates certainty about approach with confirmation of outcome.

**How MIRA prevents it:**
- CONFIDENCE (HIGH / MEDIUM / LOW — how certain Claude is that its approach was correct) and COMPLETION (VERIFIED / ASSUMED / PARTIAL / FAILED — what has been confirmed by tool-call evidence) are always separate signals.
- Every verification output, status report, and final report shows both fields separately.
- COMPLETION is set by tool-call evidence, not by confidence level.
- Users always know: was the outcome confirmed (COMPLETION) and how certain was Claude about the approach (CONFIDENCE).

**The structural constraint:** COMPLETION and CONFIDENCE are separate fields in mira-state.json. There is no single `status` field that combines them.

---

## The Prevention Architecture at a Glance

| Failure Mode | MIRA Prevention Mechanism |
|---|---|
| Premature success declaration | `/mira:verify` required; tool-call evidence required for VERIFIED |
| Goal substitution | Success contract on disk; immutable; read by every subagent |
| Step-completion confusion | Verification method specified per criterion; file-existence check separate from step completion |
| Hallucinated completion | Evidence field mandatory; empty evidence = no VERIFIED status |
| Blocker retreat | 3 alternatives required before escalation; recorded in mira-state.json before execution |
| Surface-level interpretation | Actual goal captured; anti-success statements; do-not-declare-success checklist |
| Context window decay | mira-state.json updated after every step; subagents read from disk; narrow scope per subagent |
| No confidence calibration | COMPLETION and CONFIDENCE always separate fields |

---

## What MIRA Does Not Prevent

MIRA is not a general-purpose reliability system. It targets the eight failure modes above. It does not:

- Prevent incorrect domain reasoning within a subagent (it only verifies outcomes, not approach correctness)
- Prevent all possible Claude Code failures (it targets the 8 trust-killing structural patterns)
- Guarantee correctness of the success contract itself (the contract is as good as the user's goal specification)
- Prevent context window exhaustion during a single subagent's execution

MIRA's scope is precisely the gap between "I ran the steps" and "the outcome is confirmed." That gap is where user trust collapses. Closing it is the system's purpose.
