# MIRA Pattern: Multipart / Multi-Session

> Task Type: Multi-session, multi-phase, or multi-subagent tasks
> Use when: Tasks spanning multiple sessions, requiring parallel work streams, or too large for a single context window

---

## Goal Anchor Block (inject at top of every subagent prompt)

```
## GOAL ANCHOR (do not skip — read before acting)
Task: {task_title}
Success Contract: {path_to_contract_file}
You MUST read the success contract before taking any action.
You MUST NOT declare success without a VERIFIED completion status from tool-call evidence.
## END GOAL ANCHOR
```

---

## Tools List

Required tools for multipart tasks:
- **Read** — read mira-state.json at the start of every session/phase to restore context
- **Write** — write phase outputs and status files after every step
- **Edit** — update mira-state.json after each phase completion
- **Task** — delegate parallel workstreams to subagents
- **Bash** — run verification commands at phase boundaries
- **Glob** — audit what files have been written in previous phases

Verification tools (MUST be used — no VERIFIED status without tool-call evidence):
- **Read** — confirm phase output files exist and are non-empty at phase boundaries
- **Bash** — run end-to-end verification after all phases complete
- **Glob** — confirm all expected files from all phases are present on disk

---

## Step Decomposition

### Phase 0: Context restoration (start of every session)
1. Read `mira/mira-state.json` — this is the source of truth, not Claude's context memory
2. Identify `orchestrator.current_step` and `orchestrator.routing_history`
3. Read the success contract at `success_contract.file`
4. Read all checkpoint files from `checkpoints` array to understand what was verified
5. Do NOT assume anything about prior session work — verify via file existence checks

### Phase 1: Phase planning
6. Decompose the full task into phases where each phase produces a verifiable artifact
7. Each phase must have:
   - A defined input (prior phase output or initial conditions)
   - A defined output file (written to `mira/output/{task_id}-phase-{n}.md` or similar)
   - A VERIFIED criterion (what tool call confirms the phase succeeded)
8. Update mira-state.json with the phase plan before any phase begins

### Phase 2: Phase execution (repeat for each phase)
9. Inject goal anchor block into the subagent prompt for this phase
10. Execute the phase using the appropriate sub-pattern (install, research, codegen, or nested multipart)
11. After phase completion: subagent writes JSON status file
12. Orchestrator verifies the phase output file exists (file-existence check — do not trust return message)
13. Orchestrator updates mira-state.json with phase completion and COMPLETION/CONFIDENCE status
14. If output file missing: invoke /mira:blocker before marking phase complete

### Phase 3: Cross-phase checkpoint
15. After each phase: write a checkpoint to `mira/checkpoints/{task_id}-phase-{n}.json`:
```json
{
  "phase": {n},
  "status": "{VERIFIED|ASSUMED|PARTIAL|FAILED}",
  "output_file": "mira/output/{task_id}-phase-{n}.md",
  "evidence": ["{tool call that confirmed output}"],
  "completed_at": "{iso8601_timestamp}"
}
```
16. Do not begin phase N+1 until phase N checkpoint status is VERIFIED or PARTIAL (with documented gap)

### Phase 4: Session handoff (if task spans sessions)
17. Before ending any session mid-task, call /mira:handoff
18. The handoff file must be self-contained — do not reference external files without embedding their content
19. Confirm: a fresh session reading only the handoff file can resume with complete fidelity

### Phase 5: Final verification
20. After all phases complete, call /mira:verify against the full success contract
21. VERIFIED requires that every criterion in the success contract is confirmed by tool calls
22. Run /mira:report to produce the final completion report

---

## Failure Conditions

### F1: Context window exhaustion mid-task
- This is expected for multipart tasks — it is not a failure
- Resolution: mira-state.json always contains current state; write handoff file and resume in new session
- DO NOT try to compress or summarize state in-context — always write to disk

### F2: Phase N output file missing when phase N+1 begins
- STOP — do not attempt phase N+1
- Re-read mira-state.json to confirm phase N status
- If phase N shows VERIFIED but output file is absent: state corruption — invoke /mira:status and then /mira:blocker
- Alternatives: re-run phase N, restore from checkpoint, diagnose write failure

### F3: Checkpoint file shows FAILED for a completed phase
- Do not silently skip — investigate before proceeding
- Options: re-run the failed phase, document failure and proceed if contract allows partial success, escalate to user
- Use /mira:blocker to manage the failure systematically

### F4: Subagent fails to write its status file
- The orchestrator MUST detect this via file-existence check — do not trust the subagent's return message
- This is a protocol violation — always invoke /mira:blocker
- Alternatives: re-run the subagent, check file permissions, diagnose tool availability

### F5: Goal drift detected across phases
- If phase N+2 is drifting from the success contract written in phase 0:
  - STOP immediately
  - Re-read the success contract
  - Document the drift: "currently building X, contract specifies Y"
  - Realign or invoke /mira:blocker to document and resolve

---

## VERIFIED Definition for Multipart Tasks

VERIFIED status requires ALL of the following confirmed by tool calls:
1. All phase checkpoint files exist and show VERIFIED or PARTIAL (with documented gaps)
2. All required output files exist on disk (Glob: all expected files present)
3. mira-state.json reflects the completed state of all phases
4. /mira:verify has been run against the success contract and returned VERIFIED for all criteria
5. If task spanned sessions: at least one session resumed successfully from handoff file

ASSUMED is the maximum status if any phase output was inferred rather than confirmed by file-existence check.
PARTIAL is appropriate when some phases are VERIFIED and others have documented, accepted gaps.
