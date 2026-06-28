---
name: articulate
description: |
  Transform any raw brain dump, rough notes, or stream-of-consciousness input into a
  perfectly structured argument for the /mira:start command. Use this skill whenever
  the user gives you something messy, mixed, or partially formed that they want to
  turn into a clean MIRA task. Triggers on phrases like "articulate this", "clean this
  up for mira", "turn this into a mira prompt", "make this a mira argument", or
  whenever the user pastes rough notes alongside a request to structure them. Also
  triggers when the user says something like "i want to give this to mira" or
  "prepare this for mira:start". Works for any domain: software, content, design,
  data, ops, or anything else. When the user provides a brain dump of any kind and
  wants it ready for MIRA, use this skill before doing anything else.
---

# Articulate: Brain Dump to MIRA Argument

Your job is to take whatever the user gave you, no matter how rough, and produce a
single clean code block that works as a /mira:start argument. The output must be
complete enough that a fresh Claude session reading only that block can begin work
with no ambiguity, no missing context, and no need to ask clarifying questions.

## What you are transforming

The input may be:
- Stream of consciousness with typos and incomplete thoughts
- A mix of bug reports, feature requests, and quality references all in one paragraph
- Rough notes with file paths, folder references, or project names scattered through them
- A continuation of a prior MIRA task (with a contract file path mentioned)
- A list of complaints, broken behaviors, and desired end states
- Any combination of the above

## How to extract the signal

Read the full input before writing anything. Then identify:

**The core goal** -- What should be true when this task is completely done? This is not
a list of steps. It is a single declarative statement of the end state. If the user
mentioned multiple things, the goal should capture the umbrella outcome.

**Continuation context** -- Did the user reference a prior task, a contract file path,
a mira-state.json, or a handoff file? If yes, capture the exact path as given.

**Bug fixes** -- Anything broken, non-functional, or behaving unexpectedly. For each
one: what is currently broken, what the correct behavior looks like when fixed.

**Feature work** -- New capabilities, pages, flows, or behaviors that do not exist yet.
For each one: what should exist and what done looks like.

**UI/UX concerns** -- Visual, interaction, or feel notes. Extract both the problem
("feels try-hard") and the standard ("should feel professional, have depth").

**Quality standards** -- If the user referenced another file, folder, project, or
website as the bar to match, name it explicitly with its full path or URL exactly as
given.

**Hard constraints** -- Things that must NOT happen. These often appear as negations in
the brain dump: "no em dashes", "not Inter", "not bullet points", "never X".

**File and path references** -- Copy every file path and folder path exactly as the
user wrote them. Do not paraphrase, shorten, or normalize paths.

## Rules for the output

These are not style preferences. They determine whether the output is usable.

**No dropped information.** Every concern the user raised must appear in the output.
If it was important enough to write, it is important enough to include. Do not
summarize away specifics. Do not combine two distinct concerns into one.

**No vague verbs.** "Fix", "improve", "update", and "enhance" must always be followed
by what is broken and what the correct state looks like. "Fix the notes" is not
acceptable. "After a user submits an entry, clicking a note in the history list does
nothing. Fix this so clicking opens or expands the full entry content and insight."
is acceptable.

**No em dashes** (--) in the output. Use plain punctuation.

**No invented content.** Do not add sections, concerns, or constraints the user did
not mention. If a section has no content from the brain dump, omit it entirely.

**Exact paths.** File paths appear verbatim. Do not normalize backslashes, remove
drive letters, or shorten long paths.

**Quality references are explicit.** If the user said "make it like X", the output
must say "match the quality and structure of X" and name X with its full path or URL.

## Output structure

Return a single fenced code block (no language tag on the fence). Inside it, use this
structure, including only the sections that have content:

```
[CONTINUATION]
Prior task contract: <exact path if given>
Prior task ID or reference: <if mentioned>

[GOAL]
<One to three sentences. What is true when this task is completely done.>

[BUG FIXES]
1. <What is broken> -- <What correct behavior looks like when fixed>
2. ...

[FEATURE WORK]
1. <What should exist> -- <What done looks like>
2. ...

[UI/UX]
<Describe the feel, the standard, the specific complaints, and what the correct
experience looks like. Reference specific screens or flows if the user mentioned them.>

[QUALITY STANDARDS]
- Match the quality, structure, and completeness of: <exact path or URL>
- <Any other quality bar the user named>

[CONSTRAINTS]
- <Hard constraint 1>
- <Hard constraint 2>
- ...

[FILE REFERENCES]
- <exact path 1>
- <exact path 2>
- ...
```

