#!/bin/sh
# Prints one tab-separated line per tool call in a project's transcripts, from
# the main thread and from the subagents a session spawned:
#   <project>	<session id>	<timestamp>	<tool>	<signature>	<error>	<skill>	<agent>	<detail>
# The signature is normalized for aggregation: a Bash command reduces to its
# command word and subcommand, a file path to its project-relative path, a skill
# or agent to its name. <error> is "err" when the call returned an error and ""
# otherwise. <skill> is the skill that was running, and <agent> the subagent id,
# each empty when there was none. <detail> is the truncated raw input, for
# reading a cluster once counting has selected it, and for an Agent call it is
# the prompt the subagent was given, kept long enough to read. A subagent's
# calls are listed under the session that spawned it, so session counts cover
# both. Assistant prose and thinking are excluded.
# Usage: extract-actions.sh [--all] [--max-chars N] [--agent-chars N] [project directory, default: cwd]
#   --all            read every project under ~/.claude/projects
#   --max-chars N    truncate each detail to N characters (default 120, 0 for no limit)
#   --agent-chars N  truncate a subagent prompt to N characters (default 900, 0 for no limit)

set -eu

all=false
max_chars=120
agent_chars=900
dir=

while [ $# -gt 0 ]; do
  case "$1" in
    --all) all=true ;;
    --max-chars) shift; max_chars="${1:?--max-chars needs a number}" ;;
    --max-chars=*) max_chars="${1#--max-chars=}" ;;
    --agent-chars) shift; agent_chars="${1:?--agent-chars needs a number}" ;;
    --agent-chars=*) agent_chars="${1#--agent-chars=}" ;;
    -*) echo "unknown option: $1" >&2; exit 2 ;;
    *) dir="$1" ;;
  esac
  shift
done

if [ "$all" = true ] && [ -n "$dir" ]; then
  echo "--all reads every project; drop the directory argument" >&2
  exit 2
fi

root="$HOME/.claude/projects"

