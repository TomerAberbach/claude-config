---
name: encapsulate
description: |
  Use when asked to deepen a module, fix a leaky abstraction, simplify an
  interface, or move code to the right file, module, layer, or package: find the
  interface boundaries that leak or hide too little and the misplaced code, and
  fix them, so each module hides one coherent decision behind a small interface
  stated in its callers' terms.
argument-hint: '[file, module, function, or interface to examine or relocate]'
---

Find the interface boundaries in the target code that leak their implementation
or hide too little, and the code in the wrong file, module, layer, or package.
Fix them, so each module hides one coherent decision behind a small interface
stated in its callers' terms.

When the arguments ask only to move code, skip the boundary repairs and follow
the steps for misplaced units.

# Target

```!
~/.claude/scripts/show-commit.sh 2>&1 || true
```

Arguments: $ARGUMENTS

Work on the target named in the arguments if given. Otherwise work on the code
changed in the current commit shown above. If there are no arguments and the
commit has no changes, ask the user which boundary to examine and stop.

# Principles

- An interface states what a module guarantees, not how it works. Write its
  types, parameters, and errors in the caller's vocabulary. When a caller must
  account for the storage engine, the wire format, or the traversal order to use
  the interface, that detail is exposed and every caller now depends on it
- The module holds its own invariants, not the caller. Fixed call orders,
  remembered cleanup, revalidating what the module already validated, and
  reassembling a result from several accessors are all the module's job. Every
  caller duplicates each one, and it breaks silently when one caller omits it
- Ask the object for the answer, not for its parts. Reaching through a returned
  value to its internals binds the caller to a shape it doesn't control. Move
  the behavior to the data instead of pulling the data to the behavior
- Make each module deep. Compare what the interface requires of a caller (its
  parameters, preconditions, errors, and call order) with what the module hides.
  A module is shallow when the two are close. A shallow module adds a name and a
  call site to every caller and removes no complexity from the callers
- One decision per module. A module is cohesive when its parts change for the
  same reason and serve the same callers. Parts that serve disjoint callers are
  two modules; two modules that always change together are one
- Dependencies point toward the stable and the general. Specific features may
  depend on general code, but the general must never import the specific. When a
  lower layer needs something from above, the caller owns the interface and
  passes an implementation down
- One home per concept. Put code where a reader would look for the concept it
  serves, beside code that changes for the same reason and serves the same
  callers. Move code when its misplacement misleads readers or forces a bad
  dependency. Leave code that is merely not where you would have put it
- Encapsulate without redesigning. This is refactoring: the boundary moves while
  observable behavior stays the same. Where a caller needs a capability the
  narrowed interface no longer offers, add it as a named operation. Don't expose
  the internals again. Report any bug you find rather than fixing it silently

These principles double as the test for a fix: apply one only when the corrected
boundary satisfies every principle. They aren't exhaustive. Reason from first
principles when none fits cleanly.

# Workflow

1. Read the whole target once, plus its callers and the tests that cover it, to
   learn the behavior you must preserve. Note how to run those tests
2. List the boundaries in the target: each module's exports, each class's public
   methods, each function's signature. For each, write in one sentence the
   decision it hides. For each unit (a file, a class, a function, a type, a
   constant, a test), name the concept it serves, who calls it, and the module
   that owns that concept
3. Inspect each boundary for defects (see "Spotting a defect"). A boundary leaks
   when a caller's correctness depends on something step 2 called hidden. A
   boundary is shallow when it requires about as much of a caller as it hides. A
   unit is misplaced when its home differs from the owner named in step 2 (see
   "Spotting a misplacement")
4. If every boundary already hides its decision behind a small interface and
   every unit is with its concept, tell the user and stop. Don't manufacture
   indirection or shuffle code to produce a diff
5. For each leak or shallow module, choose a repair (see "Repairing a defect").
   For each misplaced unit, pick a destination (see "Moving code"). Test each
   against the principles, and skip those that don't clear every one
