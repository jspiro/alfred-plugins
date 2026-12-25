#!/bin/bash
# Alfred Script Filter: search every file in ~/Library by path. Slow: it walks the whole tree.
# shellcheck source=common.sh
source "$(dirname "$0")/common.sh"
require_tools
cd "$HOME" || exit 1

# Let fd drop everything that lacks the first query word, so awk sees far fewer lines.
first_word=${1%% *}
fd --hidden --no-ignore --full-path --fixed-strings --ignore-case "${fd_exclude_args[@]}" "$first_word" Library |
  match_and_rank "$1" | to_alfred_json
