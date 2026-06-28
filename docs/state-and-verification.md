# MIRA Architecture: State and Verification

## Overview

MIRA's state and verification layer is the foundation of its reliability guarantee. It answers a single structural question: how does the system know that what was supposed to happen actually happened?

The answer is: it doesn't trust memory, inference, or Claude's inline judgment. It reads a file. If the file says VERIFIED and a tool call produced the evidence recorded in that file, then the criterion is VERIFIED. If no tool call produced the evidence, no amount of confidence can produce a VERIFIED status.

This document explains how `mira-state.json` and `/mira:verify` work together to create a file-system-enforced verification protocol.

---

## The Core Problem: Conflating Confidence and Completion

Claude Code has a structural failure mode where "I'm fairly certain this worked" becomes "this is done." The system has no native mechanism to distinguish between:

- **CONFIDENCE** — how certain Claude is that its approach was correct (HIGH / MEDIUM / LOW)
- **COMPLETION** — what has been confirmed by tool-call evidence (VERIFIED / ASSUMED / PARTIAL / FAILED)

MIRA enforces that these are always separate signals. A task can be HIGH CONFIDENCE and ASSUMED — meaning the steps were correct but the outcome was not confirmed by a tool call. A task can be LOW CONFIDENCE and VERIFIED — meaning Claude was uncertain about the approach but the tool call confirmed the criterion was met.

VERIFIED status has exactly one valid path: a tool call executed against the criterion's specified verification method, with the actual tool call output recorded as evidence. Logical inference, step completion, and high confidence are not that path.

---

## mira-state.json: The Source of Truth

`mira/mira-state.json` is the single source of truth for all task state. It is read by every command that needs current task state and written by the orchestrator after every subagent step.

### Schema Overview

```json
{
  "schema_version": "1.0.0",
  "task": {
    "id": "task-YYYYMMDD-slug",
    "title": "Human-readable task title",
    "started_at": "ISO8601",
    "last_updated": "ISO8601"
  },
  "success_contract": {
    "file": "mira/contracts/{task_id}-contract.md",
    "written_at": "ISO8601",
    "criteria": [],
    "anti_success_statements": [],
    "do_not_declare_success_checklist": []
  },
  "orchestrator": {
    "current_step": 0,
    "total_steps": null,
    "routing_history": []
  },
  "subagents": [],
  "completion": {
    "status": "PENDING",
    "confidence": null,
    "verified_criteria": [],
    "unverified_criteria": [],
    "failed_criteria": []
  },
  "blockers": [],
  "handoff": {
    "file": null,
    "written_at": null
  },
  "checkpoints": [],
  "integrity": {
    "last_validated": "ISO8601",
    "schema_valid": true,
    "required_fields_present": true
  }
}
```

### Key Invariants

1. `task.last_updated` is updated after every subagent step. If this field is stale, the orchestrator may not have written state after the last step.
2. `success_contract.file` is non-null before any work begins. If it is null, `/mira:contract` has not run — a hard constraint violation.
3. `completion.status` is the authoritative completion signal. It is set only by `/mira:verify`.
4. `orchestrator.current_step` always reflects the last step that was routed to a subagent. It does not reflect completion — only routing.

---

## The Verification Protocol

`/mira:verify` is the only command that can set `completion.status` to VERIFIED.

### How Verification Works

1. **Load prerequisites.** Read `mira-state.json`. Confirm `success_contract.file` is non-null and the contract file exists on disk.
2. **Read the contract.** Extract all criteria from the success contract table, plus anti-success statements and the do-not-declare-success checklist.
3. **Execute each criterion's verification method.** For each criterion, the contract specifies an exact tool call. Execute it. Do not substitute a different tool call. Do not infer the outcome from prior steps.
4. **Record evidence.** The evidence field MUST contain the actual tool call output — not a summary of it. An empty evidence field disqualifies VERIFIED status.
5. **Check anti-success statements.** If any anti-success statement applies to the current state, overall COMPLETION cannot be VERIFIED.
6. **Check the do-not-declare-success checklist.** If any item is unchecked, overall COMPLETION cannot be VERIFIED.
7. **Compute overall COMPLETION and CONFIDENCE as separate signals.**
8. **Update mira-state.json** with the full verification record before outputting the report.

### COMPLETION Status Definitions

| Status | Meaning |
|--------|---------|
| VERIFIED | All criteria confirmed by tool-call evidence. No anti-success statements apply. All checklist items checked. |
| PARTIAL | Some criteria VERIFIED, others ASSUMED or PARTIAL. No criteria FAILED. |
| ASSUMED | All criteria addressed but at least one is ASSUMED (not tool-call confirmed). |
| FAILED | One or more criteria confirmed as NOT met by tool call. |

### Evidence Requirement

**There is no code path that produces VERIFIED with an empty evidence field.**

The evidence field must contain direct tool-call output. This is the structural constraint that eliminates hallucinated completion — the most trust-damaging failure mode MIRA was designed to prevent.

---

## State File Integrity

`/mira:status` performs an integrity check on `mira-state.json` on every run. The check validates:

- All required fields are present and non-null where they should be populated
- If `success_contract.file` is non-null, the contract file actually exists on disk
- `schema_version` is present

Integrity states:
- **VALID** — all required fields present, no broken references
- **CORRUPTED** — required fields missing or null when they should be populated
- **BROKEN_REFERENCE** — a file path in mira-state.json points to a file that does not exist on disk

If integrity is CORRUPTED, `/mira:verify` and `/mira:resume` should not be run until state is repaired. The recommended recovery path is to restore mira-state.json from the embedded copy in the handoff file.

---

## Relationship to Other Components

- **`/mira:contract`** writes the success contract and populates `success_contract` in mira-state.json. This is a prerequisite for `/mira:verify`.
- **`/mira:start`** initializes mira-state.json with the task schema. Every other command reads this initialization.
- **`/mira:blocker`** records blocker entries in `blockers[]` and updates them after each alternative attempt.
- **`/mira:handoff`** embeds the full mira-state.json content in the handoff file so it can be restored in a fresh session.
- **`/mira:resume`** reads mira-state.json to restore routing context. If the file is too corrupted (3+ integrity check failures), it directs to the handoff file for recovery.
- **`/mira:report`** reads mira-state.json and the success contract to produce the final report. It is read-only — it never modifies mira-state.json.

---

## Why File-Based State Wins

Claude Code's context window decays. After approximately 40 tool calls, prompt instructions are routinely forgotten. Goals drift. Completion signals become unreliable.

mira-state.json does not decay. It is on disk. The orchestrator can always reload state from file at the start of the next context. A subagent that has never seen the original session can read mira-state.json and know exactly where the task stands — which steps completed, which criteria were VERIFIED, which blockers are open.

The file system is the enforcement mechanism. Not prompts. Not behavioral compliance. Not trust in Claude's inline judgment.
