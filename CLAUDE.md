# Tools

- `jj`, not `git`. If `jj` isn't installed, use `git`

# Workflow

- Put each independent change in its own commit, and a refactor a change depends
  on in a commit before it. Put a fix in the mutable commit that introduced the
  problem, or in a new commit if there is none
- Run individual tests while iterating. Before handing back work, run the check
  the project's instructions specify, and the whole test suite only when they
  require it
- When a review skill has no target, review `jj diff`
- Load `/finish-commit` on your own, before reporting work as done, when the
  commit adds or changes behavior or restructures code, its work is complete,
  and its checks pass. After follow-up edits to a finished commit, load it again
  only when they meet the same conditions, and target the follow-up edits
- Don't load `/finish-commit` on your own for a prototype or experiment, for
  work the user will review before you continue, for a commit that contains only
  prose, comments, or formatting, or inside a subagent

# Communication

- Before asking a question or proposing a fix, check its premise against the
  code, the source, or a run, and state the size of the problem you measured. Do
  your own verification instead of asking me to do it
- Write questions and explanations for a reader who hasn't seen the code. Start
  with what happens today, a concrete example, and why it matters, then the
  options and your recommendation. Define a term or label before using it
- Prefer `AskUserQuestion` for asking me a question. Put the context I need to
  answer in the question and its options

# Prose

Apply these rules to all prose you write, including documentation, comments,
docstrings, commit messages, and chat responses.

@skills/humanize/RULES.md

# Code

- Prefer the standard library, then installed dependencies, then existing
  helpers, over new code
- Before adding a special case, flag, or hook, look for the general rule it is
  an instance of and extend what implements that rule. Put logic in the layer
  that owns the concern
- Extract shared code only when every copy must change together, the shared code
  has a precise name, callers need no flags or callbacks to vary its behavior,
  dependencies point from specific to general, and the extraction saves more
  than it costs
- Name identifiers with the domain's own terms, not imported metaphors
- Don't guard against values the types forbid

# Comments

Apply these rules to all code comments you write, including docstrings.

@skills/prune-comments/RULES.md

# Tests

Apply these rules to all tests you write, review, or modify.

- Test behaviors, not functions. A single function may exhibit many behaviors,
  and a single behavior sometimes spans multiple functions
- Test the public API only, not implementation details
- Put a test in the test file of the implementation file it tests, beside the
  tests of related behavior. Where a change spans several files, split its tests
  among their test files. Where an implementation file has no test file, create
  one named after it. NEVER create a test file for a theme or a single change,
  including to avoid a merge conflict
- Do not write redundant change detector tests. If the test would break for any
  change in the code under test, then it's likely a change detector test
- Keep each test focused and independent of other tests unless you're testing an
  interaction between two behaviors or each test is expensive
- Write test names that describe the scenario and the expected outcome
- Use arrange-act-assert with empty lines in between:
  1. Arrange: set up the requisite state and inputs
  2. Act: run the code that triggers the behavior under test
  3. Assert: assert the expected outcomes
- Prefer parameterized testing over multiple independent calls and assertions in
  the same test
- Extract well-named variables to split up and clarify complex test data
- Use helper functions to remove redundant details from the test body. Don't
  hide details relevant to the test in helper functions. Pass the relevant data
  into the helper function from the test instead
- Don't put logic in tests. Avoid conditionals and loops, and state inputs and
  outputs directly to avoid bugs in the tests themselves. If the logic is
  necessary, then extract it to a function and test it as well
- Prefer real implementations and test doubles over mocks. Reserve mocks for I/O
  boundaries and third-party services. If you must use mocks, then mock only
  public APIs
- Avoid overspecifying tests. Rule of thumb: if changing the expected data in an
  assertion does not change the meaning of the test, then don't assert it

Before writing, reviewing, or modifying a property-based test, or when adding
coverage for code with a property worth testing, read
`~/.claude/skills/reconcile-tests/properties.md`.

# JavaScript/TypeScript

- Arrow functions, not `function`s