6. Apply the repairs and moves one at a time, updating every caller in the same
   step. Make each move separately from any repair to the moved code. After
   each, run the covering tests or a typecheck to confirm behavior is unchanged
   before moving on. If neither exists, tell the user verification is by
   inspection only, then make smaller repairs and re-read each diff
7. After the last repair, re-read the corrected interfaces end to end and
   confirm each still reads as one coherent guarantee, not a set of unrelated
   additions
8. Report what changed: the boundaries you corrected, the defect each one had,
   the new interface, the callers updated, and how you verified behavior held.
   For each move, report where the unit came from, where it went, and why the
   new home owns it

# Spotting a defect

- A test that must construct internals, stub private collaborators, or assert on
  intermediate state to exercise a public entry point. Awkward tests signal a
  leak
- Chained access through a returned value
  (`order.getCustomer().getAddress().getZip()`), or a caller that loops over an
  internal collection to compute something the owner could return directly
- Types from an inner layer in a public signature: database rows, ORM entities,
  HTTP payloads, protocol buffers, framework request objects. The layer that
  produced them should translate at its boundary
- Errors in implementation terms crossing upward: SQL error codes, HTTP status
  numbers, driver exceptions. The caller now handles failures of the
  implementation the interface is supposed to hide
- Temporal coupling: the interface works only if operations run in one order, or
  a caller must pair a setup call with a teardown call. Docs or comments saying
  "call `init` first" mark the leak
- Boolean flags and mode enums that select which internal branch runs. They move
  the module's decision to the caller
- Callers that revalidate, renormalize, or reconstruct what the module returns,
  or that hold a rule the module also holds. The duplicated rule is the leak
- Bypassing the interface: globals, singletons, environment variables, or shared
  mutable state read on both sides instead of passed across
- Mutable structures handed out and retained, letting a caller change the
  module's state without going through the module
- Import direction violations: a general utility importing a feature, two
  sibling features importing each other, or a lower layer importing a caller's
  types for one constant
- Names in the interface drawn from the implementation (`cacheEntry`, `rowId`,
  `retryBuffer`) rather than the domain. When the guarantee is hard to name in
  the caller's words, the boundary is in the wrong place. Load
  `/reconcile-language` when the domain vocabulary itself is unsettled
- Exports used by no caller, or by exactly one caller that immediately wraps
  them. Either the interface is wider than the guarantee or the module has the
  wrong owner
- Shallow modules:
  - A function, or each method of a class, that forwards its arguments to one
    call on another module
  - Work every caller does around the call, such as building an argument or
    filling in a default
  - Modules that callers always invoke in the same sequence to get one result
  - A parameter every caller passes the same value

These aren't exhaustive. Reason from first principles when none fits cleanly.

# Spotting a misplacement

- An import direction violation. The imported code, not the import, is what's
  misplaced
- A helper defined inside one feature and imported by another. It must be in
  whatever both already depend on, or in the feature that owns it
- Something placed in `utils`, `helpers`, `common`, or `lib` that only one
  module imports and that uses that module's vocabulary. Push it down into that
  module
- Logic inline in an entry point (a CLI command, a route handler, a UI
  component, a migration script) that is unrelated to entry-point concerns and
  would be tested on its own if it were elsewhere
- A type, constant, or default declared beside its first consumer when it
  belongs to another module's interface, so every later consumer imports it
  across a boundary or copies it
- A file whose contents no longer match its name, or a name that only repeats
  its directory (`orders/orderUtils.ts`)
- A test in a file that doesn't cover the code under test, or a test left behind
  in the old suite after its subject moved
- Code in a shared package that adds dependencies to that package for the sake
  of one consumer
- A new sibling file added when an existing file already owns the concept

These aren't exhaustive. Reason from first principles when none fits cleanly.

A unit can be in the right file yet at the wrong level of abstraction. Load
`/stratify` when the fix is extraction rather than a move.

# Repairing a defect

