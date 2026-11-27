#!/bin/sh
# Prints one tab-separated line per human prompt in a project's transcripts:
#   <project>	<session id>	<timestamp>	<prompt, newlines collapsed>
# A skill invocation prints as "/<name> <arguments>" and an image as "[image]".
# Drops subagent turns, hook scaffolding, commands Claude Code runs locally, tool
# results (including answers to AskUserQuestion), task notifications,
# interruption markers, and compaction summaries.
# Usage: extract-prompts.sh [--all] [--max-chars N] [project directory, default: cwd]
#   --all          read every project under ~/.claude/projects
#   --max-chars N  keep N characters of each prompt, split between its start and end,
#                  marking how many were cut

set -eu

all=false
max_chars=0
dir=

while [ $# -gt 0 ]; do
  case "$1" in
    --all) all=true ;;
    --max-chars) shift; max_chars="${1:?--max-chars needs a number}" ;;
    --max-chars=*) max_chars="${1#--max-chars=}" ;;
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

# Reads the transcripts of one absolute project directory. `find` rather than a
# glob because project directory names begin with a dash.
extract() {
  find "$1" -maxdepth 1 -name '*.jsonl' -exec grep -h '' {} + | jq -rR \
    --arg proj "$(basename -- "$1")" --argjson max "$max_chars" '
    # Splitting is several times faster than a regex
    def collapse: [split("\n")[] | split("\t")[] | split("\r")[] | split(" ")[] | select(. != "")] | join(" ");
    def scaffolding: test("^\\s*(<(local-command|command-name|command-args|bash-input|bash-stdout|user-prompt-submit-hook|system-reminder|task-notification)|\\[Request interrupted by user)");
    # A command that expands to a prompt starts with command-message. A command
    # Claude Code runs locally, such as /clear, starts with command-name.
    def expand_command:
      if test("^\\s*<command-message>") then
        [capture("<command-name>(?<v>[^<]*)</command-name>").v,
         capture("<command-args>(?<v>.*)</command-args>"; "m").v]
        | join(" ")
      else . end;
    def prompt_text:
      if type == "string" then [{type: "text", text: .}] else . end
      | map(if .type == "text" then .text | select(scaffolding | not) | expand_command
            elif .type == "image" then "[image]"
            else empty end)
      | join(" ") | collapse;
    (try fromjson catch ("skipped a malformed transcript line\n" | stderr | empty)) | objects
    | select(.isSidechain != true and .isMeta != true and .isCompactSummary != true)
    | (if .type == "user" then .message.content
       # A prompt typed mid-turn is recorded only as an attachment
       elif .type == "attachment" and .attachment.type == "queued_command"
         and .attachment.origin.kind == "human" then .attachment.prompt
       else empty end
       | prompt_text) as $text
    | select($text | length > 0)
    | (if $max > 0 and ($text | length) > $max
       then ($max / 2 | floor) as $half
         | $text[0:$max - $half] + " …[+\(($text | length) - $max) chars]… " + $text[($text | length) - $half:]
       else $text
       end) as $prompt
    | [$proj, .sessionId, .timestamp, $prompt]
    | @tsv'
}

if [ "$all" = true ]; then
  if [ ! -d "$root" ]; then
    echo "no transcript directory at $root" >&2
    exit 1
  fi
  found=false
  for project in "$root"/*; do
    [ -d "$project" ] || continue
    found=true
    extract "$project"
  done
  if [ "$found" = false ]; then
    echo "no transcripts under $root" >&2
    exit 1
  fi
else
  dir="${dir:-$(pwd)}"
  # Transcript directories are named for the physical path
  if [ -d "$dir" ]; then dir=$(cd -- "$dir" && pwd -P); fi
  project="$root/$(printf '%s' "$dir" | sed 's/[^a-zA-Z0-9]/-/g')"
  if [ ! -d "$project" ]; then
    echo "no transcript directory for $dir at $project" >&2
    exit 1
  fi
  extract "$project"
fi
