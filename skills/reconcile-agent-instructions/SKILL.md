---
name: reconcile-agent-instructions
description: |
  Update the project's agent instructions (CLAUDE.md, AGENTS.md, skills, rules,
  subagents, and commands) to match the code and conventions they describe.
argument-hint: '[file, directory, or skill name, or extra guidance]'
---

Update the project's agent instructions (CLAUDE.md, AGENTS.md, skills, rules,
subagents, and commands) to match the code and conventions they describe.

# Agent instruction files

```!
{ timeout 20 find . \( -name node_modules -o -name .git -o -name .jj -o -path '*/.claude/worktrees' \) -prune -o \( -name CLAUDE.md -o -name AGENTS.md -o -path '*/.claude/skills/*/SKILL.md' -o -path '*/.claude/rules/*.md' -o -path '*/.claude/agents/*.md' -o -path '*/.claude/commands/*.md' \) -exec wc -l {} + 2>&1 || echo '[The search failed or timed out, so the list may be incomplete]'; } | head -c 20000
```

Arguments: $ARGUMENTS

If the arguments name files, directories, or skills, the scope is those files,
the listed files in or below those directories, and those skills. Otherwise the
scope is every file listed above. A skill in scope includes its supporting
files. Treat the rest of the arguments as extra guidance.

The kinds of file are:

- Memory files: CLAUDE.md, AGENTS.md, and rules
- Task files: skills, subagents, and commands

# Workflow

Plan the changes in steps 3-7 in your notes, and make them in step 8.

1. If no files are listed and the arguments name none, suggest `/init` and stop.
   If the scope is empty, say so and stop. If the scope is every file and
   neither the project root nor its `.claude` directory has a CLAUDE.md or
   AGENTS.md, suggest `/init` in the report and continue
2. Read every file in scope in full, and edit only those files
   - Treat a listed file and the listed files it imports or symlinks to as one
     file. When one is in scope, they all are
   - Also read the other files a file in scope imports or links to, and the
     memory files that load with it, such as a CLAUDE.md in an ancestor
     directory
3. Break each file into individual claims
4. Verify each claim, as in "Verifying claims"
   - When a claim is false and the repo shows the current form of its subject,
     such as a renamed script or a moved path, fix the claim
   - When a claim is false and the repo shows no current form, delete the claim
   - When you can't verify a claim, keep it, subject to step 5, and report it
5. Delete each claim that fails "What belongs"
6. Reconcile each memory file, as in "Memory files"
7. Reconcile each task file, as in "Task files"
8. Edit the files. Match each existing file's structure and tone. Match a new
   file's name, structure, and tone to its closest ancestor memory file
9. Check the edited files for contradictions within a file and between files
   that load together, such as a parent and a child CLAUDE.md or a rule and a
   skill. Resolve each contradiction in favor of what the code does. When the
   code doesn't settle it or the fix is outside the scope, report the
   contradiction instead
10. Report each deletion, fix, move, and addition with the evidence for it. Also
    report problems in files outside the scope

# Verifying claims

- Identifiers: `grep` for the exact symbol. A near miss is the common failure:
  the file contains `categorize`, but the code exports `categorizeEntry`. Check
  the spelling, the casing, and whether the symbol is still exported
- Paths: confirm each file and directory exists. For globs, including those in
  frontmatter, confirm each one still matches a file or directory
- Commands: confirm the script, target, or binary exists (package.json scripts,
  Makefile targets, lockfiles). Don't run mutating commands
- Conventions: check that recently changed source files follow the convention
- Registration sites: when the file contains "add an entry to X", open X and
  confirm its entries have the shape the file describes
- Files-to-edit lists: trace an existing example of the thing the procedure
  creates, from its definition through every place it's referenced. Compare
  those places against the file's list
- Behavior: read the code that implements it. Prose describing what a function,
  flag, or command does can go stale while every name in it still exists, so
  `grep` can't confirm it
- References: confirm each skill, subagent, and command a file references still
  exists

This list isn't exhaustive. Reason from first principles when no entry fits.

# What belongs

