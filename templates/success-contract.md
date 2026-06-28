# Success Contract: {task_title}

> Template: fill in all {placeholders} before writing to disk
> Written by: /mira:contract
> Output path: mira/contracts/{task_id}-contract.md

---

**Task ID:** {task_id}
**Written at:** {iso8601_timestamp}
**Status:** IMMUTABLE — do not modify after writing. If the goal changes, a new contract is required.

---

## Actual Goal

{actual_goal_one_sentence_precise}

> This is not the list of steps. This is the end state that must be true when the task is done.

---

## Verifiable Success Criteria

Each criterion must be verifiable by an actual tool call. "Looks right" and "should work" are not verification methods.

| # | Criterion | Verification Method (exact tool call) | Status |
|---|-----------|---------------------------------------|--------|
| 1 | {criterion_1_description} | {exact_tool_and_command_to_verify} | PENDING |
| 2 | {criterion_2_description} | {exact_tool_and_command_to_verify} | PENDING |
| 3 | {criterion_3_description} | {exact_tool_and_command_to_verify} | PENDING |

> Add or remove rows as needed. Every criterion must have a concrete verification method.

---

## Anti-Success Statements

These outcomes would appear to be success but are not. Do not declare VERIFIED if any of these apply.

- {anti_success_1}: e.g., "The package install command exited 0 but the binary is not on PATH"
- {anti_success_2}: e.g., "The file was written but contains placeholder content, not the real implementation"
- {anti_success_3}: e.g., "Tests pass in isolation but the build fails"

---

## Do-Not-Declare-Success Checklist

All of the following must be true before declaring VERIFIED. Check each with a tool call.

- [ ] {condition_1}: e.g., All required files exist on disk (confirmed by Read)
- [ ] {condition_2}: e.g., All tests pass (confirmed by Bash: test command exits 0)
- [ ] {condition_3}: e.g., No anti-success statement applies (confirmed by reviewing each one)
- [ ] /mira:verify has been run and returned VERIFIED for ALL criteria above
- [ ] mira-state.json completion.status has been updated to reflect this verification

---

## Notes

{optional_notes_about_ambiguities_or_scope_decisions}

> Use this section to document any scope decisions made at contract-write time.
> If a gap in the specification was resolved here, record the resolution and its rationale.