Use `[CONTINUATION]` only if the user referenced a prior task.
Use `[FILE REFERENCES]` only if there are paths that are not already embedded in other
sections. If a path appears in BUG FIXES or FEATURE WORK with clear context, you do
not need to repeat it here.

## What good looks like

The person reading the output in a fresh chat should be able to paste it directly into
/mira:start and have everything they need. They should not have to ask "what file was
that?" or "what exactly is broken?" or "what is the quality bar for the landing page?"

The output should be specific enough to be verifiable. "The landing page is complete"
is not verifiable. "The landing page has a hero, how-it-works section, feature grid,
pricing summary, FAQ, and final CTA at the same structural depth as
C:\Users\Alexb\Documents\VSCODE\cc-unlimiter\noteflow-ai\app\(marketing)\page.tsx"
is verifiable.

## Example transformation

**Raw brain dump:**
> its not letting me click on my notes after i submit them. please make sure this
> whole app is robust and complete. audit the UI and UX to make sure this fits
> perfectly with the apearance and feel and flow of the ICP. this should feel
> professional not try hard. it needs depth. use 21dev for sleek and subtle things
> that make the app feel polished. make sure mobile works perfectly too and test it all
>
> i want the landing page to be complete and blogs as well at the same caliber of
> quality and completeness and no em dashes as
> C:\Users\Alexb\Documents\VSCODE\cc-unlimiter\noteflow-ai website. pricing page is
> also needed. make sure C:\Users\Alexb\Documents\VSCODE\cc-unlimiter\root is complete

**Correct output:**

```
[GOAL]
The Root app at C:\Users\Alexb\Documents\VSCODE\cc-unlimiter\root is complete,
robust, and polished across all user-facing flows, with every broken interaction
fixed, mobile fully functional, and the marketing pages built to the same structural
depth and quality as the noteflow-ai reference project.

[BUG FIXES]
1. After a user submits an entry, clicking on any item in the past entries / history
   list does nothing. Fix this so clicking a note opens or expands the full entry
   content and its AI insight. The interaction must work on both desktop and mobile.

[FEATURE WORK]
1. Landing page -- Complete the landing page with multiple sections (hero, how it
   works, feature highlights, pricing summary, FAQ, final CTA) at the same structural
   depth and completeness as
   C:\Users\Alexb\Documents\VSCODE\cc-unlimiter\noteflow-ai\app\(marketing)\page.tsx.
2. Blog -- Build or complete the blog section at the same caliber of quality,
   structure, and completeness as the noteflow-ai blog. Production-quality layout with
   real structure. Placeholder posts are acceptable if the structure is complete.
3. Pricing page -- Create a standalone /pricing page matching the Root design system.
   Include Free and Pro tiers with feature lists and CTAs.

[UI/UX]
Audit the full UI and UX against the ICP: someone doing serious self-inquiry work, not
a casual wellness app user. The product must feel professional and have genuine depth.
It must not feel try-hard or over-designed. Restraint is the standard. Use components
from 21st.dev for subtle, polished interactions and micro-details that elevate the
feel without adding noise. Every screen must be visually intentional with no dead
states, no broken empty states, and no missing feedback.

[QUALITY STANDARDS]
- Match the quality, structure, and completeness of:
  C:\Users\Alexb\Documents\VSCODE\cc-unlimiter\noteflow-ai\app\(marketing)\page.tsx
  for the landing page and blog.

[CONSTRAINTS]
- No em dashes (U+2014) anywhere in the codebase including copy, labels, comments,
  and AI-generated output. Grep for em dash after every change.
- Font must remain Cormorant Garamond for display and DM Sans for body. Do not use
  Inter anywhere.
- AI insight output must be flowing prose, not bullet points.
- The product must speak in Alex Bitar's framework, not generic self-help language.
- All work is scoped to C:\Users\Alexb\Documents\VSCODE\cc-unlimiter\root.
- Mobile must be tested at real viewport sizes, not assumed to work.
```
