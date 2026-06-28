# Blocker Analysis Template

> Template: fill in all {placeholders} when a step fails and /mira:blocker is invoked
> Used by: /mira:blocker command
> Output path: mira/blockers/{task_id}-blocker-{n}.md

---

**Task ID:** {task_id}
**Step that failed:** {step_number} — {step_name}
**Blocker number:** {n} (n-th blocker encountered in this task)
**Opened at:** {iso8601_timestamp}
**Status:** {OPEN|RESOLVED|ESCALATED}

---

## Failure Documentation

### What was attempted

{exact_description_of_the_action_that_failed}

> Be specific: exact command, exact file path, exact tool call. Do not summarize.

### What failed

{exact_error_output_or_observed_failure_state}

> Paste the exact error message, exit code, or description of the wrong outcome. Do not paraphrase.

### What was expected

{what_the_step_was_supposed_to_produce_per_success_contract}

---

## Root Cause Hypothesis

{hypothesis_about_why_this_failed}

> Reason from first principles. What structural or environmental condition would produce this failure?
> Examples: missing dependency, wrong file path, permission error, version mismatch, network issue, logic error.

---

## Three Alternatives

Generated in order of likelihood. Execute in sequence. Do not skip to alternative 3 before attempting 1 and 2.

### Alternative 1 (Most Likely Fix)

**Hypothesis:** {why_this_alternative_should_resolve_the_failure}
**Action:** {exact_steps_to_execute}
**Verification:** {how_to_confirm_this_alternative_resolved_the_failure}
**Result:** {RESOLVED|FAILED|PENDING}
**Notes:** {outcome_if_attempted}

### Alternative 2

**Hypothesis:** {why_this_alternative_might_resolve_the_failure}
**Action:** {exact_steps_to_execute}
**Verification:** {how_to_confirm_this_alternative_resolved_the_failure}
**Result:** {RESOLVED|FAILED|PENDING}
**Notes:** {outcome_if_attempted}

### Alternative 3

**Hypothesis:** {why_this_alternative_might_resolve_the_failure}
**Action:** {exact_steps_to_execute}
**Verification:** {how_to_confirm_this_alternative_resolved_the_failure}
**Result:** {RESOLVED|FAILED|PENDING}
**Notes:** {outcome_if_attempted}

---

## Resolution

> Complete this section only after all three alternatives have been attempted or one resolves the failure.

**Resolved by:** {Alternative 1|Alternative 2|Alternative 3|ESCALATED}
**Resolution summary:** {what_was_done_and_what_confirmed_it_worked}
**Closed at:** {iso8601_timestamp}

---

## Escalation (only if all 3 alternatives failed)

> Fill this section only if all 3 alternatives are exhausted without resolution.

**Escalation required:** YES
**User question:** {specific_question_for_user_with_context_from_all_3_failed_alternatives}
**Alternatives attempted:**
1. {alternative_1_summary_and_outcome}
2. {alternative_2_summary_and_outcome}
3. {alternative_3_summary_and_outcome}

**What user input is needed:** {exactly_what_decision_or_information_only_the_user_can_provide}
