#!/bin/bash
# Alfred Script Filter: search the top levels of ~/Library by path.
# shellcheck source=common.sh
source "$(dirname "$0")/common.sh"
require_tools
cd "$HOME" || exit 1

# Walking all of ~/Library takes seconds, so stop at a depth that stays instant.
fd --hidden --no-ignore --max-depth "${library_depth:-5}" "${fd_exclude_args[@]}" . Library |
  match_and_rank "$1" | to_alfred_json
