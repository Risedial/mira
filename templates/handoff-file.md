# Handoff File: {task_title}

> Template: fill in all {placeholders} when /mira:handoff is invoked
> Used by: /mira:handoff command
> Output path: mira/handoffs/{task_id}-handoff.md
> CRITICAL: This file must be self-contained. A fresh session reading ONLY this file must be able to resume the task with complete fidelity. No external references without embedded content.

---

**Task ID:** {task_id}
**Task title:** {task_title}
**Handoff written at:** {iso8601_timestamp}
**Session ending:** {reason_session_is_ending — context limit|explicit handoff|blocker|scheduled}
**Resume command:** `/mira:resume` then reference this file path

---

## Task Overview

### Actual Goal (from success contract)

{actual_goal_copied_verbatim_from_success_contract}

### Success Criteria (from success contract)

| # | Criterion | Verification Method | Current Status |
|---|-----------|---------------------|----------------|
| 1 | {criterion_1} | {verification_method_1} | {VERIFIED|PENDING|FAILED} |
| 2 | {criterion_2} | {verification_method_2} | {VERIFIED|PENDING|FAILED} |
| 3 | {criterion_3} | {verification_method_3} | {VERIFIED|PENDING|FAILED} |

### Anti-Success Statements (do not declare success if any apply)

- {anti_success_1}
- {anti_success_2}

---

## Current State

### What has been completed (VERIFIED)

{list_of_steps_with_VERIFIED_status_and_tool_call_evidence}

> For each completed step: name the step, state its completion status, and cite the tool call evidence.
> Example: "Step 2 — Install dependencies: VERIFIED. Bash: `npm install` exited 0, `node --version` returned v20.x"

### What is in progress or PARTIAL

{list_of_steps_with_PARTIAL_status_and_what_remains}

### What has not been started

{list_of_remaining_steps_not_yet_attempted}

### Current blockers (if any)

{description_of_any_active_blockers_including_alternatives_already_tried}

---

## Resume Instructions

A fresh session MUST follow these steps in order:

1. Run `/mira:resume` — it will read mira-state.json to confirm current state
2. Confirm that mira-state.json `orchestrator.current_step` matches: **{current_step_number}**
3. Next action: {exactly_what_the_next_session_should_do_first}
4. After completing next action: {what_to_do_after_next_action}
5. Continue from step {next_step_number} of {total_steps}

### Next subagent prompt (if mid-step)

{if_a_subagent_was_in_progress_when_handoff_occurred_embed_the_prompt_here}

> If no subagent was in progress, write "N/A — handoff occurred between steps."

---

## Embedded Context

> Embed any file content that the resuming session will need but cannot be assumed to find via tool calls.
> This section makes the handoff file self-contained.

### mira-state.json (current snapshot)

```json
{embed_full_mira_state_json_content_here}
```

### Key output files (embed content of files needed to resume)

#### {output_file_1_path}

```
{output_file_1_content}
```

#### {output_file_2_path}

```
{output_file_2_content}
```

> Add additional output files as needed. If no output files are needed to resume, write "N/A."

---

## Handoff Integrity Check

Before writing this file, confirm all of the following:

- [ ] Actual goal is copied verbatim from the success contract (not paraphrased)
- [ ] All VERIFIED criteria cite their tool-call evidence
- [ ] mira-state.json content is embedded, not referenced
- [ ] Resume instructions are specific enough that no prior context is needed
- [ ] No section says "see {other_file} for details" without embedding that file's content
- [ ] Relative paths used throughout — no hardcoded machine or OS paths
