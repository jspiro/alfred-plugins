#!/bin/bash
# Alfred Script Filter: search dot-prefixed files and folders in $HOME by path.
# shellcheck source=common.sh
source "$(dirname "$0")/common.sh"
require_tools
cd "$HOME" || exit 1

is_excluded() {
  local name=$1 exclude
  while IFS= read -r exclude; do
    [[ $name == "$exclude" ]] && return 0
  done <<<"$exclude_list"
  return 1
}

list_dotfiles() {
  local roots=() entry
  for entry in .[!.]*; do
    is_excluded "$entry" && continue
    printf '%s\n' "$entry"
    [[ -d $entry ]] && roots+=("$entry")
  done
  fd --hidden --no-ignore "${fd_exclude_args[@]}" . "${roots[@]}"
}

list_dotfiles | match_and_rank "$1" | to_alfred_json