# Emits records of these kinds, joined downstream by tool-call id:
#   U <id> <project> <session> <timestamp> <tool> <signature> <skill> <agent> <detail>
#   E <id>
# A Bash signature is the start of the command here, its newlines replaced by ";",
# and the awk stage reduces it. The find recurses because a subagent's transcript
# is at <session>/subagents/*.jsonl. The grep drops lines jq would parse and
# discard, and ends every file with a newline.
extract() {
  find "$1" -name '*.jsonl' -exec grep -hE '"type": ?"tool_use"|"is_error": ?true' {} + | jq -rR \
    --arg proj "$(basename -- "$1")" \
    --argjson max "$max_chars" \
    --argjson agentmax "$agent_chars" '
    # Splitting is several times faster than a regex
    def collapse: [split("\n")[] | split("\t")[] | split("\r")[] | split(" ")[] | select(. != "")] | join(" ");
    def clip($n): if $n > 0 and (length > $n) then .[0:$n] + "…" else . end;
    # Falls back to the working directory when no ancestor is the project
    def project_root:
      . as $cwd
      | first(
          ($cwd | split("/")) as $parts
          | range($parts | length; 0; -1)
          | $parts[:.] | join("/")
          | select(gsub("[^a-zA-Z0-9]"; "-") == $proj)
        ) // $cwd;
    def relpath($cwd):
      if $cwd == null then .
      else ($cwd | project_root) as $root
        | if . == $root then "." elif startswith($root + "/") then .[($root | length) + 1:] else . end
      end;

    (try fromjson catch ("skipped a malformed transcript line\n" | stderr | empty)) | objects
    | if .type == "assistant" then
      (.cwd // null) as $cwd
      | .sessionId as $sid
      | .timestamp as $ts
      | (.attributionSkill // "") as $skill
      | (.agentId // "") as $agent
      | .message.content[]?
      | select(.type == "tool_use")
      | . as $call
      # A subagent prompt states a task in full, so it is kept long enough to
      # read rather than clipped to the width the counting tables need.
      | (if .name == "Bash"
           # Matching a long heredoc in awk is slow, so cap the signature source
           then [(.input.command // "" | .[0:2000] | gsub("(^|\n)[ \t]*#[^\n]*"; "") | split("\\\n") | join(" ") | split("\n") | join(" ; ") | collapse),
                 (.input.command // "" | collapse | clip($max))]
         elif .name == "Read" or .name == "Edit" or .name == "Write" or .name == "NotebookEdit"
           then [(.input.file_path // .input.notebook_path // "?" | relpath($cwd)), ""]
         elif .name == "Skill" then [(.input.skill // "?"), (.input.args // "" | collapse | clip($max))]
         elif .name == "Agent" then [(.input.subagent_type // "general-purpose"),
                                     (.input.prompt // "" | collapse | clip($agentmax))]
         elif .name == "Grep" or .name == "Glob"
           then [(.input.path // "." | if startswith("/") or $cwd == null then . else "\($cwd)/\(.)" | sub("/\\.$"; "") end | relpath($cwd)), (.input.pattern // "" | collapse | clip($max))]
         else ["", ""]
         end) as [$sig, $detail]
      | ["U", $call.id, $proj, $sid, $ts, $call.name, $sig, $skill, $agent, $detail]
      | @tsv

    elif .type == "user" then
      .message.content[]?
      | select(.type == "tool_result" and .is_error == true)
      | ["E", .tool_use_id]
      | @tsv
    else empty end'
}

# Normalizes Bash commands, joins the error flag, and drops the id column.
# Tool-call records are buffered because a result follows its call in the stream.
normalize() {
  awk -F'\t' -v OFS='\t' '
    function bash_signature(cmd,   words, n, i, w, limit, out, ended) {
      cmd = strip_setup(cmd)
      n = split(cmd, words, " ")
      if (n == 0) return "?"
      limit = 1
      if (words[1] ~ /^(jj|git|gh|pnpm|npm|npx|yarn|bun|deno|cargo|uv|pip|pip3|go|make|brew|nix|docker|kubectl|systemctl|dotnet)$/) limit = 2
      if (limit == 2) n = drop_options(words, n)
      if (limit == 2 && n >= 2 && words[2] ~ /^(run|exec|x)$/) limit = 3
      out = ""
      for (i = 1; i <= limit && i <= n; i++) {
        w = words[i]
        ended = sub(/^[0-9]+[<>].*$|[;&|<>)].*$/, "", w)
        if (i > 1 && (w == "" || w ~ /^-/ || w ~ /\$/)) break
        out = (out == "" ? w : out " " w)
        if (ended) break
      }
      return out
    }

    # Removes what precedes the command word: cd, assignments, set, and wrappers
    function strip_setup(cmd) {
      while ((match(cmd, /^[ (;]+/) ||
              match(cmd, "^cd +(-- +)?" CD_PATH REDIRECTS " *(&&|;|[|][|] *(exit|return)[^;&]*(&&|;))") ||
              match(cmd, /^set +[-+][^;&]*(&&|;)/) ||
              match(cmd, "^" ASSIGNMENT "( +|;|&&|$)") ||
              match(cmd, /^&& */) ||
              match(cmd, /^timeout +((-[ks] +[^ ]+|-[^ ]+) +)*[^ ]+ +/)) && RLENGTH < length(cmd) ||
             match(cmd, /^(env|command|nohup) +[A-Za-z_.\/~"]/) && RLENGTH-- > 0 ||
             match(cmd, /^export +[A-Za-z_][A-Za-z0-9_]*[+]?=/) && (RLENGTH = 7))
        cmd = substr(cmd, RLENGTH + 1)
      return cmd
    }

    # Drops the options before a subcommand, as in jj -R <path> log
    function drop_options(words, n,   i, skip) {
      while (n >= 2 && words[2] ~ /^-/) {
        skip = words[2] ~ /^(-C|-c|-R|-F|--config|--repository|--repo|--filter|--dir)$/ ? 2 : 1
        for (i = 2; i + skip <= n; i++) words[i] = words[i + skip]
        n -= skip
      }
      return n
    }

    BEGIN {
      # @tsv doubles each backslash
      DOUBLE_QUOTED = "\"([^\"\\\\]|\\\\\\\\.)*\""
      SINGLE_QUOTED = "\047[^\047]*\047"
      SUBSTITUTION = "[$][(]([^()]|[(][^()]*[)])*[)]"
      REDIRECTS = "( *[0-9&]?>+ *[^ ;&|]+)*"
      CD_PATH = "(" DOUBLE_QUOTED "|" SINGLE_QUOTED "|" SUBSTITUTION "|[^ ;&|]+)"
      ASSIGNMENT = "[A-Za-z_][A-Za-z0-9_]*[+]?=(" DOUBLE_QUOTED "|" SINGLE_QUOTED "|" SUBSTITUTION \
        "|[(]([^()]|" SUBSTITUTION ")*[)]|`[^`]*`|[$][{][^}]*[}]|[$][A-Za-z_0-9?#@*!]|[^ ;&\"\047$`()])*"
    }
    $1 == "E" { failed[$2] = 1; next }
    $1 == "U" {
      if ($2 in seen) next
      seen[$2] = 1
      count++
      id[count] = $2; proj[count] = $3; sess[count] = $4; ts[count] = $5
      tool[count] = $6
      sig[count] = ($6 == "Bash") ? bash_signature($7) : $7
      skill[count] = $8; agent[count] = $9; detail[count] = $10
      next
    }
    END {
      for (i = 1; i <= count; i++)
        print proj[i], sess[i], ts[i], tool[i],
              tool[i] ":" (sig[i] == "" ? tool[i] : sig[i]),
              (id[i] in failed ? "err" : ""),
              skill[i], agent[i], detail[i]
    }'
}

# Project directories are resolved and validated before the pipeline, because a
# pipeline reports only its last command's status.
if [ "$all" = true ]; then
  if [ ! -d "$root" ]; then
    echo "no transcript directory at $root" >&2
    exit 1
  fi
  projects=$(find "$root" -maxdepth 1 -mindepth 1 -type d | sort)
  if [ -z "$projects" ]; then
    echo "no transcripts under $root" >&2
    exit 1
  fi
else
  dir="${dir:-$(pwd)}"
  # Transcript directories are named for the physical path
  if [ -d "$dir" ]; then dir=$(cd -- "$dir" && pwd -P); fi
  projects="$root/$(printf '%s' "$dir" | sed 's/[^a-zA-Z0-9]/-/g')"
  if [ ! -d "$projects" ]; then
    echo "no transcript directory for $dir at $projects" >&2
    exit 1
  fi
fi

printf '%s\n' "$projects" | while IFS= read -r project; do
  [ -n "$project" ] || continue
  extract "$project"
done | normalize
