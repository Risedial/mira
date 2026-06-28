# MIRA Pattern: Research

> Task Type: Research, investigation, information gathering, and analysis tasks
> Use when: Exploring codebases, reading documentation, gathering facts, analyzing options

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

Required tools for research tasks:
- **Read** — read source files, documentation, configuration, manifests
- **Grep** — search for patterns across the codebase
- **Glob** — find files matching patterns
- **Bash** — run commands to gather system information, test behavior
- **Task** — delegate parallel research streams to subagents
- **Write** — write research findings to output file (always required)

Verification tools (MUST be used — no VERIFIED status without tool-call evidence):
- **Read** — confirm the output file was written and contains the expected findings
- **Bash** — confirm any factual claims that can be tested (e.g., `grep -c {pattern} {file}` to confirm count)

---

## Step Decomposition

### Phase 1: Scope definition
1. Read the success contract: identify the exact research question(s) to be answered
2. Define what "done" looks like: what specific facts, files, or answers must the output contain?
3. Identify source materials: which files, directories, or systems to investigate

### Phase 2: Information gathering
4. Use Read, Grep, and Glob systematically — do not rely on memory or prior knowledge
5. For each finding, note the exact file path and line number (tool-call provenance)
6. Track what has been read vs. what remains — do not declare complete if sources are unread

### Phase 3: Analysis and synthesis
7. Synthesize findings against the success contract criteria
8. Identify gaps: which criteria are still unverified by a tool call?
9. If gaps exist: read additional sources or generate 3 alternatives for gap resolution

### Phase 4: Output writing (required for VERIFIED status)
10. Write findings to output file at `mira/output/{task_id}-research.md`
11. Every factual claim in the output MUST cite its source: `(Source: {filepath}:{line})`
12. Claims without source citations are ASSUMED, not VERIFIED

### Phase 5: State update
13. Write subagent JSON status to file:
```json
{
  "step": "{step_name}",
  "completion": "{VERIFIED|ASSUMED|PARTIAL|FAILED}",
  "confidence": "{HIGH|MEDIUM|LOW}",
  "evidence": ["{Read call that confirmed output file exists and is non-empty}"],
  "output_file": "mira/output/{task_id}-research.md",
  "completed_at": "{iso8601_timestamp}"
}
```
14. The orchestrator updates mira-state.json after reading this status file

---

## Failure Conditions

### F1: Source files not found
- Do not infer content of unread files
- Alternatives: try different file paths, use Glob to locate the file, check if directory exists
- If genuinely absent: document the gap explicitly in output (do not omit or paper over)

### F2: Conflicting information across sources
- Do not resolve conflicts by choosing the source that supports a preferred answer
- Document the conflict explicitly: "Source A says X (filepath:line), Source B says Y (filepath:line)"
- Status: PARTIAL — conflict must be disclosed

### F3: Research question is unanswerable from available sources
- Status: PARTIAL or FAILED depending on how many criteria are answered
- Do not hypothesize an answer as if it were found
- Document exactly which criteria have no source-backed answer

### F4: Output file not written
- Status cannot be VERIFIED — output file existence is a required verification step
- Re-attempt the Write call before updating status
- If Write fails: invoke /mira:blocker

---

## VERIFIED Definition for Research Tasks

VERIFIED status requires ALL of the following confirmed by tool calls:
1. Output file exists on disk (Read: file read back successfully after Write)
2. Output file is non-empty (Read: confirmed content present)
3. Every factual claim in the output cites its source with file path provenance
4. All criteria in the success contract are answered with source-cited evidence

ASSUMED is the maximum status if any research finding lacks a tool-call-backed source citation.
PARTIAL is appropriate when some criteria are answered and others are not.
