# /mira:blocker — Systematic Failure Recovery

## Purpose
Manage failure recovery through systematic alternative generation. Exactly 3 alternatives MUST be generated and executed in sequence before the escalation option becomes available. This prevents both blocker retreat (giving up after one failure) and blocker loops (retrying the same failed approach).

## Usage
```
/mira:blocker
```

Called automatically by the orchestrator when a subagent fails to produce its expected output file, or manually when a step has failed.

## Protocol

### Step 0: Load current state
Read `mira/mira-state.json`. Confirm `task.id` is non-null.

If mira-state.json is absent or task.id is null, output:
```
BLOCKER ERROR: No active task found in mira/mira-state.json.
Run /mira:start to begin a task before invoking /mira:blocker.
```
Stop. Do not proceed.

### Step 1: Document the failure
Collect the following about the current failure:
- Which step failed (step number and subagent ID from mira-state.json)
- What was the expected output (from the success contract criteria relevant to this step)
- What actually happened (the error, missing file, or unexpected result)
- What tool calls were attempted (exact calls and their outputs)

Create a blocker entry:
```json
{
  "blocker_id": "blocker-{task_id}-{n}",
  "step": {step_number},
  "subagent_id": "{subagent_id}",
  "description": "{one-sentence description of what failed}",
  "expected_output": "{what the step was supposed to produce}",
  "actual_outcome": "{what happened instead}",
  "tool_calls_attempted": ["{exact tool call}", "{exact tool call}"],
  "root_cause_hypothesis": null,
  "alternatives": [],
  "alternatives_tried": [],
  "status": "OPEN",
  "created_at": "{iso8601_timestamp}"
}
```

### Step 2: Research subagent (runs before root cause and alternatives)

Spawn a research subagent to investigate the blocker before generating alternatives:

```
## GOAL ANCHOR
Objective: Research blocker for task {task_id}, step {step_number}
Step: blocker-research — Investigate failure context before alternatives
## END GOAL ANCHOR

The task has hit this blocker: {blocker_description}
Expected output was: {expected_output}
What actually happened: {actual_outcome}
Tool calls attempted: {tool_calls_attempted}

Investigate using tool calls:
- Read relevant files related to the blocker (the files the failed step was supposed to read or write)
- Use Grep to find related patterns or prior solutions in the codebase
- Use Bash to check system state if relevant (file permissions, path existence, tool availability)
- Look for any prior blocker entries in mira/mira-state.json that involved similar steps

Write your findings to mira/blockers/{task_id}/{blocker_id}-research.json:
{
  "blocker": "{blocker_description}",
  "root_cause": "{most likely root cause based on investigation}",
  "related_patterns": ["pattern or prior solution found"],
  "constraints": ["constraint that limits which alternatives will work"],
  "evidence": ["specific tool call outputs that informed the findings"]
}
Do NOT return until this file has been written.
```

After the research subagent completes:
- Read `mira/blockers/{task_id}/{blocker_id}-research.json`
- If the file is missing, re-spawn the research subagent ONCE with: "CRITICAL: write mira/blockers/{task_id}/{blocker_id}-research.json before returning."

### Step 2b: Hypothesize the root cause
Using the research findings from `mira/blockers/{task_id}/{blocker_id}-research.json`, produce exactly one root cause hypothesis in one sentence. This hypothesis must be falsifiable — it must be possible to determine whether it is correct by trying an alternative.

Record as:
```json
"root_cause_hypothesis": "{one-sentence falsifiable hypothesis}"
```

### Step 3: Generate exactly 3 alternatives
Generate exactly 3 alternatives ordered by likelihood of success (most likely first), using the research findings from `mira/blockers/{task_id}/{blocker_id}-research.json` as the basis. Each alternative must:
- Address the root cause hypothesis directly
- Reference at least one specific finding from the research (related_patterns, constraints, or evidence)
- Be distinct from the other alternatives (different mechanism, not just a retry)
- Be executable using available tools (Read/Write/Edit/Bash/Task)
- Not repeat the approach that already failed

