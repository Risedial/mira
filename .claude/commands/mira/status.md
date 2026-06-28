# /mira:status — Report Current Task State

## Purpose
Read mira-state.json and output a complete summary of the current task state, including per-step status, COMPLETION and CONFIDENCE signals, active blockers, and a state file integrity check. This command NEVER modifies mira-state.json — it is read-only.

## Usage
```
/mira:status
```

## Protocol

### Step 0: Locate and read mira-state.json
Read `mira/mira-state.json`.

If mira-state.json does not exist, output:
```
STATUS ERROR: mira/mira-state.json not found.
No active MIRA task. Run /mira:start to begin a task.
```
Stop. Do not proceed.

### Step 1: Integrity check
Validate the state file against the required schema. Check for:
1. `schema_version` field present and non-null
2. `task.id` present and non-null
3. `task.started_at` present and non-null
4. `success_contract` object present with `file` field
5. `orchestrator` object present with `current_step` and `total_steps` fields
6. `completion` object present with `status`, `confidence`, `verified_criteria`, `unverified_criteria`, and `failed_criteria` fields
7. `blockers` array present
8. `integrity` object present

If the contract file path is non-null, check that the file actually exists on disk using a Read tool call.

For each check, record PASS or FAIL.

If ANY required field is missing or null when it should be populated, set integrity status to CORRUPTED.
If ALL required fields are present and valid, set integrity status to VALID.
If the contract file path is non-null but the file does not exist on disk, set integrity status to BROKEN_REFERENCE.

### Step 2: Build and output the summary table
Output the following (reading all values from mira-state.json only — no other file is required):

```
MIRA STATUS REPORT
==================
Task ID:      {task.id}
Title:        {task.title}
Started:      {task.started_at}
Last Updated: {task.last_updated}
State File:   mira/mira-state.json [{VALID|CORRUPTED|BROKEN_REFERENCE}]

SUCCESS CONTRACT
Contract File:  {success_contract.file | "NOT WRITTEN"}
Written At:     {success_contract.written_at | "—"}
Criteria Count: {len(success_contract.criteria)}

EXECUTION PROGRESS
Step:     {orchestrator.current_step} of {orchestrator.total_steps | "?"}
Routing History:
{for each entry in orchestrator.routing_history:}
  Step {step_number}: {subagent_id} → {completion_status}

STEP STATUS TABLE
| Step | Subagent | COMPLETION | CONFIDENCE | Blockers |
|------|----------|------------|------------|----------|
{for each entry in orchestrator.routing_history:}
| {step} | {subagent_id} | {completion} | {confidence} | {blocker_count} |

COMPLETION SIGNALS
COMPLETION: {completion.status | "PENDING"}
CONFIDENCE: {completion.confidence | "—"}

Verified criteria:   {len(completion.verified_criteria)}
Unverified criteria: {len(completion.unverified_criteria)}
Failed criteria:     {len(completion.failed_criteria)}

ACTIVE BLOCKERS
{if len(blockers) == 0: "None"}
{for each blocker in blockers:}
  [{blocker.id}] {blocker.description}
    Status: {blocker.status}
    Alternatives tried: {len(blocker.alternatives_tried)} of 3

HANDOFF
{if handoff.file is null: "No handoff file written."}
{else: "Handoff File: {handoff.file}\nWritten At:   {handoff.written_at}"}

INTEGRITY CHECK RESULTS
{for each check:}
  {check_name}: {PASS|FAIL}
Overall: {VALID|CORRUPTED|BROKEN_REFERENCE}
```

### Step 3: Issue integrity warnings if needed
If integrity status is CORRUPTED:
```
WARNING: mira-state.json is corrupted — required fields are missing or null.
Recommended action: Do not run /mira:verify or /mira:resume until state is repaired.
If the task has a handoff file, run /mira:resume to restore state from the handoff.
If no handoff file exists and corruption is severe, the task may need to restart.
```

If integrity status is BROKEN_REFERENCE:
```
WARNING: mira-state.json references a contract file that does not exist on disk.
Contract file expected at: {success_contract.file}
Recommended action: Verify the file path and that the contract was written by /mira:contract.
If the file is missing, the success contract must be rewritten before /mira:verify can run.
```

### Step 4: End of output
Output exactly:
```
STATUS REPORT COMPLETE | Source: mira/mira-state.json | State: {VALID|CORRUPTED|BROKEN_REFERENCE} | No files modified.
```

## Hard Constraints
- This command is READ-ONLY. It NEVER modifies mira-state.json or any other file.
- The summary table MUST be buildable from mira-state.json alone — no other file is required to produce it.
- COMPLETION and CONFIDENCE are always reported as separate fields, never combined.
- The integrity check MUST validate required field presence, not just file readability.
- Relative paths only — no hardcoded machine or OS paths.
