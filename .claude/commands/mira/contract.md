# /mira:contract — Write Success Contract to Disk

## Purpose
Write the success contract to disk before any task work begins. This gate cannot be bypassed. The contract is the central artifact — everything else in MIRA exists to serve it.

## Trigger
Called by /mira:start after the user confirms the task. Never called directly in isolation.

## Protocol

### Step 1: Gather contract inputs
Collect from the task description provided by /mira:start:
- Actual goal (one sentence, precise)
- Verifiable success criteria (each criterion must be verifiable by a tool call)
- Verification method for each criterion (which tool call confirms it)
- Anti-success statements (what would look like success but is not)
- Do-not-declare-success checklist (conditions that must all be true before declaring done)

### Step 2: Write contract file
Write to `mira/contracts/{task_id}-contract.md` using this exact template:

```
# Success Contract: {task_title}

**Task ID:** {task_id}  
**Written at:** {iso8601_timestamp}  
**Status:** IMMUTABLE — do not modify after writing

## Actual Goal
{actual_goal}

## Verifiable Success Criteria

| # | Criterion | Verification Method | Status |
|---|-----------|--------------------|---------| 
| 1 | {criterion_1} | {tool_call_to_verify} | PENDING |
| 2 | {criterion_2} | {tool_call_to_verify} | PENDING |

## Anti-Success Statements
These outcomes would appear to be success but are not:
- {anti_success_1}
- {anti_success_2}

## Do-Not-Declare-Success Checklist
All of the following must be true before declaring VERIFIED:
- [ ] {condition_1}
- [ ] {condition_2}
- [ ] /mira:verify has been run and returned VERIFIED for all criteria
- [ ] No anti-success statement applies
```

### Step 3: Update mira-state.json
After writing the contract file, update mira-state.json:
```json
{
  "success_contract": {
    "file": "mira/contracts/{task_id}-contract.md",
    "written_at": "{iso8601_timestamp}",
    "criteria": [{criterion objects}],
    "anti_success_statements": [{strings}],
    "do_not_declare_success_checklist": [{strings}]
  }
}
```

### Step 4: Post-Contract Validation Subagent

After writing the contract file and updating mira-state.json, spawn a validation subagent with this prompt:

```
## GOAL ANCHOR
Objective: Validate the success contract for task {task_id}
Step: contract-validation — Post-contract criteria audit
## END GOAL ANCHOR

Read the contract at mira/contracts/{task_id}-contract.md and the task description provided to /mira:start.
For each success criterion in the contract:
- Is it verifiable via a concrete tool call? (Read, Glob, Grep, Bash, or similar)
- Is it unambiguous? (Could two people interpret it differently?)
- Does it map directly to a stated requirement in the task description?
Write your findings to mira/contracts/{task_id}-validation.json as a JSON array:
[{ "criterion": "...", "verifiable": true/false, "unambiguous": true/false, "maps_to_goal": true/false, "issue": "..." }]
Report overall confidence as HIGH (all pass), MEDIUM (minor gaps), or LOW (structural gaps).
```

After the subagent completes:
- Read `mira/contracts/{task_id}-validation.json`
- If confidence is HIGH: proceed to Step 5 (confirm gate)
- If confidence is MEDIUM or LOW: identify the first gap, ask ONE targeted clarifying question to the user, wait for response, revise the contract, re-run the validation subagent
- Do not proceed past this step until confidence is HIGH

### Step 5: Confirm gate
Output:
```
CONTRACT WRITTEN | File: mira/contracts/{task_id}-contract.md | Criteria: {n} | Validation: HIGH | Gate: OPEN — work may begin
```

## Hard Constraints
- The contract file is IMMUTABLE once written. If the goal changes, a new contract is required — do not modify an existing contract.
- No task work begins before this command completes and mira-state.json is updated.
- Every criterion must have a verification method that uses an actual tool call — not logical inference.
- Relative paths only — no hardcoded machine or OS paths.
