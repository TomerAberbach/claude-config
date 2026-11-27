---
name: create-skill
description: |
  Use when asked to create, rewrite, or restructure a Claude Code skill or its
  frontmatter, including turning a repeated task into a skill: write it
  following the conventions of existing skills. Prefer this to skill-creator,
  except for evals and benchmarks.
argument-hint: '[what the skill should do, or the skill to change and how]'
---

Create, rewrite, or restructure a Claude Code skill following the conventions of
existing skills.

# Existing skills

```!
ls ~/.claude/skills .claude/skills skills 2>/dev/null || true
```

Arguments: $ARGUMENTS

# Workflow

1. Identify the skill to create or change, and what it should do:
   - The description in the arguments
   - Otherwise, the skill most recently discussed in the conversation
   - If neither exists, ask the user what the skill should do and stop
2. If the skill exists, read it in full, keep its location, and preserve what
   the request leaves alone. Otherwise decide where to store the skill (ask if
   unclear from the request):
   - `~/.claude/skills/<name>/SKILL.md` if useful across projects
   - `<repo>/.claude/skills/<name>/SKILL.md` if it encodes project-specific
     procedures, scripts, or conventions
3. Decide the invocation model (see "Frontmatter")
4. Read the one or two existing skills closest in shape to the new one and
   mirror the structure and tone of their bodies. Frontmatter follows the rules
   below
5. Draft the skill or the edits (see "Frontmatter" and "Body")
6. Write the skill file and summarize the choices made (location, invocation
   model)
7. Polish the draft (see "Polish")

# Frontmatter

Pick exactly one invocation model:

- Task (the default, e.g. `jj-split`): no flags. Claude or the user invokes it.
  The description is the only context Claude has when deciding whether to load
  the skill, so cover the body's whole scope. Name a similar skill to use
  instead where the two could be confused
- Command-only: set `disable-model-invocation: true`. Use it only for an action
  that no skill or agent instruction loads. Description is a one-sentence
  summary of what the skill does, shown to the user in skill lists
- Auto-loaded guidance: set `user-invocable: false` plus `paths` globs so the
  skill loads when matching files are touched. Description starts with "Use
  when..."

Other fields:

- `name`: kebab-case, matches the directory name
- `description`: always a `|` block scalar (`description: |`, then the indented
  lines), however short. A plain scalar breaks on a `: ` anywhere inside it,
  because the `: ` parses as a nested mapping. The frontmatter then fails to
  load
- `argument-hint`: required for task and command-only skills, because the user
  can invoke either as a slash command with arguments. Text shown after the
  command name, describing the expected arguments (e.g.
  `'[file path or text to review]'`). Use `[...]` for optional arguments and
  `<...>` for required ones. Always quote it: an unquoted `[...]` parses as a
  list
- `arguments`: declare named arguments, referenced as `$<name>` in the body. Use
  named arguments only when the skill is always invoked with one specific value
  and has no conversation fallback. Otherwise omit them and use `$ARGUMENTS` for
  free-form input that can also fall back to the conversation

# Body

- Open with what the skill does, restated from the description as an imperative
  instruction without any trigger
- Inject dynamic context with `!`-fenced code blocks, which execute at
  invocation time (e.g. `show-commit.sh` in `jj-split`). Use them for context
  the skill always needs. If the workflow might stop before using the context,
  gather it in a workflow step instead
- Make every `!`-fenced command exit 0, such as with `|| true`, because a
  nonzero exit stops the skill from loading. It must exit 0 outside a repository
  and with its tools missing. Merge stderr with `2>&1` unless its errors are
  expected. Cap output that can grow with `head -c` or `tail -c`, because Claude
  Code cuts output over 30,000 characters to a 2 KB preview. Put `timeout 20`
  before a command that uses the network or walks a directory tree
- In a task or command-only skill, interpolate the arguments in the body, either
  `$ARGUMENTS` for free-form input or the named `$<name>` placeholders, so input
  passed to the slash command isn't dropped. Place it after the dynamic context
  and before the workflow so user input can override the defaults. When later
  prose refers back to the input, label the line `Arguments: $ARGUMENTS` and
  write "the arguments" thereafter, so a long input isn't repeated. Otherwise a
  bare `$ARGUMENTS` is fine
- Structure: optional `# Goals` or `# Principles`, then a numbered `# Workflow`,
  then how-to and guideline sections the workflow references
- Cross-reference related skills instead of duplicating them: "Before starting,
  load `/humanize`". Verify the referenced skill exists
- In a project skill, reference only other project skills. A user skill is
  stored in one person's `~/.claude/skills`, so a project skill pointing at one
  sends every other contributor to a skill they lack. Either inline the skill's
  instructions, or drop the reference. A user skill may reference either, since
  whoever has it has both
- Don't instruct using interactive commands (e.g. `jj split -i`, `git add -p`).
  Claude cannot respond to interactive prompts, so use flag-driven alternatives
- In a workflow that mutates state, verify after each step, define when to stop
  early (e.g. "if the commit is already small, tell the user and stop"), and
  include a fixing-mistakes section when missteps are recoverable
- End open-ended lists of techniques with: "These aren't exhaustive. Reason from
  first principles when none fits cleanly."
- Keep SKILL.md to the procedure. Put large reference material, data, and
  scripts in supporting files in the skill directory and link them from the body
  for on-demand reading
- Wrap prose at 80 columns. No em dashes. No terminal period on a list item,
  even a multi-sentence one, whose internal sentences keep theirs

## Target resolution

A skill that transforms code or prose usually works on either an explicit target
or the current commit's changes. Standardize this with a `# Target` section that
interpolates `~/.claude/scripts/show-commit.sh 2>&1 || true`, then an
`Arguments: $ARGUMENTS` line, then the precedence: operate on the target named
in the arguments if given. Otherwise operate on the changes in the current
commit shown above. If there are no arguments and the commit has no changes, ask
the user what to target and stop. See `../stratify/SKILL.md`.

# Polish

Run these passes over the skill file, in order, waiting for each to finish
before starting the next:

1. `/refine-context`
2. `/humanize`

Run each pass in its own subagent. Give that subagent nothing but the path to
the skill file, the instruction to run the one skill on it, and the instruction
to be adversarial: assume the draft is unclear until the text proves otherwise.
Withhold the request that prompted the skill, the reasoning behind the draft,
and the findings of earlier passes. Each pass must read and judge the file as a
reader who has never seen it would, so gaps that seem filled by conversation
context show up as gaps.

Report what each pass changed.
