---
name: refine-context
description: |
  Use when asked to improve or clarify a prompt, skill, CLAUDE.md, spec, or
  other document an agent reads: iteratively remove ambiguity, contradiction,
  and repetition.
argument-hint: '[file path or document to refine]'
---

Iteratively improve the given context document.

# Target

```!
~/.claude/scripts/show-commit.sh 2>&1 || true
```

Arguments: $ARGUMENTS

Refine the target named in the arguments if given. Otherwise refine the document
changed in the current commit shown above. If there are no arguments and the
commit has no changes, ask the user what to refine and stop.

# Prepare

- Before iterating, break a paragraph that states independent claims into one
  bullet per claim. Keep a paragraph whose sentences depend on each other

# Iterate

Take one question per iteration, and apply its edits before the next:

- What are the ambiguities?
- What are the internal contradictions?
- Can any parts be merged?
- Are the most important things first?
- Is the document specific?
- Is the document concise?
- What would the reader already know?
