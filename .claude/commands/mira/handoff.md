# /mira:handoff — Write Self-Contained Handoff File at Session End

## Purpose
Write a self-contained handoff file that enables a fresh session to resume the current task with complete fidelity. The handoff file must contain everything a new session needs — no external file reads required to resume. If any required content cannot be embedded, this command fails: a handoff file that requires reading other files has not met its purpose.

## Usage
```
/mira:handoff
```

## Protocol

### Step 0: Load prerequisites
Read `mira/mira-state.json`. Confirm:
- `task.id` is non-null
- `orchestrator.current_step` is non-null

If either check fails, output:
```
HANDOFF BLOCKED: No active task found in mira/mira-state.json.
Run /mira:start to begin a task before invoking /mira:handoff.
```
Stop. Do not proceed.

### Step 1: Collect all required content

Read each of the following using tool calls. Embed the full content of each file into the handoff document — do not reference by path alone:

1. `mira/mira-state.json` — full content
2. The success contract file at `success_contract.file` — full content
3. All output files written by subagents listed in `subagents[]` — full content of each
4. Any blocker files from `blockers[]` where status is `"OPEN"` or `"ESCALATED"`

If any file listed in mira-state.json cannot be read (does not exist on disk), record it as a handoff gap:
```
HANDOFF GAP: {file_path} — referenced in mira-state.json but not found on disk
```
List all gaps before writing the handoff file. The handoff file is still written, but each gap is recorded inline.

### Step 2: Write the handoff file

Write to `mira/handoffs/{task_id}-handoff.md` using this exact structure:

```
# MIRA Handoff File
## Task
**Task ID:** {task_id}
**Title:** {task_title}
**Started:** {task.started_at}
**Handoff written at:** {iso8601_timestamp}

---

## Success Contract (embedded in full)
{full content of success_contract file}

---

## Execution State
**Current step:** {orchestrator.current_step} of {orchestrator.total_steps}
**Completion status:** {completion.status}
**Confidence:** {completion.confidence}

### Routing History
{for each entry in orchestrator.routing_history:}
Step {step_number}: {subagent_id} → {completion_status} (confidence: {confidence})

### Step Status Table
| Step | Subagent | COMPLETION | CONFIDENCE | Blockers |
|------|----------|------------|------------|----------|
{for each entry in routing_history}
| {step} | {subagent_id} | {completion} | {confidence} | {blocker_count} |

---

## Verified Criteria (from last /mira:verify)
{for each entry in completion.verified_criteria:}
[{criterion_id}] VERIFIED — {text}
Evidence: {evidence}
Verified at: {verified_at}

## Unverified Criteria
{for each entry in completion.unverified_criteria:}
[{criterion_id}] {status} — {text}
Reason: {evidence}

## Failed Criteria
{for each entry in completion.failed_criteria:}
[{criterion_id}] FAILED — {text}
Evidence: {evidence}

---

## Open Blockers
{if no open blockers: "None"}
{for each blocker where status is OPEN or ESCALATED:}
### Blocker {blocker_id}
**Step:** {step}
**Description:** {description}
**Expected output:** {expected_output}
**Actual outcome:** {actual_outcome}
**Root cause hypothesis:** {root_cause_hypothesis}
**Alternatives tried:** {alternatives_tried count} of 3
{for each alternative in alternatives_tried:}
  - {alternative_id}: {description} → {status}
**Status:** {status}
**Created at:** {created_at}

---

## Subagent Output Files (embedded in full)
{for each subagent in subagents[]:}
### {subagent_id} — Step {step_number}
**Output file:** {output_file}
**Status:** {status}
---BEGIN EMBEDDED CONTENT---
{full content of output_file, or "FILE NOT FOUND — handoff gap" if missing}
---END EMBEDDED CONTENT---

---

## mira-state.json (embedded in full)
---BEGIN STATE---
{full JSON content of mira-state.json}
---END STATE---

---

## Resume Instructions
To resume this task in a fresh session:
1. Read this entire handoff file before taking any action.
2. Run /mira:resume — it will read mira/mira-state.json and restore routing context.
3. If mira-state.json has been lost or corrupted, restore it from the embedded copy above.
4. Resume from step {orchestrator.current_step + 1} (the next pending step).
5. The success contract is embedded above — use it as the goal anchor for all remaining steps.

**Working directory:** {relative path context — all paths in this file are relative to the project root}
**Next step:** {orchestrator.current_step + 1} of {orchestrator.total_steps}
**Recommended first action:** Run /mira:status to confirm state file integrity, then continue execution.
```

### Step 3: Update mira-state.json
After writing the handoff file, update mira-state.json:
```json
{
  "handoff": {
    "file": "mira/handoffs/{task_id}-handoff.md",
    "written_at": "{iso8601_timestamp}"
  },
  "task": {
    "last_updated": "{iso8601_timestamp}"
  }
}
```

### Step 4: Verify and output
Read the handoff file back from disk. Confirm it exists and is non-empty.

Output:
```
HANDOFF WRITTEN
File: mira/handoffs/{task_id}-handoff.md
Task: {task_id}
Current step: {orchestrator.current_step} of {orchestrator.total_steps}
Open blockers: {count}
Handoff gaps: {count — 0 if none}
Disk verified: YES

A fresh session reading only this file can resume the task.
Run /mira:resume in the next session to restore state.
```

If any handoff gaps were recorded, append:
```
WARNING: {n} file(s) could not be embedded — see HANDOFF GAP entries in the handoff file.
These gaps may affect resumption fidelity. Resolve missing files before resuming if possible.
```

## Hard Constraints
- The handoff file MUST be self-contained. A fresh session reading only this file must be able to resume with complete fidelity. Any handoff file that requires reading other files has failed its purpose.
- Every referenced file content MUST be embedded in full — not referenced by path alone.
- If a file cannot be embedded, record a HANDOFF GAP inline in the handoff file. Never silently omit content.
- mira-state.json MUST be updated with the handoff file path before this command outputs its confirmation.
- Verify the handoff file exists on disk before outputting the confirmation.
- Relative paths only — no hardcoded machine or OS paths.
- The single interactive pause constraint: this command never pauses for user input.
