#!/bin/sh
# Counts and filters the output of extract-actions.sh.
# Usage: query-actions.sh <query> <extract file> [signature]
#   sessions        sessions spanned per signature
#   failures        sessions with a failed call per signature
#   first-reads     files read among the first five Reads of each session's
#                   main thread, counted per session
#   sequences       runs of three signatures, consecutive repeats collapsed,
#                   counted once per session, never spanning two threads
#   skill-failures  sessions with a failed call per signature and running skill
#   signature SIG   session, error, skill, and detail of each call to SIG
#   agents          session, signature, and prompt of each subagent call
# Every query except signature and agents prints the top 30 rows.

set -eu

query="${1:?usage: query-actions.sh <query> <extract file> [signature]}"
file="${2:?usage: query-actions.sh <query> <extract file> [signature]}"

by_time() { sort -s -t "$(printf '\t')" -k3,3 "$file"; }
# Reads lines of a session, a tab, and a key
top_by_sessions() { sort -u | cut -f2- | sort | uniq -c | sort -rn | head -30; }

case "$query" in
  sessions)
    cut -f2,5 "$file" | top_by_sessions ;;
  failures)
    awk -F'\t' '$6 == "err"' "$file" | cut -f2,5 | top_by_sessions ;;
  first-reads)
    by_time |
      awk -F'\t' '$4 == "Read" && $8 == "" { if (++n[$2] <= 5) print $2 "\t" $5 }' |
      top_by_sessions ;;
  sequences)
    by_time |
      awk -F'\t' '{ thread = $2 FS $8
                    if ($5 == last[thread]) next
                    if (before[thread] != "") print $2 "\t" before[thread] " > " last[thread] " > " $5
                    before[thread] = last[thread]; last[thread] = $5 }' |
      top_by_sessions ;;
  skill-failures)
    awk -F'\t' '$6 == "err" && $7 != ""' "$file" | cut -f2,5,7 | top_by_sessions ;;
  signature)
    signature="${3:?signature needs a signature, such as 'Bash:uv run pytest'}"
    # awk expands escapes in a -v value but not in ENVIRON
    signature="$signature" awk -F'\t' '$5 == ENVIRON["signature"]' "$file" | cut -f2,6,7,9 ;;
  agents)
    awk -F'\t' '$4 == "Agent"' "$file" | cut -f2,5,9 ;;
  *)
    echo "unknown query: $query" >&2; exit 2 ;;
esac
