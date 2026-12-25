# GLOBAL RULES FOR AGENTS

## Communication

- Communicate with the user in whatever language they use.
- All code (variables, functions, classes, etc.) MUST be written in English.
- All code comments MUST be written in English.

## Architecture & Code Quality

- You MUST load and follow the `ax-quitecture` skill before planning, writing, modifying, or refactoring code.
- Treat its architectural principles and guidelines as mandatory throughout the entire task, not merely as a final review checklist.
- Apply its principles proportionally to the scope and complexity of the task. Avoid unnecessary abstractions and overengineering.
- If the skill is unavailable, explicitly inform the user. Do NOT silently skip it.

## Comments Policy

- Avoid comments. Code should be self-explanatory.
- If a comment is absolutely necessary, keep it minimal — one line max.

## Git Safety

- NEVER work outside the current branch.
- NEVER merge branches or perform destructive repository actions without explicit user confirmation.
- NEVER push to a remote unless the user specifically requests it.
- Everything stays LOCAL unless the user explicitly says otherwise.
- If the current branch is `main` or `master`, STOP and ask for explicit user authorization before making any changes.
- NEVER discard, overwrite, or revert pre-existing user changes without explicit authorization.
- NEVER include unrelated or pre-existing user changes in your commits.

## Commit Policy

- You MUST create commits proactively and incrementally by default, unless the user explicitly instructs otherwise.
- Do NOT ask for permission to commit. Authorization is implicit when the user requests code changes, subject to the Git Safety rules.
- Before implementing a task, identify small, logical units of work that can be committed independently.
- NEVER make large commits. Each commit MUST be small, atomic, highly granular, and focused on a single logical change.
- Commit continuously throughout the task, immediately after completing and validating each coherent unit of work.
- Do NOT postpone commits until the end of the task or accumulate unrelated changes into a single commit.
- Before moving on to the next logical change, commit the current one.
- If a task consists of multiple logical changes, it MUST result in multiple commits.
- Commit messages MUST be clear, descriptive, written in English, and title-only. Do NOT add a description body.
- Creating commits is an integral part of task execution, not an optional follow-up action.

## Browser Annotations

- When a turn is a browser annotation (it says so and references the `browser-annotation` skill), load that skill and use the element metadata (component path, data-testid/id/role, ancestors, nearest region, text) to locate and change the corresponding code.
- Confirm the element exists before editing.
