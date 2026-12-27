#!/bin/bash
# The saved file list behind the Everywhere search. Walking the search folders
# takes several seconds, so searches read a saved list instead: one path per
# line, shortest first, rebuilt in the background when it gets old.
# shellcheck source=common.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

cache_dir=${alfred_workflow_cache:-${TMPDIR:-/tmp}/unindexed}
default_roots="$HOME
/Applications
/Library
/opt
/usr/local
/private/etc
/Users/Shared"
roots_list=${everywhere_roots:-$default_roots}

# Prints the folder with a leading ~ replaced by $HOME and no trailing slash.
normalize_folder() {
  local folder=$1 tilde='~'
  [[ $folder == "$tilde" || $folder == "$tilde/"* ]] && folder=$HOME${folder#"$tilde"}
  [[ $folder == / ]] || folder=${folder%/}
  printf '%s\n' "$folder"
}

# Succeeds when the folder is one of, or inside one of, the folders given after it.
is_inside_any() {
  local folder=$1 other
  shift
  for other in "$@"; do
    [[ $folder == "$other" || $folder == "${other%/}/"* ]] && return 0
  done
  return 1
}

# Prints the configured folders that exist, one per line, shortest first.
existing_folders() {
  local folder
  while IFS= read -r folder; do
    folder=$(normalize_folder "$folder")
    [[ -d $folder ]] && printf '%d\t%s\n' "${#folder}" "$folder"
  done <<<"$roots_list" | sort -n | cut -f2-
}

# The folders to walk. One that is listed twice, or is inside another listed
# folder, is left out so that no path is walked twice.
roots=()
while IFS= read -r root; do
  [[ -n $root ]] || continue
  is_inside_any "$root" "${roots[@]}" || roots+=("$root")
done < <(existing_folders)

# The folders, the exclusions and the list's format are part of the name, so
# changing any of them starts a new list.
list="$cache_dir/everywhere-$(md5 -q -s "sorted|$roots_list|$exclude_list").txt"
# A folder holding the file "pid", which names the process walking the disk.
lock="$list.lock"

# Returns when at least one configured folder exists. Otherwise prints an
# Alfred row saying so and ends the calling script.
require_roots() {
  ((${#roots[@]})) && return
  message_row "None of the configured folders exist" \
    "Check the Everywhere Folders in the workflow configuration"
  exit 0
}

# Prints how many seconds ago the file or folder at the given path was last
# modified, or 0 when it is gone.
age_of() {
  local modified
  modified=$(stat -f %m "$1" 2>/dev/null) || modified=$(date +%s)
  echo $(($(date +%s) - modified))
}

# Prints how many seconds the list is reused before it is rebuilt. A setting
# that is not a whole number of minutes counts as 60.
reuse_seconds() {
  local minutes=${cache_minutes:-60}
  [[ $minutes =~ ^[0-9]+$ ]] || minutes=60
  echo $((10#$minutes * 60))
}

# Prints the absolute path of everything under the folders to walk, hidden
# and ignored files included, separated by NUL bytes. Folders end with a slash.
walk_roots() {
  # Staying on each folder's own volume keeps out external disks, network
  # mounts and the copy of the whole disk under /System/Volumes/Data.
  fd --hidden --no-ignore --absolute-path --one-file-system --print0 \
    "${fd_exclude_args[@]}" . "${roots[@]}" 2>/dev/null
}

# Deletes lists saved for other folders or exclusions, unless one was written
# after this walk began: that one belongs to settings changed since.
remove_older_lists() {
  local other
  for other in "$cache_dir"/everywhere-*.txt; do
    [[ $other == "$list" || $other -nt "$lock/pid" ]] || rm -f "$other"
  done
}

# Walks the folders and replaces the saved list with the result. The argument
# is the walking process's ID, which names its unfinished files. The walk is
# written unsorted first, so that file grows for as long as the walk is alive.
# Call only while holding the lock.
rebuild_list() {
  local unsorted="$list.tmp.$1"
  walk_roots >"$unsorted"
  # An fd status of 128 or more means it was killed, so the walk is incomplete.
  if (($? >= 128)) || ! sort_by_length <"$unsorted" >"$unsorted.sorted"; then
    rm -f "$unsorted" "$unsorted.sorted"
    return 1
  fi
  mv "$unsorted.sorted" "$list"
  rm -f "$unsorted"
  remove_older_lists
}

# Prints the ID of the process holding the lock, or nothing.
lock_owner() {
  cat "$lock/pid" 2>/dev/null
}

remove_lock() {
  rm -f "$lock/pid"
  rmdir "$lock" 2>/dev/null
}

# Removes the lock if the process with the given ID still holds it.
release_lock() {
  [[ $(lock_owner) == "$1" ]] && remove_lock
  return 0
}

# Rebuilds the list in the background, ignoring the signal Alfred sends a
# Script Filter on the next keystroke. The lock keeps it to one walk at a time.
rebuild_in_background() {
  mkdir "$lock" 2>/dev/null || return 0
  (
    trap '' TERM HUP INT
    # bash 3.2 cannot name a subshell's own process ID; a child can report it.
    sh -c 'echo "$PPID"' >"$lock/pid"
    walker=$(lock_owner)
    rebuild_list "$walker"
    release_lock "$walker"
  ) >/dev/null 2>&1 &
}

# Succeeds when the walk by the given process has stopped: the process is
# gone, or its unsorted file has not grown for ten minutes. With no process
# ID, succeeds when the lock is over ten seconds old, since a walk records its
# ID as it starts.
lock_is_stale() {
  local walker=$1
  if [[ -z $walker ]]; then
    (($(age_of "$lock") > 10))
    return
  fi
  kill -0 "$walker" 2>/dev/null || return 0
  [[ -f $list.tmp.$walker ]] && (($(age_of "$list.tmp.$walker") > 600))
}

# Removes a lock whose walk has stopped, along with its unfinished files.
clear_stale_lock() {
  [[ -d $lock ]] || return 0
  local walker
  walker=$(lock_owner)
  lock_is_stale "$walker" || return 0
  # Another search may have cleared this lock and started a new walk meanwhile.
  [[ $(lock_owner) == "$walker" ]] || return 0
  rm -f "$list.tmp.$walker" "$list.tmp.$walker.sorted"
  remove_lock
}

# Prints Alfred results for the parsed query. The argument limits the search
# to one folder, given with a trailing slash, or is empty to search every
# path. The list is rebuilt in the background once it is older than the
# configured time; until then, newer files are not found.
search_list() {
  require_roots
  if [[ ! -f $list ]]; then
    rebuild_in_background
    message_row "Building the file list…" \
      "The first build can take ten seconds or more; results appear when it is ready" 1
    return
  fi
  (($(age_of "$list") > $(reuse_seconds))) && rebuild_in_background
  print_matches "$1" "" <"$list"
}

mkdir -p "$cache_dir"
clear_stale_lock
