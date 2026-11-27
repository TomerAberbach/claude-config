---
name: issue
description: |
  Use when asked to file, draft, fill in, or update a GitHub issue, to report a
  bug upstream, or to judge a reply to an issue: write an issue a maintainer can
  act on, with a minimal reproduction for a bug.
argument-hint: '[issue number, URL, draft file, or what to report]'
---

Write an issue a maintainer can act on without asking a follow-up question.
Evidence first, then the ask.

# Target

```!
~/.claude/scripts/show-commit.sh 2>&1 || true
```

Arguments: $ARGUMENTS

Work on the issue, draft, or reply named in the arguments if given. Otherwise
work on the problem visible in the current commit shown above. If there are no
arguments and the commit has no changes, ask the user what to file and stop.

# Modes

Pick one from the arguments:

- Draft: no issue exists yet. Produce a title and a body
- Fill in: a partial draft or a template with blanks exists. Complete it in
  place and leave the author's wording alone where it already says what it means
- Update: an issue exists and the work changed what it should say. Edit it with
  `gh issue edit`
- Judge a reply: a maintainer or another user responded. Assess the response and
  draft an answer. Don't post it unless asked

# Workflow

1. Identify the repo and the mode. For an issue number or URL, read it first:
   `gh issue view <n> --repo <owner/repo> --json title,body,state,labels,comments`
2. Run `show-repo-issues.sh` (in this skill's directory) with the repo and the
   keywords of the symptom: `show-repo-issues.sh <owner/repo> <keyword>...`. It
   prints the contributing, security, and support guidelines, the issue
   templates, the labels, the recent issues with their labels, and a duplicate
   search per keyword with pull requests included. The guidelines and the
   templates state what the maintainer needs, so follow them. If the guidelines
   require filing the report elsewhere, such as a discussion, a private security
   advisory, or a support forum, tell the user and stop. The recent issues show
   the project's tone and which labels it uses
3. In the draft, link the closest match the search found. If an issue other than
   the target is the same bug, say so and stop. The search covers open and
   closed issues, so don't add a `--state` flag to a search of your own
4. Establish the facts in "What a report must contain". Mark as unverified
   anything you could not check. Never guess
5. For a bug, reduce to a minimal reproduction per "Minimal reproduction". Run
   it, and keep it out of the issue until you have
6. Write the body per "Body shape", and propose a title per "Title". For a
   reply, follow "Judging a reply" instead. Save the draft to a file whose first
   line is the title as a `# ` heading, followed by the body. A comment draft
   has no heading. Cite upstream lines through `show-repo-file.sh` (in this
   skill's directory): `show-repo-file.sh <owner/repo> <path> [ref]` prints the
   file with line numbers and the permalink prefix, pinned to a commit, so the
   link stays correct after the file changes
7. Run `/humanize` on the draft file in a subagent. Give the subagent only the
   file path and the instruction to run that one skill on it, revising only the
   prose and leaving the reproduction and every quoted output, error, and
   version untouched. The subagent must read the draft without this session's
   context
8. Send the draft file with the SendUserFile tool and stop, unless the arguments
   ask you to post or edit. Never paste the draft into the reply, because the
   file card shows the path and the user reads the file. Never post a comment,
   close, label, or assign unless asked
9. When asked to file, run `post-draft.sh` (in this skill's directory):
   `post-draft.sh <owner/repo> <draft.md> [--label <name>]...` creates the issue
   from the draft's heading and body, and `--comment-on <n>` posts a headingless
   draft as a comment. It prints the number, URL, state, and labels of the
   result. GitHub silently discards labels from an author without triage access
   to the repo, so the script warns when a requested label is missing. Tell the
   user, and don't retry, because a maintainer must add the label
10. When asked to update an issue, use
    `gh issue edit <n> --repo <owner/repo> --body-file <path>` with the heading
    stripped from the draft, and
    `gh issue edit <n> --repo <owner/repo> --title <title>` to retitle. Verify
    with `gh issue view <n> --repo <owner/repo>`

# What a report must contain

- What you did, precisely enough to redo: the command, the input, the code
- What happened: the actual output, error, or stack trace, quoted verbatim
- What you expected instead, and why. The "why" is what the maintainer agrees or
  disagrees with, so state it: the docs say X, the type says Y, the previous
  version did Z
- Versions: the package version, the runtime version, the OS. Read them, don't
  recall them: `node_modules/<pkg>/package.json` for what you ran,
  `npm view <pkg> version` for whether a newer release already fixed it
- Whether it regressed, and from which version. A bisect between two published
  versions is worth more than the rest of the report combined
- Scope: does it reproduce on a clean install, in another runtime, with the
  minimal config?

# Minimal reproduction

Cut until removing anything more makes the bug disappear:

1. Strip your application. Nothing from your codebase should remain except the
   call that fails
2. Remove every dependency but the one you are reporting against. If the bug
   needs a second package, that is a finding, so put it in the issue
3. Reduce the input to the smallest value that still fails, and note the nearest
   value that passes. The boundary is the diagnosis
4. Make it runnable as one paste: a single file, exact commands, no scaffolding
   the reader has to invent
5. Run it from a scratch directory on a clean install, so nothing in your local
   environment affects it. For an npm package, `create-repro-project.sh` (in
   this skill's directory) creates the project:
   `create-repro-project.sh <dir> <pkg>@<version>...` installs the packages and
   prints the node version, the OS, and each package's installed and latest
   versions for the environment section. Write `<dir>/repro.mjs` and run it with
   `node`

If it will not reduce further, say what you tried and where it stopped
shrinking. Include the half-reduced reproduction with that note instead of a
link to a private repo.

# Body shape

Lead with one sentence naming the defect. Then, in this order: reproduction,
actual, expected, environment, and only then any theory about the cause. The
first three lines must show a maintainer whether it is their bug.

- Separate what you observed from what you infer. Label the theory as a theory
- Don't offer a patch unless asked. If you have one, link the line you would
  change and leave it at that
- Cut the story of how you found it
- Cut the body before showing it, not after the user asks
- Split unrelated problems into separate issues
- Match the project's tone. Leave headings and emoji out of an issue on a terse
  repo

# Title

Write the title as a claim: name the symptom and the condition that triggers it,
in the project's own vocabulary. `formatDuration` rounds `999.5ms` up to `1s`,
not "rounding bug". Skip "bug:" and "issue:" prefixes unless the repo's issues
use them. Offer one title, plus an alternative when the framing is arguable.

# Judging a reply

Answer these questions before drafting a response:

- Did they understand the report? If not, the fix is a clearer reproduction, not
  a rebuttal
- Is their objection right? Check it against the code and the docs instead of
  defending the filing. Say plainly when they are correct
- What do they want next? A version bump, a smaller reproduction, a PR, a
  decision from you. Do that thing

Then draft a reply that contains new information: a result, a narrowing, a
reproduction they can run. Don't draft a reply that only restates the issue. If
it is a "won't fix" you accept, say so and let the thread close.

# Guidelines

- Assume the maintainer is busy and unpaid, so keep the issue short
- Never invent a version, an error message, or an output you did not see
- Don't editorialize about severity. Show the impact and let them rank it
