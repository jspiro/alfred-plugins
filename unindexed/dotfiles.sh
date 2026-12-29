#!/bin/bash
# Alfred Script Filter: search dot-prefixed files and folders in $HOME by
# path, reading the disk on every search.
# shellcheck source=common.sh
source "$(dirname "$0")/common.sh"
browse_when_asked "$1"
require_tools
parse_query "$1"
cd "$HOME" || exit 1

# Dot-folders at the top of $HOME that are symbolic links, such as a ~/.config
# kept in a dotfiles repository. fd does not follow a link it meets while
# walking, but it does walk one named as a folder to search.
linked=()
for entry in .[!.]*; do
  [[ -L $entry && -d $entry ]] && linked+=("$entry/")
done

# Prints every dot-prefixed entry at the top of the current folder and
# everything inside them, as NUL-separated paths relative to it.
list_dotfiles() {
  # The first exclusion skips every top-level entry whose name does not start
  # with a dot, so only dot-prefixed entries are walked.
  fd --hidden --no-ignore --print0 --strip-cwd-prefix --exclude '/[!.]*' "${fd_exclude_args[@]}"
  ((${#linked[@]})) && fd --hidden --no-ignore --print0 "${fd_exclude_args[@]}" . "${linked[@]}"
}

list_dotfiles | sort_by_length | print_matches "" "$HOME/"