- Move the behavior to the data. Replace a chain of accessors with one operation
  on the owner, named for the question being asked. The accessors it replaced
  can then become private or disappear
- Translate at the boundary. Define a type in the caller's vocabulary and
  convert the inner representation to it inside the module. Treat errors the
  same way: map implementation failures to a few named domain failures
- Replace flags with named operations. One entry point per behavior, each named
  for its outcome. Keep shared code private behind them
- Make the illegal call sequence unrepresentable rather than documented: hand
  back a value that exists only once setup succeeded, or wrap the pairing in a
  single operation that owns both halves. Load `/outlaw-states` when the fix is
  mainly a type redesign
- Invert the dependency. When a lower layer needs a decision from above, define
  the interface in the caller's layer and pass an implementation in, so the
  general code depends on nothing specific
- Pass collaborators explicitly instead of reaching for globals, and hand out
  copies or read-only views instead of live internal structures
- Move the code, not just the call. When a caller holds logic belonging to the
  module, move it inside and delete the caller's copy. When a module holds logic
  only one caller uses, push it out
- Regroup for cohesion. Split a module whose parts serve disjoint callers; merge
  two that always change together. Load `/stratify` when the parts sit at
  different levels of abstraction. When a repair reveals the same logic in two
  places, merge the copies only when they must change together and need no flags
  to vary by caller
- Deepen a shallow module. Move the work its callers repeat around each call
  into the module, and drop the parameters that work supplied. Remove a
  parameter every caller passes the same value, or make that value its default.
  Merge modules that callers always invoke in sequence into one operation. If
  the module still hides nothing, inline it into its callers
- Keep the change contained. Preserve the old names where they still fit. When
  something moves or is renamed, update its importers and leave no alias or
  re-export. Flag each change to the public API in the report

# Moving code

- Move the whole unit and everything that exists only to serve it: its private
  helpers, types, constants, tests, and the comments explaining it. Half a move
  leaves the concept split across two places
- Move the content unchanged, so the diff reads as a rename. Any edit the new
  home needs comes after, as its own step
- Update every reference in the same step. Search the repo for the old path and
  the old name, including tests, mocks, barrel files, config, and docs. When the
  moved unit is part of the public API, move it anyway and flag the changed
  import path in the report
- Keep names unless the new home makes part of the name redundant:
  `formatOrderDate` moving into `orders/` becomes `formatDate`
- Match the destination's conventions: file layout, naming, export style, and
  import ordering, even where they differ from the source's
- When no module owns the concept, create one at the layer the principles imply,
  then move into it. Don't create a package for a single function unless the
  layering requires it
- When the destination already holds the same code, decide whether to merge them
  by the same test as for a repair that reveals the same logic in two places
- When you can't name the concept a unit serves, its boundary is wrong. Repair
  the boundary before moving it

# Fixing mistakes

- A test fails or the typecheck breaks after a repair: the change altered
  behavior. Recheck what the old interface exposed that the new one doesn't,
  revert that one repair, and redo it more narrowly
- A caller needed something the narrowed interface no longer offers: add it as a
  named operation in the caller's vocabulary. Don't restore the raw accessor
- The new boundary turned into a pass-through layer that forwards calls
  unchanged: inline it back
- You split a module and the two halves now import each other: the split was in
  the wrong place. Merge them back and look for a different one
- A test fails or the typecheck breaks after a move: a reference was missed or
  the content changed during the move. Diff the moved code against the original.
  If it differs, restore it and re-apply
- A circular import appeared after a move: the destination is at the wrong
  layer. Revert, and either move the unit down to something both sides already
  depend on or invert the dependency
- The diff of a move no longer reads as a rename: split it into a pure move and
  a follow-up edit
- The new home serves no single concept: it's a `utils` by another name. Revert
  and pick a module you can describe in one sentence
- References remain to a name that no longer exists: search for it as a string,
  not only as a symbol, to catch dynamic imports, config, and documentation
