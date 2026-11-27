# Prints the transcript directory of each selected project, one per line, and
# exits with an error when there is none or both arguments select projects.
# Assign the result to a variable before piping it, because a pipeline reports
# only its last command's status.
# $1=true to select every project, $2=project directory or "" for cwd
project_dirs() {
  root="$HOME/.claude/projects"
  if [ "$1" = true ]; then
    if [ -n "$2" ]; then
      echo "--all reads every project; drop the directory argument" >&2
      exit 2
    fi
    if [ ! -d "$root" ]; then
      echo "no transcript directory at $root" >&2
      exit 1
    fi
    projects=$(find -H "$root" -maxdepth 1 -mindepth 1 -type d | sort)
    if [ -z "$projects" ]; then
      echo "no transcripts under $root" >&2
      exit 1
    fi
  else
    dir="${2:-$(pwd)}"
    # Transcript directories are named for the physical path
    if [ -d "$dir" ]; then dir=$(cd -- "$dir" && pwd -P); fi
    projects="$root/$(printf '%s' "$dir" | sed 's/[^a-zA-Z0-9]/-/g')"
    if [ ! -d "$projects" ]; then
      echo "no transcript directory for $dir at $projects" >&2
      exit 1
    fi
  fi
  printf '%s\n' "$projects"
}
