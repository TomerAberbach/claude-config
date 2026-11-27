---
name: finish-commit
description: |
  Use when a commit's work is complete and needs its final passes, or when asked
  to "finish", "polish", or "wrap up" a commit: select the review and cleanup
  skills the commit needs, run them in stages, and describe the commit.
argument-hint:
  '[revisions or edits to finish, passes to add or skip, or guidance]'
---

Finish the commit: select the review and cleanup skills its changes need, run
them in stages, verify the result, and describe the commit.

# Target

```!
~/.claude/scripts/show-commit.sh 2>&1 || true
```

Arguments: $ARGUMENTS

- Finish the revisions named in the arguments if given. Otherwise finish the
  current commit shown above
- If the arguments name follow-up edits within the current commit, select passes
  from those edits and give each pass only those edits as its target
- If the arguments name no revisions and the commit has no changes, ask the user
  what to finish and stop
- The arguments can also add or skip passes, overriding the conditions in
  "Passes". Run an added pass that changes code at the end of the structure
  stage, and any other added pass at the end of the text stage

# Principles

- Invoke each selected pass with the Skill tool, in this session or in the
  subagent that "Reviewing" assigns it. Don't imitate a pass from memory, and
  don't report a pass as run unless it was invoked
- Run each pass once, in stage order, even when a later pass changes code that
  an earlier pass covered. The order puts passes that change code before the
  passes that describe it
- Stay inside the commit's purpose. Report a finding whose fix is outside it
  instead of fixing it
- End a pass where its skill would stop, report, or wait for the user. Save its
  proposals and questions for the report, and continue with the next pass
- After the workflow starts, stop it only for a regression the commit itself
  caused that you can't fix without a decision from the user. For a regression a
  pass or an applied finding caused, follow "Fixing mistakes"
- Never push, open a pull request, or start a new commit unless the arguments
  ask for it. The exception is the `jj new` in step 4 of "Finishing other
  revisions"

# Workflow

If the arguments name any revision other than the current commit, follow
"Finishing other revisions", then report as in "Reporting".

Before each pass that edits files, before the review stage, and before each
group of findings you apply, record the commit ID with
`jj log -r @ --no-graph -T commit_id`.

1. Baseline:
   1. Run the project's checks (format, lint, typecheck, and the tests for the
      changed files). Fix failures the commit caused. If a failure is unrelated
      to the files and behavior the commit changes, record it and continue
   2. Select the passes from the diff, using "Passes". Tell the user in one line
      which passes you will run
   3. Run `/reconcile-tests` if selected
2. Review: run the selected review passes concurrently, as in "Reviewing"
3. Apply: once every reviewer has returned, apply the findings, as in "Applying"
4. Structure: run the selected structure passes in order, then the typecheck and
   the tests for the changed files. Fix what the passes broke
5. Text: run the selected text passes in order. After a pass that renames or
   extracts code, run the typecheck and the tests for the changed files
6. Finish:
   1. Run the check the project's instructions name. If they name none, rerun
      the checks from stage 1
   2. Invoke `/jj-describe`
   3. Report as in "Reporting"

# Passes

| Stage     | Pass                            | Run when the commit                                                                                                                    |
| --------- | ------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------- |
| Baseline  | `/reconcile-tests`              | Adds, changes, or removes behavior without matching test changes                                                                       |
| Review    | `/code-review`                  | Changes code, or config that affects behavior                                                                                          |
| Review    | `/security-review`              | Touches untrusted input, authentication, authorization, secrets, personal data, network or file access, subprocesses, or CI            |
| Review    | `/simplify`                     | Adds or restructures code                                                                                                              |
| Structure | `/stratify`                     | Adds a function, class, or module, or adds a step to an existing one                                                                   |
| Structure | `/outlaw-states`                | Adds or changes a type, schema, or stored or shared state                                                                              |
| Text      | `/prune-comments`               | Adds or changes a comment, or changes code a comment describes                                                                         |
| Text      | `/reconcile-language`           | Adds or renames a domain term, in a project with a `glossary.md`                                                                       |
| Text      | `/reconcile-agent-instructions` | Changes a command, path, convention, or behavior that the agent instructions describe, or adds a constraint a newcomer would get wrong |
| Text      | `/humanize`                     | Adds or rewrites documentation other than agent instructions                                                                           |

- Select from the diff at stage 1. For the structure and text passes, also
  select a pass whose condition the applied findings meet
- Skip the baseline, review, and structure passes for a commit that contains
  only formatting, generated files, or mechanical renames

Arguments for the passes:

- `/code-review`: `medium` and the target
- `/security-review` and `/simplify`: the target
- `/reconcile-agent-instructions`: the agent instruction files that cover the
  changed code
- `/humanize`: the documentation files the commit changes

The target of a review pass is "the current `jj` commit, shown by `jj diff`",
because the review passes default to `git diff`. For follow-up edits, describe
those edits instead.

# Reviewing

Launch one subagent per selected review pass, all in one message. If only one is
selected, invoke it in this session with the same read-only rule. Give each
subagent:

- The repository path, and the one skill to invoke with its arguments
- The read-only rule: edit no files, and run no command that changes the
  repository. This overrides the skill's own instructions to apply fixes, so
  `/simplify` ends after its review phase
- The output: every finding with its file, line, problem, concrete cost or
  failure, and proposed fix, returned as text

Edit no files while a reviewer is running.

# Applying

1. Merge findings that point at the same line or mechanism, keeping the
   strongest evidence
2. Open the cited code for each finding. Drop the findings the code contradicts,
   and record why
3. Where fixes conflict, prefer security and correctness fixes over cleanup.
   Drop a cleanup on code that another fix replaces
4. Apply the security and correctness fixes first, then the cleanups, in groups
   that touch the same code. Run the typecheck after each group
5. Skip a cleanup that would change intended behavior. Save a fix that needs a
   decision from the user for the report
6. Run the tests for the changed files
7. Re-read the diff of the applied fixes for correctness only. Fix a defect you
   find, and don't launch another review

# Finishing other revisions

1. Record the change IDs of the current commit and its parents with
   `jj log -r '@ | @-'`, and whether the current commit is empty
2. For each revision, oldest first:
   1. If the revision is immutable, report it and skip it
   2. Run `jj edit <change ID>`, then stages 1 to 6 of the workflow without the
      report
   3. Check `jj log -r 'conflicts()'`. If finishing the revision caused a
      conflict in a descendant, run `jj edit` on that descendant and invoke
      `/jj-resolve-conflicts` before continuing
3. Return with `jj edit <recorded change ID>`
4. If the recorded commit was empty and `jj` abandoned it, return with
   `jj new <recorded parent change IDs>` instead

# Reporting

- A table with one row per pass: what it changed, "no changes", or "skipped" and
  the condition the commit didn't meet
- The findings dropped or merged, one line each
- The check results
- Questions and proposals from the passes, in one numbered list so the user can
  answer by number
- Findings left unfixed, and why

# Fixing mistakes

- A pass or a group of findings broke the code and the fix is unclear: run
  `jj restore --from <commit ID>` with the ID recorded before it, rerun the
  tests, and report the finding as unfixed
- A pass changed files outside the commit's purpose: run
  `jj restore --from <commit ID> <files>` and report the finding instead
- Context was summarized partway through: check which passes you invoked before
  continuing, and run the ones you can't confirm, even though one may run twice
- A reviewer failed or edited files: restore the files it edited from the commit
  ID recorded before the review stage, invoke its skill in this session with the
  read-only rule, and say so in the report
