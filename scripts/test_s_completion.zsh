#!/usr/bin/env zsh
# Usage: ./scripts/test_s_completion.zsh "<command-line-prefix>"
#
# Drives a real zsh completion widget via zpty: _arguments and friends
# only work inside genuine completion-widget state (set up by the C-level
# completion dispatcher), so we spawn an actual interactive zsh, load
# completion/_s the normal way (fpath + compinit), type the prefix, send
# Tab, and scrape the raw terminal output for candidates.

if (( $# != 1 )); then
  echo "Usage: $0 \"<prefix>\""
  exit 1
fi

local prefix="$1"
local repo_dir="${0:A:h:h}"

zmodload zsh/zpty
zpty -d s_completion_test 2>/dev/null

zpty s_completion_test zsh -f

zpty -w s_completion_test "PS1='TESTPROMPT%% '"
zpty -w s_completion_test "fpath=('$repo_dir/completion' \$fpath)"
zpty -w s_completion_test "autoload -Uz compinit; compinit -u"
zpty -w s_completion_test "SCRIPTS_PATH='$repo_dir/scripts'"

# compinit builds/reads the completion dump; give it real time.
sleep 2

zpty -w -n s_completion_test "$prefix"
sleep 0.5
zpty -w -n s_completion_test $'\t'
sleep 1.5

local buf="" chunk
local i
for i in {1..200}; do
  if zpty -r -t s_completion_test chunk 2>/dev/null; then
    buf+="$chunk"
  else
    break
  fi
done

zpty -d s_completion_test

# Strip ANSI/terminal control sequences so callers get plain text.
print -r -- "$buf" | sed -E 's/\x1b\[[0-9;?]*[a-zA-Z]//g; s/\x1b[>=]//g; s/\r//g'
