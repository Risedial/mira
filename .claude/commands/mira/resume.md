# /mira:resume — Resume a Task from the Last Verified Checkpoint

## Purpose
Read mira-state.json and restore the orchestrator's routing context to the state at the time of the last handoff or last verified checkpoint, with no information loss. After resume, execution continues from the next pending step exactly as it would have in the original session.

## Usage
```
/mira:resume
```

Called at the start of a new session when a task was previously in progress.

## Protocol

### Step 0: Locate mira-state.json
Read `mira/mira-state.json`.

If mira-state.json does not exist, check whether a handoff file is available:

Output:
```
RESUME ERROR: mira/mira-state.json not found.
If a handoff file exists, restore mira-state.json from the embedded copy in the handoff file, then run /mira:resume again.
If no handoff file exists, the task cannot be resumed — run /mira:start to begin a new task.
```
Stop. Do not proceed.

### Step 1: Validate state file integrity
Validate the state file against the required schema. Check for:
1. `schema_version` present and non-null
2. `task.id` present and non-null
3. `task.started_at` present and non-null
4. `success_contract.file` present (value may be null if contract not yet written)
5. `orchestrator.current_step` present and non-null
6. `orchestrator.total_steps` present (value may be null if not yet planned)
7. `completion` object present with `status`, `confidence`, `verified_criteria`, `unverified_criteria`, `failed_criteria` fields
8. `blockers` array present
9. `handoff` object present

For each check, record PASS or FAIL.

If 3 or more checks FAIL, output:
```
RESUME BLOCKED: mira-state.json integrity check failed — {n} required fields missing or null.
Recommended action: Restore mira-state.json from the embedded copy in the handoff file at {handoff.file}.
Run /mira:resume again after restoring.
```
Stop. Do not proceed.

If 1 or 2 checks FAIL, continue with a DEGRADED_RESUME warning (output it at the end).

### Step 2: Read the success contract
If `success_contract.file` is non-null, read the contract file at that path.

If the contract file does not exist on disk, output:
```
RESUME WARNING: Success contract file not found at {success_contract.file}.
The contract is embedded in the handoff file if one exists. Restore it before running /mira:verify.
Continuing resume — execution state will be restored but verification capability is degraded.
```

If the contract file exists, confirm it is readable and non-empty.

### Step 3: Restore routing context
From mira-state.json, extract:
- `task.id` and `task.title` — the task identity
- `orchestrator.current_step` — the step that was active at handoff
- `orchestrator.total_steps` — the total planned steps
- `orchestrator.routing_history` — all completed step records
- `completion` — the verification state at time of handoff
- `blockers` — any open or escalated blockers

Determine the next step to execute:
- If `completion.status` is `"VERIFIED"` for all criteria: the task is complete — do not resume execution, output completion notice instead (see Step 6 — Task Already Complete).
- Otherwise: next step = `orchestrator.current_step + 1` (or step 1 if current_step is 0).
- If any blocker has status `"OPEN"` or `"ESCALATED"`: the blocker must be addressed before resuming — output blocker notice (see Step 5 — Open Blockers).

### Step 4: Update mira-state.json for resume
Update mira-state.json to record the resume event:
```json
{
  "task": {
    "last_updated": "{iso8601_timestamp}"
  },
  "integrity": {
    "last_validated": "{iso8601_timestamp}",
    "schema_valid": true,
    "required_fields_present": true
  }
}
```

### Step 5: Output resume summary

Output:
```
RESUME COMPLETE
Task: {task_id} — {task_title}
Started: {task.started_at}
Resuming at: Step {next_step} of {total_steps}

COMPLETION STATE AT HANDOFF
COMPLETION: {completion.status}
CONFIDENCE: {completion.confidence}
Verified criteria: {len(verified_criteria)} of {total_criteria}
Unverified criteria: {len(unverified_criteria)}
Failed criteria: {len(failed_criteria)}

ROUTING HISTORY RESTORED
{for each entry in orchestrator.routing_history:}
  Step {step}: {subagent_id} → {completion_status} (confidence: {confidence})

NEXT ACTION: Execute Step {next_step} — {description if available, or "continue from last checkpoint"}.
Run /mira:status to see full task state before proceeding.

mira-state.json: VALIDATED | Source of truth restored.
```

If there are open blockers, append:
```
OPEN BLOCKERS DETECTED
{for each blocker where status is OPEN or ESCALATED:}
  [{blocker_id}] Step {step}: {description} — Status: {status}

Recommended: Run /mira:blocker to address open blockers before resuming execution.
```

If the success contract file is missing, append:
```
CONTRACT FILE MISSING: {success_contract.file}
Verification capability is degraded. Restore contract before running /mira:verify.
```

### Step 6: Task already complete (edge case)
If `completion.status` is `"VERIFIED"` for all criteria, output:
```
RESUME: Task {task_id} is already VERIFIED COMPLETE.
All criteria were confirmed by tool-call evidence in the previous session.
No further execution steps required.

Run /mira:report to generate a final completion report.
Run /mira:status to see the full verification record.
```
Stop. Do not start execution.

### Step 7: Degraded resume warning (edge case)
If 1 or 2 integrity checks failed (from Step 1), append to the resume output:
```
DEGRADED RESUME WARNING: {n} field(s) in mira-state.json were missing or null.
Fields affected: {list of failed checks}
State has been partially restored. Execution may continue but verify each step's output carefully.
Run /mira:status to check integrity before proceeding.
```

## Hard Constraints
- This command NEVER modifies task progress, step counts, or completion status — it only reads state and updates timestamps and integrity fields.
- The success contract is read from disk — it is never reconstructed from memory or inline arguments.
- If the state file is too corrupted to resume (3+ integrity check failures), the command stops and directs to the handoff file for recovery.
- COMPLETION and CONFIDENCE are always reported as separate fields — never combined.
- Relative paths only — no hardcoded machine or OS paths.
- The single interactive pause constraint: this command never pauses for user input.
- mira-state.json MUST be updated (timestamps and integrity) before this command outputs its summary.
