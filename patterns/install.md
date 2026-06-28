# MIRA Pattern: Install

> Task Type: Installation and environment setup tasks
> Use when: Installing packages, tools, dependencies, or configuring environments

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

Required tools for install tasks:
- **Bash** — execute install commands (npm install, pip install, apt install, etc.)
- **Read** — verify config files, package manifests, lock files post-install
- **Write** — create config files if required by installation
- **Edit** — modify config files post-install
- **Task** — delegate to subagents for multi-step installs

Verification tools (MUST be used — no VERIFIED status without tool-call evidence):
- **Bash** — run `which {tool}`, `{tool} --version`, or equivalent to confirm install
- **Read** — read package.json, requirements.txt, or manifest to confirm dependency appears

---

## Step Decomposition

### Phase 1: Pre-install verification
1. Read the success contract: confirm the exact package name, version constraints, and target environment
2. Check current state: does the package already exist? Run `{tool} --version` or equivalent
3. If already installed at correct version → go directly to verification phase (do not reinstall)

### Phase 2: Install execution
4. Run the install command exactly as specified in the success contract
5. Capture stdout and stderr — do not discard error output
6. Check the exit code — a zero exit code is necessary but not sufficient for VERIFIED

### Phase 3: Post-install verification (required for VERIFIED status)
7. Confirm the binary or module is accessible: `which {tool}` or import test
8. Confirm the version matches the constraint: `{tool} --version`
9. Read the relevant manifest file to confirm the dependency was recorded (if applicable)
10. If any verification step fails → invoke /mira:blocker before declaring PARTIAL or FAILED

### Phase 4: State update
11. Write subagent JSON status to file:
```json
{
  "step": "{step_name}",
  "completion": "{VERIFIED|ASSUMED|PARTIAL|FAILED}",
  "confidence": "{HIGH|MEDIUM|LOW}",
  "evidence": ["{tool call that confirmed outcome}"],
  "completed_at": "{iso8601_timestamp}"
}
```
12. The orchestrator updates mira-state.json after reading this status file

---

## Failure Conditions

### F1: Install command exits non-zero
- Document: exact command, exit code, full error output
- Hypothesize root cause (missing dependency, wrong package name, permission error, network issue)
- Generate 3 alternatives before any user escalation:
  1. Most likely fix (e.g., sudo prefix, different package name, clear cache)
  2. Second alternative (e.g., install from source, use different package manager)
  3. Third alternative (e.g., version pin or downgrade)
- Invoke /mira:blocker if all 3 alternatives are exhausted

### F2: Command exits zero but binary not found
- This is an ASSUMED completion at best — never VERIFIED
- Do not declare success
- Diagnose: PATH issue, wrong install target, virtual environment not activated
- Generate 3 alternatives: fix PATH, activate environment, re-install with explicit target

### F3: Version does not match constraint
- PARTIAL at best — do not declare VERIFIED
- Options: install specific version with `@{version}` or `=={version}`, check for conflicts

### F4: Manifest not updated (e.g., package.json missing new dependency)
- ASSUMED at best if user expected `--save` behavior
- Re-run install with correct flags
- Do not declare VERIFIED until Read of manifest confirms entry

---

## VERIFIED Definition for Install Tasks

VERIFIED status requires ALL of the following confirmed by tool calls:
1. Install command exited with code 0 (captured in Bash output)
2. Binary or module is accessible (Bash: `which {tool}` or equivalent returns a path)
3. Version matches the success contract constraint (Bash: `{tool} --version` output read and confirmed)
4. Manifest file updated if the success contract requires it (Read: manifest file contains entry)

ASSUMED is the maximum status if any of the above is inferred rather than confirmed by tool call.
