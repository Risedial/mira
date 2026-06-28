# MIRA Pattern: Code Generation

> Task Type: Code generation, refactoring, feature implementation, and file writing tasks
> Use when: Writing new code, modifying existing files, implementing features, fixing bugs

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

Required tools for code generation tasks:
- **Read** — read existing files before any modification (mandatory — never edit without reading)
- **Edit** — modify existing files (prefer over Write for existing files)
- **Write** — create new files
- **Bash** — run tests, linters, formatters, build commands post-generation
- **Glob** — locate files to be read or modified
- **Grep** — search for existing implementations, imports, patterns to avoid duplication
- **Task** — delegate parallel generation work to subagents

Verification tools (MUST be used — no VERIFIED status without tool-call evidence):
- **Read** — read back every file written to confirm content on disk matches intent
- **Bash** — run tests (`npm test`, `pytest`, etc.) to confirm generated code is functional
- **Bash** — run linter to confirm no syntax errors (`eslint`, `pyflakes`, etc.)

---

## Step Decomposition

### Phase 1: Pre-generation analysis
1. Read the success contract: identify exactly which files must be created/modified and what they must contain
2. Read all files that will be modified — never write without reading first
3. Grep for existing implementations of the target functionality — do not duplicate
4. Identify dependencies: imports required, interfaces to implement, types to satisfy

### Phase 2: Implementation plan
5. Decompose into discrete file-level steps (one subagent per file or per logical unit)
6. Identify the order: write dependencies before consumers
7. For each file: document intent before writing (what this file does, what it exports)

### Phase 3: Code generation
8. Write or edit each file per the implementation plan
9. After each Write/Edit: Read the file back to confirm the content is correct on disk
10. Do not proceed to the next file if the previous file's Read-back fails

### Phase 4: Verification (required for VERIFIED status)
11. Run tests: `{test_command}` — capture exit code and output
12. If tests fail: do not declare VERIFIED — invoke /mira:blocker
13. Run linter if applicable: `{lint_command}` — confirm zero errors
14. If tests pass: confirm which specific test cases cover the new code (cite test names)

### Phase 5: State update
15. Write subagent JSON status to file:
```json
{
  "step": "{step_name}",
  "completion": "{VERIFIED|ASSUMED|PARTIAL|FAILED}",
  "confidence": "{HIGH|MEDIUM|LOW}",
  "evidence": [
    "Read: {filepath} confirmed non-empty after Write",
    "Bash: {test_command} exited 0, {n} tests passed"
  ],
  "files_written": ["{filepath1}", "{filepath2}"],
  "completed_at": "{iso8601_timestamp}"
}
```
16. The orchestrator updates mira-state.json after reading this status file

---

## Failure Conditions

### F1: Tests fail after generation
- Status: FAILED — do not declare VERIFIED or ASSUMED
- Diagnose: read the test output carefully; identify the failing assertion
- Generate 3 alternatives:
  1. Fix the implementation (most common)
  2. Fix the test if the test is wrong (rare — must document reasoning)
  3. Check for environment/dependency issue
- Invoke /mira:blocker if all 3 alternatives are exhausted

### F2: File write appears to succeed but Read-back fails or shows wrong content
- This is a system-level issue — do not proceed
- Alternatives: re-attempt Write, check file permissions, check path
- Invoke /mira:blocker if re-attempt fails

### F3: Generated code passes tests but introduces regressions in other test suites
- Status: PARTIAL — the new code works but the system is broken
- Do not declare VERIFIED
- Identify the regression scope and invoke /mira:blocker

### F4: No tests exist for the generated code
- Status: ASSUMED at best — functional correctness cannot be VERIFIED without tests
- Disclose explicitly: "ASSUMED — no test coverage exists for this output"
- Do not silently upgrade to VERIFIED

### F5: Goal substitution risk
- If during generation you realize the literal request differs from the underlying intent:
  - STOP before writing
  - Document the discrepancy
  - Re-read the success contract to determine which interpretation is correct
  - Do not substitute an easier implementation silently

---

## VERIFIED Definition for Code Generation Tasks

VERIFIED status requires ALL of the following confirmed by tool calls:
1. All required files exist on disk (Read: each file read back successfully after Write/Edit)
2. File content matches intent (Read: content confirmed, not just existence)
3. Tests pass (Bash: test command exits 0, output confirms relevant tests ran)
4. No lint errors (Bash: linter exits 0, or explicitly noted as not applicable with reason)

ASSUMED is the maximum status if tests were not run or files were not read back after writing.
