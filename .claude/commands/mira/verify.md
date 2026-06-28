# /mira:verify — Verify Actual Outcomes Against Success Contract

## Purpose
Check actual outcomes against the success contract criteria using tool-call evidence. This is the ONLY path to VERIFIED completion status. VERIFIED is never achievable through logical inference, reasonable assumption, or high confidence alone — tool-call evidence is required for every criterion.

## Usage
```
/mira:verify
```

## Protocol

### Step 0: Load prerequisites
Read `mira/mira-state.json`. Confirm:
- `success_contract.file` is non-null
- The contract file exists on disk

If either check fails, output:
```
VERIFY BLOCKED: No success contract found. Run /mira:contract before /mira:verify.
```
Stop. Do not proceed.

Read the contract file at `success_contract.file` in full. Extract:
- All criteria rows from the Verifiable Success Criteria table
- All anti-success statements
- All do-not-declare-success checklist items

### Step 1: Parallel per-criterion verification subagents

Extract all criteria from the contract (numbered list from the Verifiable Success Criteria table).

For each criterion N, spawn ONE verification subagent. Spawn ALL criterion subagents simultaneously in a single message (parallel Agent calls):

```
## GOAL ANCHOR
Objective: Verify criterion {N} for task {task_id}
Step: verify-criterion-{N}
## END GOAL ANCHOR

Verify this criterion: [{criterion_text}]
Use tool calls (Read, Glob, Grep, Bash) to find concrete evidence.
Write your finding to mira/verify/{task_id}/criterion-{N}.json:
{
  "criterion_id": {N},
  "criterion": "{criterion_text}",
  "status": "VERIFIED|NOT_VERIFIED|PARTIAL",
  "evidence": ["exact tool call output line 1", "..."],
  "confidence": "HIGH|MEDIUM|LOW"
}
Do NOT return until this file has been written.
```

After all subagents complete, verify each `mira/verify/{task_id}/criterion-N.json` exists using Glob. For any missing file, re-spawn that criterion's subagent ONCE with: "CRITICAL: write mira/verify/{task_id}/criterion-{N}.json before returning."

For each criterion, determine the COMPLETION status from the JSON file:
- **VERIFIED** — status is VERIFIED and evidence array contains actual tool call output
- **ASSUMED** — steps were taken but tool call could not confirm; evidence explains why
- **PARTIAL** — criterion is partially met; evidence describes which sub-conditions are met
- **FAILED** — tool call confirmed the criterion is NOT met; evidence contains tool call output

**ENFORCEMENT: No criterion may receive VERIFIED status if its evidence field is empty or contains only a text summary. The evidence field MUST contain direct tool-call output. There is no code path that produces VERIFIED with an empty evidence field.**

### Step 1b: Synthesis subagent

After all criterion-N.json files exist and are verified:

Spawn ONE synthesis subagent:

```
## GOAL ANCHOR
Objective: Synthesize verification results for task {task_id}
Step: verify-synthesis
## END GOAL ANCHOR

Read all files matching mira/verify/{task_id}/criterion-*.json.
Produce a final verdict:
- VERIFIED: all criteria have status VERIFIED and confidence HIGH or MEDIUM
- PARTIAL: some criteria are VERIFIED, others are NOT_VERIFIED or PARTIAL
- NOT_ACHIEVED: one or more criteria have status NOT_VERIFIED with critical failures

Write mira/verify/{task_id}/synthesis.md with:
- Per-criterion evidence summary (criterion text, status, confidence, key evidence)
- Anti-success check: evaluate each anti-success statement from the contract against evidence
- Do-not-declare-success checklist: evaluate each item from the contract
- Overall verdict: VERIFIED | PARTIAL | NOT_ACHIEVED
- Overall confidence: HIGH | MEDIUM | LOW
```

Read `mira/verify/{task_id}/synthesis.md` after the subagent completes.

### Step 2: Check anti-success statements
Read the anti-success check section from `mira/verify/{task_id}/synthesis.md`. If any anti-success statement applies to the evidence gathered, the overall COMPLETION cannot be VERIFIED — downgrade to PARTIAL or FAILED as appropriate.

