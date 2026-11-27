---
name: jj-resolve-conflicts
description: |
  Use when asked to resolve conflicts, or when files contain conflict markers or
  a rebase leaves conflicts: resolve the conflicts in the current `jj` commit.
argument-hint: '[extra guidance on resolving]'
---

Resolve conflicts in the current `jj` commit.

# Current status

```!
jj st 2>&1 | tail -c 20000 || true
```

$ARGUMENTS

# Principles

- Preserve the intent of both sides, not only their text. When both sides
  changed the same logic, produce code that satisfies both intents
- Before deleting a conflict marker, understand what each side changed and why
- Make the resolved commit pass all checks: format, lint, typecheck, build, test

# Workflow

1. Read the status above. If there are no unresolved conflicts, tell the user
   and stop
2. List the conflicted files with `jj resolve --list`
3. Find where the conflict came from: `jj log -r '::@ & conflicts()'` shows the
   conflicted ancestry. Read the descriptions of the commits whose changes
   collided to understand each side's intent
4. For each conflicted file:
   - Read the file. Conflicts are materialized with markers (see "Reading
     conflict markers")
   - If one side should replace the other entirely, run
     `jj resolve --tool :ours <file>` (side #1) or
     `jj resolve --tool :theirs <file>` (side #2)
   - Otherwise edit the file to a merge that preserves both sides' intent and
     remove the markers. When the markers alone are unclear, view each side's
     full file with `jj file show -r <revision> <file>`
5. Verify all conflicts are gone: check that `jj resolve --list` reports none
   and `jj st` shows no conflicted paths
6. Infer verification commands from the project's files (e.g. `package.json`,
   `Makefile`, CI config) and run them. If there are none, ask the user
7. jj propagates the resolution to descendants of `@` automatically. Run
   `jj log -r 'conflicts()'`. Any conflicts that remain are distinct and need
   their own resolution

# Reading conflict markers

The `ui.conflict-marker-style` setting selects the marker style. In the `git`
style, the sections are side #1, the base, and side #2:

```
<<<<<<< side #1
side #1's version of the region
||||||| base
the base version of the region
=======
side #2's version of the region
>>>>>>> side #2
```

In the `diff` style, one side is a diff from the base and the other is its full
content:

```
<<<<<<< conflict 1 of 1
%%%%%%% diff from: base
\\\\\\\        to: side #1
-old line
+side #1's replacement
+++++++ side #2
side #2's version of the region
>>>>>>> conflict 1 of 1 ends
```

In the `snapshot` style, each `+++++++` section is a side's full content and
each `-------` section is a base's. jj also uses it for a conflict with more
than two sides when the style is `git`.

To resolve, find what each side changed relative to the base, then write a
region that makes both changes.

# Fixing mistakes

The next jj command snapshots a wrong resolution. To get the conflict back, find
the resolution's operation with `jj op log` and revert it with
`jj op revert <operation>`. `jj undo` reverts the most recent operation.