Every line costs context in every session that loads the file, and long files
lower adherence. Apply the lists below to each claim. For a claim they don't
cover, ask: would Claude make a mistake without the claim? If not, delete the
claim, even if it's correct.

- Keep in any file:
  - Conventions the code doesn't show
  - Invisible constraints: protected or generated files, ordering requirements
  - Gotchas that a newcomer, or anyone taking the obvious approach, would hit
- Keep in memory files:
  - Commands Claude can't guess, and tool choices among alternatives
  - Code style rules that differ from the language's defaults and that no linter
    or formatter enforces
  - When and how to run tests, beyond what the package scripts show
  - Repository etiquette: branch naming, commit and PR conventions
  - Architectural decisions the code doesn't explain
  - Environment quirks: required env vars, setup steps, deploy constraints
- Keep in task files:
  - The procedure and its ordering
  - The places to edit and what to write at each
- Cut from any file:
  - Anything a single file read or command shows, such as the contents of code
    and config files
  - Standard language conventions and standard tool usage
  - Generic advice such as "write clean code"
  - API documentation and tutorials. Link to them instead
  - Facts that change often enough to go stale between edits
  - Steps the tooling does on its own
  - Background the reader doesn't act on
- Cut from memory files:
  - File-by-file descriptions of the codebase, other than a tree that "Project
    structure section" calls for
  - Multi-step procedures that matter only for some tasks. Delete them and
    suggest a skill for each in the report

Write each kept instruction concretely enough to verify: "Run `pnpm test` before
committing", not "Test your changes". Don't add emphasis such as "IMPORTANT"
unless the user says Claude keeps breaking the rule.

# Memory files

- Look for facts that pass "What belongs" and that no memory file records yet,
  about the directories that the files in scope apply to. Check CI config,
  package scripts, config files, and recent commit descriptions for tool
  choices, non-obvious flags, layout rules, and gotchas
- Put each existing claim and new fact in the file that "Splitting by directory"
  selects
- In a CLAUDE.md or AGENTS.md, reconcile the tree, as in "Project structure
  section"

## Splitting by directory

Claude Code loads the CLAUDE.md files in the working directory and its ancestors
at launch, and a subdirectory's CLAUDE.md once Claude reads or edits a file
there. A rule with `paths` globs loads once Claude reads a matching file, and a
rule without them loads at launch. A fact in a subdirectory's file or a rule
with `paths` costs context only in sessions that work on the files it covers.

- A module is a directory with its own stack, commands, or conventions, such as
  a workspace package
- State each fact once, in the CLAUDE.md or AGENTS.md of the deepest module that
  contains everything the fact applies to, or of the project root when no module
  does. Leave a fact in a rule when the rule's `paths` are a closer match for
  the files the fact applies to than any module is. Delete copies in other files
- Check a file over about 200 lines for sections that concern one module
- Create a subdirectory file only to hold at least one fact that passes "What
  belongs". A tree alone doesn't justify a new file
- Move claims and delete copies only in files in scope. Put a new file only in
  or below a directory that a file in scope applies to. Report a change that
  needs any other file instead of making it

## Project structure section

Give a CLAUDE.md or AGENTS.md a `tree`-style code block of its directory when at
least one entry has a purpose its name doesn't make evident. Remove the tree
when none does.

- List directories and the files a reader needs to find: entry points, central
  config, files with unusual roles
- Annotate each entry with a one-line purpose. Delete an entry whose annotation
  restates its name
- Stop recursing where entries become implementation details, and at any
  directory that has its own CLAUDE.md or AGENTS.md. List that directory as one
  annotated entry
- Collapse directories with uniform contents into one glob entry (e.g.
  `**/<name>/`), annotated with the pattern their contents follow
- Delete entries that no longer exist, rename moved ones, and add missing ones

# Task files

- Trace the procedure end to end against the current code: walk the steps as if
  performing them, and note steps that are impossible, redundant, or missing.
  Delete the impossible and redundant steps, and add the missing ones that pass
  "What belongs"
- Check the frontmatter fields that are present. Confirm that a skill's `name`
  matches its directory, that the description states what the file does, and
  that a subagent's `tools` cover what the body runs and no more
- Cross-reference sibling skills instead of restating them
