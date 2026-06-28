# /mira:report — Final Completion Report Against Success Contract

## Purpose
Produce a structured final completion report that summarizes completed steps with evidence, open blockers, VERIFIED vs COMPLETE distinction, and per-step confidence scores. This is a read-only reporting command — it does not modify mira-state.json and does not perform any new verification. All values come from mira-state.json and the success contract on disk.

## Usage
```
/mira:report
```

Called after task execution is complete to produce the final deliverable report.

## Protocol

### Step 0: Load prerequisites
Read `mira/mira-state.json`. Confirm:
- `task.id` is non-null
- `success_contract.file` is non-null

If task.id is null, output:
```
REPORT ERROR: No active task found in mira/mira-state.json.
Run /mira:start to begin a task before invoking /mira:report.
```
Stop.

If success_contract.file is null, output:
```
REPORT ERROR: No success contract found. A contract is required for final reporting.
Run /mira:contract before running /mira:report.
```
Stop.

Read the success contract at `success_contract.file`. If the file does not exist on disk, output:
```
REPORT ERROR: Success contract file not found at {success_contract.file}.
The contract file must exist on disk to generate the final report.
```
Stop.

### Step 1: Assess whether /mira:verify has been run
Check `completion.status` in mira-state.json.

If `completion.status` is null or "PENDING":
Output:
```
REPORT WARNING: /mira:verify has not been run for this task.
The report will be generated with ASSUMED status for all criteria — no tool-call evidence is available.
Run /mira:verify before /mira:report to upgrade criteria to VERIFIED status.
```
Continue generating the report with this warning embedded.

### Step 2: Build the per-step evidence table
From `orchestrator.routing_history`, build a table of every completed step. For each entry, extract:
- Step number
- Subagent ID
- COMPLETION status
- CONFIDENCE level
- Blocker count (from blockers[] where step matches)

### Step 3: Build the criteria report
For each criterion in `success_contract.criteria`, determine its final status from mira-state.json:
- Check `completion.verified_criteria` — VERIFIED status, with evidence
- Check `completion.unverified_criteria` — ASSUMED or PARTIAL status, with reason
- Check `completion.failed_criteria` — FAILED status, with evidence
- If not found in any list — status is UNVERIFIED (verify not yet run)

### Step 4: Build the open blockers summary
From `blockers[]`, list all entries where status is "OPEN", "ESCALATED", or not "RESOLVED".

### Step 5: Compute overall report status
Determine overall report status:
- **VERIFIED COMPLETE** — all criteria are in verified_criteria, completion.status is VERIFIED, no open blockers
- **PARTIALLY COMPLETE** — some criteria VERIFIED, others ASSUMED or PARTIAL, no FAILED criteria
- **ASSUMED COMPLETE** — all criteria addressed but at least one is ASSUMED, completion.status is ASSUMED
- **INCOMPLETE** — one or more criteria FAILED, or open blockers remain
- **UNVERIFIED** — /mira:verify has not been run (completion.status is null or PENDING)

### Step 6: Output the final report

Output the complete report in this structure:

```
MIRA FINAL COMPLETION REPORT
=============================
Task ID:      {task.id}
Title:        {task.title}
Started:      {task.started_at}
Last Updated: {task.last_updated}
Report Time:  {iso8601_timestamp}

OVERALL STATUS
==============
STATUS:     {VERIFIED COMPLETE | PARTIALLY COMPLETE | ASSUMED COMPLETE | INCOMPLETE | UNVERIFIED}
COMPLETION: {completion.status}
CONFIDENCE: {completion.confidence}

SUCCESS CONTRACT CRITERIA
==========================
Contract file: {success_contract.file}
Total criteria: {total}
Verified:       {count of verified_criteria}
Unverified:     {count of unverified_criteria}
Failed:         {count of failed_criteria}

CRITERION DETAILS
-----------------
For each VERIFIED criterion:
[{criterion_id}] VERIFIED — {text}
  Evidence: {first 200 chars of evidence}...
  Verified at: {verified_at}

For each ASSUMED or PARTIAL criterion:
[{criterion_id}] {ASSUMED|PARTIAL} — {text}
  Reason: {evidence/explanation}

For each FAILED criterion:
[{criterion_id}] FAILED — {text}
  Evidence: {first 200 chars of evidence}...

For each UNVERIFIED criterion (verify not run):
[{criterion_id}] UNVERIFIED — {text}
  Note: /mira:verify has not been run for this criterion.

EXECUTION SUMMARY
==================
Steps completed: {count of routing_history} of {orchestrator.total_steps}

| Step | Subagent | COMPLETION | CONFIDENCE | Blockers |
|------|----------|------------|------------|----------|
{one row per step in routing_history}

BLOCKER HISTORY
================
{If no blockers: "No blockers recorded during task execution."}
For each blocker (all statuses):
[{blocker_id}] Step {step}: {description}
  Status: {status}
  Root cause: {root_cause_hypothesis}
  Alternatives tried: {count} of 3

OPEN BLOCKERS
==============
{If no open blockers: "None."}
For each open or escalated blocker:
*** OPEN: [{blocker_id}] — {description} ***
  Run /mira:blocker to address this before declaring completion.

ANTI-SUCCESS CHECK
===================
For each anti_success_statement in success_contract:
  - {statement}: {CLEAR | FLAGGED — reason if flagged}

DO-NOT-DECLARE-SUCCESS CHECKLIST
==================================
For each item in do_not_declare_success_checklist:
  [{CHECKED | UNCHECKED}] {item}

FINAL ASSESSMENT
================
If VERIFIED COMPLETE:
  VERDICT: DONE
  All criteria verified by tool-call evidence. No anti-success statements apply. Task is VERIFIED COMPLETE.

If PARTIALLY COMPLETE or ASSUMED COMPLETE:
  VERDICT: NOT FULLY VERIFIED
  Recommended: Run /mira:verify to upgrade ASSUMED criteria. Resolve FAILED criteria. Address open blockers.

If INCOMPLETE:
  VERDICT: INCOMPLETE
  Run /mira:blocker for each failed step. Re-run failed steps. Run /mira:verify again.

If UNVERIFIED:
  VERDICT: UNVERIFIED
  Run /mira:verify before using this report as a completion record.

mira-state.json: READ ONLY — this command made no modifications.
REPORT COMPLETE | Source: mira/mira-state.json + {success_contract.file}
```

## Hard Constraints
- This command is READ-ONLY. It NEVER modifies mira-state.json or any other file.
- All values in the report come from mira-state.json and the success contract on disk — no values are inferred or reconstructed.
- COMPLETION and CONFIDENCE are always reported as separate fields — never combined.
- VERIFIED status in the report reflects only what mira-state.json records as tool-call confirmed — this command does not perform verification itself.
- The report MUST distinguish between VERIFIED COMPLETE (tool-call evidence for all criteria) and ASSUMED COMPLETE (steps completed but not tool-call confirmed) — these are never conflated.
- Relative paths only — no hardcoded machine or OS paths.
- The single interactive pause constraint: this command never pauses for user input.
