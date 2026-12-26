#!/bin/sh
# Fails when a source file matching one of the given name patterns has more than 300 lines; neither ruff nor clippy has such a lint.
# Files come from Git (tracked plus untracked, not ignored) so .gitignore alone decides what is skipped; NUL-separated so odd file names are safe.
set -eu
set -f

max_lines=300

main() {
  require_git_work_tree
  create_candidate_list
  list_candidate_files "$@" >"$candidate_list"
  too_long=$(report_too_long_files <"$candidate_list")
  fail_if_any_too_long "$too_long"
}

require_git_work_tree() {
  if [ "$(git rev-parse --is-inside-work-tree 2>/dev/null)" != true ]; then
    echo "check-file-length: not inside a Git work tree; run 'git init' first" >&2
    exit 1
  fi
}

create_candidate_list() {
  candidate_list=$(mktemp)
  trap 'rm -f "$candidate_list"' EXIT
}

list_candidate_files() {
  pattern_count=$#
  while [ "$pattern_count" -gt 0 ]; do
    set -- "$@" ":(glob)**/$1"
    shift
    pattern_count=$((pattern_count - 1))
  done
  git ls-files -z --cached --others --exclude-standard -- "$@"
}

report_too_long_files() {
  xargs -0 sh -c '
    max=$1; shift
    for file; do
      [ -f "$file" ] || continue
      [ -L "$file" ] && continue
      awk -v max="$max" "END { if (NR > max) print FILENAME \": \" NR \" lines (max \" max \")\" }" "./$file"
    done' sh "$max_lines"
}

fail_if_any_too_long() {
  if [ -n "$1" ]; then
    echo "$1" >&2
    exit 1
  fi
}

main "$@"
