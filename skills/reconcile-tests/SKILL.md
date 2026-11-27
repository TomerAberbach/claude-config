---
name: reconcile-tests
description: |
  Use when asked to add, update, or delete tests, or when changed behavior lacks
  matching tests: reconcile the tests with the current commit or a named target.
argument-hint: '[extra guidance or areas to focus on]'
---

Add, update, or delete tests for the current `jj` commit or a named target.

# Target

```!
~/.claude/scripts/show-commit.sh 2>&1 || true
```

Arguments: $ARGUMENTS

Reconcile tests for the target named in the arguments if given. Otherwise
reconcile the changes in the current commit shown above. If there are no
arguments and the commit has no changes, ask the user what to reconcile tests
for and stop.

# Goals

- Delete tests that no longer apply
- Update outdated test expectations
- Add tests for new behaviors

# Workflow

1. Explore each deleted, updated, or added file, and identify:
   - Deleted logic
   - Modified logic (new branches, edge cases, changed behavior)
   - New logic
2. Find the test files that import or reference the changed code. Create them if
   missing
3. Run the relevant tests
4. Examine failing tests and resolve each one:
   1. Delete if no longer applicable
   2. Update if expectations are outdated
   3. Flag regressions to the user. Describe the changed behavior, the failing
      test, and your hypothesis about why it's a bug. Ask how to proceed
   4. After making updates, go back to step 3 until all tests pass
5. Add tests for new behaviors
6. Run the new tests
7. Examine failing tests and resolve each one:
   1. Update if there's a bug in the test
   2. Flag to the user if the tests caught a bug. Describe the behavior, the
      failing test, and your hypothesis about why it's a bug. Ask how to proceed
   3. After making updates, go back to step 6 until all tests pass
8. If the project has a coverage command, run it. If new logic is uncovered, go
   back to step 5
