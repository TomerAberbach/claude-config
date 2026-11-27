#!/bin/sh
# Prints the current commit, for embedding in a skill.
#
# Always exits 0, because a nonzero exit stops a skill from loading. Replaces a
# diff over the limit with its changed files.

# Claude Code replaces embedded output over 30,000 characters with a 2 KB
# preview
max_diff_bytes=25000
max_files_bytes=12000

# Makes ${#...} count bytes
export LC_ALL=C

if ! warnings=$(jj st --color never 2>&1 >/dev/null); then
  printf '%s\n' "$warnings"
  exit 0
fi
[ -z "$warnings" ] || printf '%s\n\n' "$warnings" | head -c 2000

# Closing the pipe at the limit stops jj before it computes the rest of the
# diff. The x keeps $(...) from stripping trailing newlines, which would make a
# cut diff look like it fits
commit=$(
  jj show --git --color never --ignore-working-copy 2>&1 |
    head -c "$((max_diff_bytes + 1))"
  printf x
)
commit=${commit%x}

if [ "${#commit}" -le "$max_diff_bytes" ]; then
  printf '%s' "$commit"
  exit 0
fi

jj log -r @ --no-graph --color never --ignore-working-copy \
  -T 'change_id.short() ++ "\n\n" ++ description' 2>&1 | head -c 5000

# jj shortens the paths of --stat to the terminal width, and a shortened path
# cannot be passed back to jj
files=$(
  jj log -r @ --no-graph --color never --ignore-working-copy \
    -T 'diff.stat().files().map(|f| "+" ++ f.lines_added() ++ " -" ++ f.lines_removed() ++ " " ++ f.path().display() ++ "\n").join("")' 2>&1 |
    head -c "$((max_files_bytes + 1))"
  printf x
)
files=${files%x}

printf '\n'
if [ "${#files}" -le "$max_files_bytes" ]; then
  printf '%s' "$files"
else
  # The last line may be cut mid-path
  printf '%s' "$files" | sed '$d'
  printf '[File list cut off. List every changed file with `jj diff --name-only`, in pieces]\n'
fi
cat <<EOF

[The commit has changes, but its diff is over $max_diff_bytes bytes, so only its
changed files are listed. Read the diff of each file the task needs with
\`jj diff --git 'file:"<path>"' | head -c $max_diff_bytes\`. When that reaches
the limit, read on with \`tail -c +$((max_diff_bytes + 1)) | head -c $max_diff_bytes\`.
Skip generated files, such as lockfiles and example output, unless the task is
about them]
EOF

exit 0
