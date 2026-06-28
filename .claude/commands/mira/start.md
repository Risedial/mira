# /mira:start — Entry Point for Any New MIRA Task

## Purpose
Entry point for any new task. This is the only point of interactive user confirmation. Routes to /mira:contract then to orchestrator execution.

## Usage
```
/mira:start
```
Then describe the task when prompted.

## Protocol

---

### Phase 0 — CLAUDE.md Self-Injection

<!-- WHY THIS PHASE EXISTS:
     CLAUDE.md lives in the skill directory, not the project directory. When mira is
     installed globally (under {CLAUDE_GLOBAL}/skills/mira/), the project-level CLAUDE.md
     belongs to whatever project the user is working in — it is unrelated to mira. Without
     this injection, the mira system rules (no work before contract, VERIFIED requires
     tool-call evidence, etc.) are NOT active unless the user has also copied mira's
     CLAUDE.md into their project root. This injection ensures the mira system rules are
     always active regardless of which project the user is working in. -->

**Before doing anything else**, locate and read the mira CLAUDE.md:

1. Resolve the mira skill directory path:
   - On Windows: `%USERPROFILE%\.claude\skills\mira\CLAUDE.md`
     (PowerShell: `$env:USERPROFILE + "\.claude\skills\mira\CLAUDE.md"`)
   - On Mac/Linux: `~/.claude/skills/mira/CLAUDE.md`
   - In this document, `{CLAUDE_GLOBAL}` refers to `$env:USERPROFILE\.claude` (Windows) or `~/.claude` (Mac/Linux).

2. Read the full file at `{CLAUDE_GLOBAL}/skills/mira/CLAUDE.md` using the Read tool.

3. Treat the entire contents of that file as the **governing system context** for this session. All enforcement rules described in CLAUDE.md (contract-first gate, VERIFIED via tool-call evidence, orchestrator-only routing, etc.) are now active.

4. Do NOT skip this phase even if a CLAUDE.md exists in the current project directory. The project CLAUDE.md is not the mira system context.

---

### Phase 1 — Articulate-First Pipeline

<!-- WHY THIS PHASE EXISTS:
     Raw user input is often ambiguous, incomplete, or scattered. Feeding a raw brain dump
     directly into contract generation produces vague criteria that cannot be tool-call
     verified. The articulate skill transforms any input — however rough — into a structured
     goal block with a precise end-state declaration, explicit bug/feature decomposition,
     exact file paths, and hard constraints. Only after this transformation does the input
     have enough precision to produce a meaningful success contract.

     The articulate skill is bundled at {CLAUDE_GLOBAL}/skills/mira/skills/articulate/SKILL.md
     so no external skill installation is required. -->

**After Phase 0 completes**, run the articulate pipeline before any contract work:

1. Resolve the session directory. Mira state lives at `mira/mira-state.json` relative to the project root. The articulated goal block is written to the same directory:
   - `mira/articulated-goal.md`

2. Spawn a subagent with the following instructions:

   ```
   ARTICULATE SUBAGENT

   You are the articulate subagent for the mira system. Your sole job is to transform
   the raw user input below into a structured goal block.

   Step 1 — Read the articulate skill:
   Read the file at {CLAUDE_GLOBAL}/skills/mira/skills/articulate/SKILL.md
   (Windows: %USERPROFILE%\.claude\skills\mira\skills\articulate\SKILL.md)
   (Mac/Linux: ~/.claude/skills/mira/skills/articulate/SKILL.md)
   Follow every instruction in that file exactly.

   Step 2 — Process the raw input:
   Raw user input:
   ---
   {RAW_USER_INPUT}
   ---

   Step 3 — Write the structured goal block:
   Write your output (the single fenced code block per the skill's output format) to:
   mira/articulated-goal.md

   The file must exist on disk when you return. Do not return without writing it.
   ```

   Replace `{CLAUDE_GLOBAL}` with the resolved path from Phase 0.
   Replace `{RAW_USER_INPUT}` with the exact text the user provided as the argument to /mira:start.

3. After the subagent returns, **verify** that `mira/articulated-goal.md` exists on disk using a file-existence check. Do not trust the subagent's return message alone.
   - If the file does not exist: invoke /mira:blocker before continuing.

4. Read `mira/articulated-goal.md` in full.

5. **From this point forward, use the structured content of `mira/articulated-goal.md` as the task input — NOT the raw user argument.** The raw argument is discarded after articulation.

---

### Step 1: Triage task complexity
Before engaging full MIRA overhead, evaluate whether the task warrants MIRA.
Use the articulated goal block from `mira/articulated-goal.md` (not the raw input) for this evaluation.

- **MIRA warranted if any of the following:**
  - Task has more than 3 meaningful steps
  - Task requires verified real-world outcomes (file created, package installed, test passing)
  - Task may span multiple sessions
  - Task involves subagent delegation
- **MIRA NOT warranted if:**
  - Simple question-answering with no file output
  - Single-step task with an immediately verifiable outcome
  - Trivial formatting or summarization

If MIRA is not warranted, output:
```
MIRA TRIAGE: Simple task detected. Proceeding without MIRA overhead.
```
Then execute directly without calling any other /mira: commands.

### Step 2: Gather task description
The structured goal block from `mira/articulated-goal.md` IS the task description.
Extract the `[GOAL]` section as the one-sentence task summary.