Record as:
```json
"alternatives": [
  {
    "alternative_id": "alt-1",
    "description": "{what this alternative does differently}",
    "rationale": "{why this addresses the root cause hypothesis}",
    "mechanism": "{which tool call(s) will be used}",
    "status": "PENDING"
  },
  {
    "alternative_id": "alt-2",
    "description": "{what this alternative does differently}",
    "rationale": "{why this addresses the root cause hypothesis}",
    "mechanism": "{which tool call(s) will be used}",
    "status": "PENDING"
  },
  {
    "alternative_id": "alt-3",
    "description": "{what this alternative does differently}",
    "rationale": "{why this addresses the root cause hypothesis}",
    "mechanism": "{which tool call(s) will be used}",
    "status": "PENDING"
  }
]
```

**ENFORCEMENT: The escalation option does NOT become available until all 3 alternatives are recorded in `blockers[]` in mira-state.json. There is no code path that produces a user escalation request with fewer than 3 alternatives recorded.**

### Step 4: Update mira-state.json with the new blocker entry
Add the blocker entry (with all 3 alternatives) to the `blockers[]` array in mira-state.json.
Update `task.last_updated` to the current ISO 8601 timestamp.

Output:
```
BLOCKER RECORDED | ID: {blocker_id} | Step: {step} | Root cause: {root_cause_hypothesis}
3 alternatives generated. Proceeding with alt-1.
```

### Step 5: Execute alternatives in sequence
For each alternative, in order (alt-1 → alt-2 → alt-3):

**Before executing an alternative:**
Update the alternative's status in mira-state.json to `"IN_PROGRESS"`.

**Execute the alternative** using the specified tool calls.

**After execution, check whether the step's expected output now exists:**
- If YES: update alternative status to `"SUCCESS"`, update blocker status to `"RESOLVED"`, add the alternative to `alternatives_tried`, and proceed to Step 6 (resolution).
- If NO: update alternative status to `"FAILED"`, add to `alternatives_tried`, and proceed to the next alternative.

After each attempt, update mira-state.json before proceeding.

If alt-1 fails, output:
```
alt-1 FAILED: {brief reason}
Proceeding with alt-2.
```

If alt-2 fails, output:
```
alt-2 FAILED: {brief reason}
Proceeding with alt-3.
```

If alt-3 fails, output:
```
alt-3 FAILED: {brief reason}
All 3 alternatives exhausted. Proceeding to user escalation.
```
Then proceed to Step 7 (escalation).

### Step 6: Resolution (if any alternative succeeds)
Update mira-state.json:
```json
{
  "blockers": [{
    "blocker_id": "{blocker_id}",
    "status": "RESOLVED",
    "resolved_at": "{iso8601_timestamp}",
    "resolved_by": "{alt-1|alt-2|alt-3}"
  }]
}
```

Output:
```
BLOCKER RESOLVED | ID: {blocker_id} | Resolved by: {alt-n}
Step {step} may now proceed. Returning control to orchestrator.
```

Return control to the orchestrator to continue task execution.

### Step 7: Escalation (only if all 3 alternatives exhausted)
Only reachable after all 3 alternatives have been recorded in mira-state.json and all 3 have been attempted and failed.

Update mira-state.json blocker status to `"ESCALATED"`.

Output:
```
BLOCKER ESCALATED | ID: {blocker_id} | Step: {step}

All 3 alternatives exhausted. Human input required.

FAILURE SUMMARY
---------------
Step failed:        {step_number} — {subagent_id}
Expected output:    {expected_output}
Root cause:         {root_cause_hypothesis}

ALTERNATIVES ATTEMPTED
----------------------
alt-1: {description} → FAILED ({brief reason})
alt-2: {description} → FAILED ({brief reason})
alt-3: {description} → FAILED ({brief reason})

USER ACTION REQUIRED
--------------------
Please advise on one of the following:
  A) Provide additional context or permissions that would allow the step to succeed
  B) Modify the task scope to work around this step
  C) Abort the task and file a handoff via /mira:handoff

mira-state.json: UPDATED (blocker status: ESCALATED)
```

Wait for user input. Do not attempt any further automated recovery.

## Hard Constraints
- Exactly 3 alternatives MUST be generated and recorded in mira-state.json before the escalation output becomes available. No escalation with fewer than 3 alternatives recorded.
- Each alternative MUST be distinct — not a retry of the same approach.
- The blocker entry MUST be written to mira-state.json before any alternative is attempted.
- mira-state.json MUST be updated after each alternative attempt.
- Escalation is a last resort — the protocol is designed to resolve blockers without user input in the common case.
- Relative paths only — no hardcoded machine or OS paths.
