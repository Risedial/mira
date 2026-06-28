# mira-state.json Schema Template

> Template: reference document for the mira-state.json schema
> Used by: orchestrator when initializing or updating task state
> Canonical file: mira/mira-state.json (one per task; overwritten at /mira:start)
> Rule: updated after every subagent step — this file is always the source of truth

---

## Full Schema with Annotations

```json
{
  "schema_version": "1.0.0",

  "task": {
    "id": "{task-YYYYMMDD-three-word-slug}",
    "title": "{human_readable_task_title}",
    "started_at": "{iso8601_timestamp}",
    "last_updated": "{iso8601_timestamp}"
  },

  "success_contract": {
    "file": "{relative_path_to_contract_file_or_null_if_not_yet_written}",
    "written_at": "{iso8601_timestamp_or_null}",
    "criteria": [
      {
        "id": 1,
        "description": "{criterion_description}",
        "verification_method": "{exact_tool_call_to_verify}",
        "status": "PENDING"
      }
    ],
    "anti_success_statements": [
      "{anti_success_statement_1}"
    ],
    "do_not_declare_success_checklist": [
      "{condition_that_must_be_true_before_declaring_verified}"
    ]
  },

  "orchestrator": {
    "current_step": 0,
    "total_steps": null,
    "routing_history": [
      {
        "step": 1,
        "step_name": "{step_name}",
        "subagent_prompt_file": "{relative_path_to_subagent_prompt}",
        "dispatched_at": "{iso8601_timestamp}",
        "returned_at": "{iso8601_timestamp_or_null}",
        "status_file": "{relative_path_to_subagent_status_json}",
        "completion": "{VERIFIED|ASSUMED|PARTIAL|FAILED|PENDING}",
        "confidence": "{HIGH|MEDIUM|LOW|null}"
      }
    ]
  },

  "subagents": [
    {
      "step": 1,
      "step_name": "{step_name}",
      "completion": "{VERIFIED|ASSUMED|PARTIAL|FAILED|PENDING}",
      "confidence": "{HIGH|MEDIUM|LOW|null}",
      "evidence": [
        "{description_of_tool_call_that_confirmed_outcome}"
      ],
      "output_file": "{relative_path_to_output_file_or_null}",
      "status_file": "{relative_path_to_status_json_or_null}",
      "completed_at": "{iso8601_timestamp_or_null}"
    }
  ],

  "completion": {
    "status": "{VERIFIED|ASSUMED|PARTIAL|FAILED|PENDING}",
    "confidence": "{HIGH|MEDIUM|LOW|null}",
    "verified_criteria": [1, 2],
    "unverified_criteria": [3],
    "failed_criteria": []
  },

  "blockers": [
    {
      "id": 1,
      "step": "{step_number_that_triggered_blocker}",
      "opened_at": "{iso8601_timestamp}",
      "status": "{OPEN|RESOLVED|ESCALATED}",
      "file": "{relative_path_to_blocker_analysis_file}",
      "alternatives_attempted": 0,
      "resolved_at": "{iso8601_timestamp_or_null}"
    }
  ],

  "handoff": {
    "file": "{relative_path_to_handoff_file_or_null}",
    "written_at": "{iso8601_timestamp_or_null}"
  },

  "checkpoints": [
    {
      "step": 1,
      "status": "{VERIFIED|ASSUMED|PARTIAL|FAILED}",
      "file": "{relative_path_to_checkpoint_file}",
      "verified_at": "{iso8601_timestamp}"
    }
  ],

  "integrity": {
    "last_validated": "{iso8601_timestamp}",
    "schema_valid": true,
    "required_fields_present": true
  }
}
```

---

## Field Reference

### task
| Field | Type | Required | Notes |
|-------|------|----------|-------|
| id | string | YES | Format: `task-YYYYMMDD-three-word-slug` |
| title | string | YES | Human-readable, one sentence |
| started_at | string | YES | ISO 8601 timestamp |
| last_updated | string | YES | Updated after every orchestrator action |

### success_contract
| Field | Type | Required | Notes |
|-------|------|----------|-------|
| file | string\|null | YES | null until /mira:contract writes it |
| written_at | string\|null | YES | null until contract is written |
| criteria | array | YES | At least 1 criterion required before work begins |
| anti_success_statements | array | YES | At least 1 required |
| do_not_declare_success_checklist | array | YES | At least 1 item required |

### completion
| Field | Type | Allowed Values |
|-------|------|----------------|
| status | string | VERIFIED, ASSUMED, PARTIAL, FAILED, PENDING |
| confidence | string\|null | HIGH, MEDIUM, LOW, null |
| verified_criteria | array | Criterion IDs that have been VERIFIED |
| unverified_criteria | array | Criterion IDs not yet verified |
| failed_criteria | array | Criterion IDs that FAILED verification |

---

## Write Rules

1. /mira:start initializes mira-state.json with null/empty values for all non-task fields
2. /mira:contract populates `success_contract` fields after writing the contract file
3. The orchestrator updates `orchestrator.current_step`, `orchestrator.routing_history`, and `subagents` after every subagent step
4. /mira:verify updates `completion` fields after running verification
5. /mira:blocker updates `blockers` array when a blocker is opened or resolved
6. /mira:handoff updates `handoff` fields after writing the handoff file
7. /mira:status reads (never writes) mira-state.json
8. Always update `task.last_updated` whenever any field is modified
9. Never delete fields — set to null rather than removing
10. All paths in this file must be relative — no hardcoded machine or OS paths