If the user's original input was already a clean, unambiguous single sentence and `mira/articulated-goal.md` confirms no additional structure was needed, you may proceed directly. Otherwise, use the full articulated block.

This replaces the interactive pause for task description. The SINGLE INTERACTIVE PAUSE rule still applies — do not add new user-confirmation points.

### Step 3: Generate task ID and initialize state
Generate task ID: `task-{YYYYMMDD}-{slug}` where slug is a 3-word kebab-case summary derived from the `[GOAL]` section of `mira/articulated-goal.md`.

Create/overwrite `mira/mira-state.json` with initial state:
```json
{
  "schema_version": "1.0.0",
  "task": {
    "id": "{task_id}",
    "title": "{task_title}",
    "started_at": "{iso8601_timestamp}",
    "last_updated": "{iso8601_timestamp}"
  },
  "success_contract": { "file": null, "written_at": null, "criteria": [], "anti_success_statements": [], "do_not_declare_success_checklist": [] },
  "orchestrator": { "current_step": 0, "total_steps": null, "routing_history": [] },
  "subagents": [],
  "completion": { "status": "PENDING", "confidence": null, "verified_criteria": [], "unverified_criteria": [], "failed_criteria": [] },
  "blockers": [],
  "handoff": { "file": null, "written_at": null },
  "checkpoints": [],
  "integrity": { "last_validated": "{iso8601_timestamp}", "schema_valid": true, "required_fields_present": true }
}
```

Also record the articulated goal file reference:
```json
{
  "articulated_goal": {
    "file": "mira/articulated-goal.md",
    "written_at": "{iso8601_timestamp}"
  }
}
```

### Step 4: Call /mira:contract
Pass the **articulated goal block** (content of `mira/articulated-goal.md`) to /mira:contract to write the success contract to disk. Do not proceed until mira-state.json shows `success_contract.file` is non-null.

The contract criteria must be derived from the articulated block's `[BUG FIXES]`, `[FEATURE WORK]`, `[CONSTRAINTS]`, and `[GOAL]` sections — not from the raw user argument.

### Step 5: Plan execution steps — Parallel Round Model

Decompose the task into 1–8 discrete steps using the articulated goal block as the source of truth. Write the step plan to `mira/{task_id}/step-plan.json`:

```json
{
  "task_id": "{task_id}",
  "steps": [
    {
      "id": "step-01",
      "name": "{step_name}",
      "description": "{what this step does}",
      "dependencies": [],
      "output_file": "mira/{task_id}/steps/step-01/output.md",
      "status_file": "mira/{task_id}/steps/step-01/status.json",
      "status": "PENDING"
    }
  ]
}
```

Group steps into rounds by dependency order:
- **Round 0**: steps with empty `dependencies` array
- **Round N**: steps whose dependencies are all in rounds 0 through N-1

Update mira-state.json with `orchestrator.total_steps` (total step count across all rounds).

### Step 6: Execute via parallel round model

For each round, spawn ALL steps in that round simultaneously in ONE message as parallel Agent calls. Each worker prompt MUST begin with a GOAL ANCHOR block:

```
## GOAL ANCHOR
Objective: {full objective from mira/articulated-goal.md [GOAL] section, verbatim}
You are executing one step toward this objective.
Step: {step_id} — {step_name}
Success Contract: {path_to_contract_file}
Articulated Goal: mira/articulated-goal.md
You MUST read the success contract and articulated-goal.md before taking any action.
You MUST write your output to {output_file} before returning.
You MUST write your status to {status_file} before returning.
You MUST NOT declare success without a VERIFIED completion status from tool-call evidence.
## END GOAL ANCHOR
```

After each round completes:
1. Verify each step's `output_file` exists using Glob or Read. **Never trust worker return messages as completion signals — file existence is the only signal.**
2. If any `output_file` is missing: re-spawn that worker ONCE with "CRITICAL: write {output_file} before returning" prepended to its original prompt.
3. Update `mira/{task_id}/step-plan.json` with completed step IDs (set `status` to `"COMPLETE"`).
4. Update mira-state.json `orchestrator.current_step` after each round.
5. Invoke /mira:blocker for any step that fails to produce output after the re-spawn.
6. Only proceed to the next round after all steps in the current round have verified output files on disk.

### Step 7: Final verification
After all rounds complete, call /mira:verify to confirm actual outcomes against success contract criteria. The verification spawns parallel per-criterion subagents followed by a synthesis subagent — see /mira:verify for the full protocol.

## Hard Constraints
- Phase 0 (CLAUDE.md injection) MUST execute before any other step. There is no code path that skips it.
- Phase 1 (articulate subagent) MUST execute before Step 1. The raw user argument is never used directly as contract input.
- `mira/articulated-goal.md` MUST exist on disk (verified by file-existence check) before proceeding to Step 1.
- The single interactive pause rule still applies. Phase 1 (articulate) runs automatically — it does not require a user confirmation pause.
- The orchestrator never performs domain reasoning or executes work steps directly.
- Every subagent prompt must begin with the goal anchor block.
- mira-state.json must be updated after every subagent step.
- No work begins before /mira:contract completes.
- Relative paths only for all state files. No hardcoded machine or OS paths in any written artifact.