### Step 3: Check do-not-declare-success checklist
Read the checklist section from `mira/verify/{task_id}/synthesis.md`. If any checklist item is not confirmed by evidence, overall COMPLETION cannot be VERIFIED.

### Step 4: Compute overall COMPLETION and CONFIDENCE
Use the overall verdict from `mira/verify/{task_id}/synthesis.md` as the primary signal. Map as follows:

Overall COMPLETION:
- **VERIFIED** — synthesis verdict is VERIFIED, no anti-success statements apply, all checklist items are confirmed
- **PARTIAL** — synthesis verdict is PARTIAL (some criteria VERIFIED, some NOT_VERIFIED)
- **ASSUMED** — all criteria were completed but at least one could not be tool-call confirmed
- **FAILED** — synthesis verdict is NOT_ACHIEVED (one or more criteria confirmed failed)

Overall CONFIDENCE (independent of COMPLETION):
- **HIGH** — approach was correct, all tool calls succeeded as expected, no anomalies
- **MEDIUM** — approach was correct but some tool calls produced unexpected results or required workarounds
- **LOW** — approach had significant uncertainty, multiple workarounds used, or important signals were ambiguous

COMPLETION and CONFIDENCE are ALWAYS reported as separate fields. They are NEVER combined into a single status.

### Step 5: Update mira-state.json
Update the completion block in mira-state.json:
```json
{
  "completion": {
    "status": "{VERIFIED|PARTIAL|ASSUMED|FAILED}",
    "confidence": "{HIGH|MEDIUM|LOW}",
    "verified_criteria": [
      {
        "criterion_id": 1,
        "text": "{criterion text}",
        "evidence": "{actual tool call output — not a summary}",
        "verified_at": "{iso8601_timestamp}"
      }
    ],
    "unverified_criteria": [
      {
        "criterion_id": 2,
        "text": "{criterion text}",
        "status": "ASSUMED|PARTIAL",
        "evidence": "{explanation of why tool-call verification was not possible}"
      }
    ],
    "failed_criteria": [
      {
        "criterion_id": 3,
        "text": "{criterion text}",
        "evidence": "{actual tool call output showing failure}"
      }
    ]
  }
}
```

Also update `task.last_updated` to the current ISO 8601 timestamp.

### Step 6: Output verification report
Output exactly:
```
VERIFY COMPLETE
Task: {task_id}
COMPLETION: {VERIFIED|PARTIAL|ASSUMED|FAILED}
CONFIDENCE: {HIGH|MEDIUM|LOW}

Criteria verified ({n}/{total}):
  [1] VERIFIED — {criterion text}
      Evidence: {first 120 chars of tool call output}...

Criteria unverified ({n}/{total}):
  [2] ASSUMED — {criterion text}
      Reason: {why tool-call verification was not possible}

Criteria failed ({n}/{total}):
  [3] FAILED — {criterion text}
      Evidence: {first 120 chars of tool call output}...

Anti-success check: {CLEAR|FLAGGED — {which statement applies}}
Checklist: {ALL CLEAR|INCOMPLETE — {which items not checked}}

mira-state.json: UPDATED
```

If COMPLETION is VERIFIED, append:
```
STATUS: DONE — all criteria verified by tool-call evidence
```

If COMPLETION is not VERIFIED, append:
```
NEXT: Run /mira:blocker if any criterion is FAILED. Resolve ASSUMED criteria before declaring completion.
```

## Hard Constraints
- VERIFIED status is only achievable through actual tool-call evidence. Logical inference, reasonable assumption, and high confidence do NOT qualify.
- The evidence field is MANDATORY for every criterion result. An empty evidence field disqualifies VERIFIED status — no exceptions.
- COMPLETION and CONFIDENCE are always separate fields. They are never combined.
- This command reads the success contract from disk — it does not accept the contract as an inline argument.
- Relative paths only — no hardcoded machine or OS paths.
- mira-state.json MUST be updated before this command outputs its report.
