#!/usr/bin/env bats
# Runs the workflow's scripts against a throwaway home folder and cache.
# Run with: bats tests

setup() {
  workflow="$BATS_TEST_DIRNAME/.."
  # fd prints physical paths, and the temporary folder is behind a symlink.
  tmp=$(cd "$BATS_TEST_TMPDIR" && pwd -P)
  outside="$tmp/outside"
  export HOME="$tmp/home"
  export alfred_workflow_cache="$tmp/cache"
  export everywhere_roots="$HOME"$'\n'"$outside"
  export excludes=$'.git\nnode_modules'
  unset cache_minutes refresh_started

  mkdir -p "$HOME/.config/shell/archive" "$HOME/.config/.git" "$HOME/.config/node_modules" \
    "$HOME/.ssh" "$HOME/Library/LaunchAgents" "$HOME/Documents" "$outside/etc"
  touch "$HOME/.zshrc" "$HOME/.config/shell/aliases.sh" "$HOME/.config/shell/Env File.txt" \
    "$HOME/.config/shell/it's [odd] *star*.txt" "$HOME/.config/shell/back\\slash.txt" \
    "$HOME/.config/shell/CAFÉ.txt" "$HOME/.config/.git/HEAD" "$HOME/.config/node_modules/pkg.json" \
    "$HOME/.ssh/config" "$HOME/Library/LaunchAgents/agent.plist" "$HOME/Documents/visible.txt" \
    "$outside/etc/hosts"
}

# Prints the path of every result in $output, one per line.
paths() {
  jq -r '.items[].arg' <<<"$output"
}

# Returns once no walk holds a lock, or after ten seconds.
wait_for_rebuild() {
  local tries=0
  while compgen -G "$alfred_workflow_cache/*.lock" >/dev/null && ((tries++ < 100)); do
    sleep 0.1
  done
}

# Builds the saved list for the current settings and waits for it.
build_list() {
  "$workflow/everywhere.sh" warmup >/dev/null
  wait_for_rebuild
}

# Prints the saved lists in the cache; fails when there are none.
list_files() {
  compgen -G "$alfred_workflow_cache/everywhere-*.txt"
}

# --- dot ---

@test "dot: every word must match, in any case" {
  run "$workflow/dotfiles.sh" "CONFIG aliases"
  [ "$(paths)" = "$HOME/.config/shell/aliases.sh" ]
}

@test "dot: finds a dotfile at the top of home" {
  run "$workflow/dotfiles.sh" "zshrc"
  [ "$(paths)" = "$HOME/.zshrc" ]
}

@test "dot: the subtitle shows the home folder as a tilde" {
  tilde='~'
  run "$workflow/dotfiles.sh" "zshrc"
  [ "$(jq -r '.items[0].subtitle' <<<"$output")" = "$tilde/.zshrc" ]
  [ "$(jq -r '.items[0].title' <<<"$output")" = ".zshrc" ]
}

@test "dot: does not search visible folders" {
  run "$workflow/dotfiles.sh" "visible"
  [ "$(jq '.items | length' <<<"$output")" -eq 0 ]
}

@test "dot: shortest path comes first" {
  run "$workflow/dotfiles.sh" "config"
  [ "$(paths | head -n 1)" = "$HOME/.config" ]
}

@test "dot: -d keeps folders only, wherever it is in the query" {
  run "$workflow/dotfiles.sh" "-d shell"
  [ "$(paths)" = "$HOME/.config/shell"$'\n'"$HOME/.config/shell/archive" ]
  run "$workflow/dotfiles.sh" "shell -d"
  [ "$(paths)" = "$HOME/.config/shell"$'\n'"$HOME/.config/shell/archive" ]
}

@test "dot: -f keeps files only" {
  run "$workflow/dotfiles.sh" "ssh -f"
  [ "$(paths)" = "$HOME/.ssh/config" ]
}

@test "dot: a query of only -d lists folders" {
  run "$workflow/dotfiles.sh" "-d"
  [[ "$(paths)" == *"$HOME/.ssh"* ]]
  [[ "$(paths)" != *".zshrc"* ]]
}

@test "dot: at most 40 results" {
  for n in $(seq 1 60); do touch "$HOME/.config/shell/many-$n.txt"; done
  run "$workflow/dotfiles.sh" "many"
  [ "$(jq '.items | length' <<<"$output")" -eq 40 ]
}

@test "dot: names with spaces, quotes, brackets and stars" {
  run "$workflow/dotfiles.sh" "env file"
  [ "$(paths)" = "$HOME/.config/shell/Env File.txt" ]
  run "$workflow/dotfiles.sh" "it's [odd] *star*"
  [ "$(paths)" = "$HOME/.config/shell/it's [odd] *star*.txt" ]
}

@test "dot: a backslash in the query is matched as typed" {
  run "$workflow/dotfiles.sh" 'back\slash'
  [ "$(paths)" = "$HOME/.config/shell/back\\slash.txt" ]
}

@test "dot: accented letters match in any case" {
  run "$workflow/dotfiles.sh" "café"
  [ "$(paths)" = "$HOME/.config/shell/CAFÉ.txt" ]
}

@test "dot: names in the skip list are skipped" {
  run "$workflow/dotfiles.sh" "HEAD"
  [ "$(jq '.items | length' <<<"$output")" -eq 0 ]
}

@test "dot: an empty skip list skips nothing" {
  excludes="" run "$workflow/dotfiles.sh" "HEAD"
  [ "$(paths)" = "$HOME/.config/.git/HEAD" ]
}

@test "dot: a home with no dot-folders lists only its dotfiles" {
  rm -r "$HOME/.config" "$HOME/.ssh"
  run "$workflow/dotfiles.sh" "-f"
  [ "$(paths)" = "$HOME/.zshrc" ]
}

@test "dot: a glob in the skip list applies to entries at the top of home" {
  excludes=".z*" run "$workflow/dotfiles.sh" "zshrc"
  [ "$(jq '.items | length' <<<"$output")" -eq 0 ]
}

@test "dot: a skip entry with a slash is skipped wherever that path appears" {
  mkdir -p "$HOME/.cargo/registry" "$HOME/.config/nested/.cargo/registry"
  touch "$HOME/.cargo/registry/crate.txt" "$HOME/.config/nested/.cargo/registry/crate.txt" \
    "$HOME/.cargo/keep-crate.txt"
  excludes=".cargo/registry" run "$workflow/dotfiles.sh" "crate"
  [ "$(paths)" = "$HOME/.cargo/keep-crate.txt" ]
}

@test "dot: a name containing a newline is one result with its real path" {
  touch "$HOME/.config/shell/new"$'\n'"line.txt"
  run "$workflow/dotfiles.sh" "line.txt"
  [ "$(jq -r '.items[0].arg' <<<"$output")" = "$HOME/.config/shell/new"$'\n'"line.txt" ]
  [ "$(jq '.items | length' <<<"$output")" -eq 1 ]
}

@test "dot: searches inside a top-level dot-folder that is a symbolic link" {
  mkdir -p "$outside/dotfiles-repo/vim/colors"
  touch "$outside/dotfiles-repo/vim/colors/theme.vim" "$outside/dotfiles-repo/vim/Visible.txt"
  ln -s "$outside/dotfiles-repo/vim" "$HOME/.vim"
  run "$workflow/dotfiles.sh" "theme"
  [ "$(paths)" = "$HOME/.vim/colors/theme.vim" ]
  run "$workflow/dotfiles.sh" "vim visible"
  [ "$(paths)" = "$HOME/.vim/Visible.txt" ]
}

@test "a missing tool is named in a row instead of results" {
  run bash -c 'source "$1/common.sh"; PATH=/nonexistent; require_tools; echo unreachable' _ "$workflow"
  [ "$(jq -r '.items[0].title' <<<"$output")" = "fd is not installed" ]
  [[ "$output" != *unreachable* ]]
}

# --- everywhere ---

@test "everywhere: the first search reports the build and asks Alfred to re-run" {
  run "$workflow/everywhere.sh" "hosts"
  [ "$(jq '.rerun' <<<"$output")" -eq 1 ]
  [ "$(jq -r '.items[0].valid' <<<"$output")" = "false" ]
  wait_for_rebuild
}

@test "everywhere: finds files in every configured folder" {
  build_list
  run "$workflow/everywhere.sh" "hosts"
  [ "$(paths)" = "$outside/etc/hosts" ]
  run "$workflow/everywhere.sh" "visible"
  [ "$(paths)" = "$HOME/Documents/visible.txt" ]
}

@test "everywhere: -d and -f limit the type" {
  build_list
  run "$workflow/everywhere.sh" "launchagents -d"
  [ "$(paths)" = "$HOME/Library/LaunchAgents" ]
  run "$workflow/everywhere.sh" "-f launchagents"
  [ "$(paths)" = "$HOME/Library/LaunchAgents/agent.plist" ]
}

@test "everywhere: names in the skip list are not listed" {
  build_list
  run "$workflow/everywhere.sh" "pkg.json"
  [ "$(jq '.items | length' <<<"$output")" -eq 0 ]
}

@test "everywhere: a configured folder that does not exist is ignored" {
  everywhere_roots="$HOME"$'\n'"/nonexistent/folder"
  build_list
  run "$workflow/everywhere.sh" "zshrc"
  [ "$(paths)" = "$HOME/.zshrc" ]
}

@test "everywhere: a new file is missing until the list is rebuilt" {
  build_list
  touch "$HOME/Documents/newcomer.txt"
  run "$workflow/everywhere.sh" "newcomer"
  [ "$(jq '.items | length' <<<"$output")" -eq 0 ]
}

@test "everywhere: an old list still answers and is rebuilt in the background" {
  build_list
  touch "$HOME/Documents/newcomer.txt"
  sleep 1
  cache_minutes=0 run "$workflow/everywhere.sh" "zshrc"
  [ "$(paths)" = "$HOME/.zshrc" ]
  wait_for_rebuild
  run "$workflow/everywhere.sh" "newcomer"
  [ "$(paths)" = "$HOME/Documents/newcomer.txt" ]
}

@test "everywhere: a reuse time that is not a whole number counts as 60 minutes" {
  build_list
  touch "$HOME/Documents/newcomer.txt"
  sleep 1
  for minutes in 1.5 abc ""; do
    cache_minutes=$minutes run "$workflow/everywhere.sh" "zshrc"
    [ "$(paths)" = "$HOME/.zshrc" ]
    wait_for_rebuild
  done
  run "$workflow/everywhere.sh" "newcomer"
  [ "$(jq '.items | length' <<<"$output")" -eq 0 ]
}

@test "everywhere: changing the folders replaces the old list" {
  build_list
  first=$(list_files)
  everywhere_roots="$HOME"
  build_list
  [ "$(list_files | wc -l)" -eq 1 ]
  [ "$(list_files)" != "$first" ]
}

@test "everywhere: a skip entry with a slash applies under every folder" {
  mkdir -p "$HOME/.cargo/registry" "$outside/.cargo/registry"
  touch "$HOME/.cargo/registry/crate.txt" "$outside/.cargo/registry/crate.txt" "$outside/keep-crate.txt"
  excludes=".cargo/registry"
  build_list
  run "$workflow/everywhere.sh" "crate"
  [ "$(paths)" = "$outside/keep-crate.txt" ]
}

@test "everywhere: the shortest paths come first however many match" {
  mkdir -p "$outside/deep/deeper/deepest"
  for n in $(seq 1 60); do touch "$outside/deep/deeper/deepest/match-$n.txt"; done
  touch "$outside/match"
  build_list
  run "$workflow/everywhere.sh" "match"
  [ "$(paths | head -n 1)" = "$outside/match" ]
  [ "$(jq '.items | length' <<<"$output")" -eq 40 ]
}

@test "everywhere: a name containing a newline is one result with its real path" {
  touch "$outside/etc/new"$'\n'"line.txt"
  build_list
  run "$workflow/everywhere.sh" "line.txt"
  [ "$(jq -r '.items[0].arg' <<<"$output")" = "$outside/etc/new"$'\n'"line.txt" ]
  [ "$(jq '.items | length' <<<"$output")" -eq 1 ]
}

@test "everywhere: a folder may be written with a leading tilde" {
  everywhere_roots='~'
  build_list
  run "$workflow/everywhere.sh" "visible"
  [ "$(paths)" = "$HOME/Documents/visible.txt" ]
}

@test "everywhere: a folder inside another listed folder is not walked twice" {
  everywhere_roots="$HOME/Library"$'\n'"$HOME"$'\n'"$HOME/"
  build_list
  run "$workflow/everywhere.sh" "agent.plist"
  [ "$(paths)" = "$HOME/Library/LaunchAgents/agent.plist" ]
}

@test "everywhere: says so when no configured folder exists" {
  everywhere_roots="/nonexistent/one"$'\n'"/nonexistent/two"
  run "$workflow/everywhere.sh" "zshrc"
  [ "$(jq -r '.items[0].title' <<<"$output")" = "None of the configured folders exist" ]
  [ "$(jq '.rerun' <<<"$output")" = "null" ]
  run list_files
  [ "$status" -ne 0 ]
}

@test "lock: a lock whose process is gone is cleared and the list is built" {
  "$workflow/everywhere.sh" warmup >/dev/null
  wait_for_rebuild
  stale=$(list_files).lock
  rm "$(list_files)"
  mkdir "$stale"
  echo 999999 >"$stale/pid"
  run "$workflow/everywhere.sh" "zshrc"
  wait_for_rebuild
  run "$workflow/everywhere.sh" "zshrc"
  [ "$(paths)" = "$HOME/.zshrc" ]
}

@test "lock: a lock held by a running process is left alone" {
  build_list
  held=$(list_files).lock
  rm "$(list_files)"
  sleep 30 &
  holder=$!
  mkdir "$held"
  echo "$holder" >"$held/pid"
  run "$workflow/everywhere.sh" "zshrc"
  [ "$(jq '.rerun' <<<"$output")" -eq 1 ]
  [ "$(cat "$held/pid")" = "$holder" ]
  run list_files
  [ "$status" -ne 0 ]
  kill "$holder"
}

# --- lib ---

@test "lock: a lock that never recorded a process is cleared after ten seconds" {
  build_list
  orphan=$(list_files).lock
  rm "$(list_files)"
  mkdir "$orphan"
  touch -t 202001010000 "$orphan"
  run "$workflow/everywhere.sh" "zshrc"
  wait_for_rebuild
  run "$workflow/everywhere.sh" "zshrc"
  [ "$(paths)" = "$HOME/.zshrc" ]
}

@test "lock: a walk whose file has not grown for ten minutes is replaced" {
  build_list
  stuck=$(list_files).lock
  unsorted=$(list_files).tmp
  rm "$(list_files)"
  sleep 30 &
  holder=$!
  mkdir "$stuck"
  echo "$holder" >"$stuck/pid"
  touch -t 202001010000 "$unsorted.$holder"
  run "$workflow/everywhere.sh" "zshrc"
  wait_for_rebuild
  kill "$holder"
  run "$workflow/everywhere.sh" "zshrc"
  [ "$(paths)" = "$HOME/.zshrc" ]
  [ ! -e "$unsorted.$holder" ]
}

@test "lib: returns only paths in ~/Library" {
  build_list
  run "$workflow/library.sh" "agent"
  [ "$(paths)" = "$HOME/Library/LaunchAgents"$'\n'"$HOME/Library/LaunchAgents/agent.plist" ]
  run "$workflow/library.sh" "zshrc"
  [ "$(jq '.items | length' <<<"$output")" -eq 0 ]
}

@test "lib: ignores a copy of the home path kept somewhere else" {
  mkdir -p "$outside/backup$HOME/Library"
  touch "$outside/backup$HOME/Library/decoy.plist"
  build_list
  run "$workflow/library.sh" "plist"
  [ "$(paths)" = "$HOME/Library/LaunchAgents/agent.plist" ]
}

@test "lib: words match the path inside ~/Library, not the folder itself" {
  build_list
  run "$workflow/library.sh" "library"
  [ "$(jq '.items | length' <<<"$output")" -eq 0 ]
  run "$workflow/library.sh" "-d"
  [ "$(paths)" = "$HOME/Library/LaunchAgents" ]
}

@test "lib: -f keeps files only" {
  build_list
  run "$workflow/library.sh" "agent -f"
  [ "$(paths)" = "$HOME/Library/LaunchAgents/agent.plist" ]
}

@test "lib: works when the home path has spaces and regular-expression characters" {
  odd="$tmp/ho me (x) [a]+"
  mkdir -p "$odd/Library/Prefs"
  touch "$odd/Library/Prefs/app.plist" "$odd/elsewhere.plist"
  HOME="$odd" everywhere_roots="$odd" build_list
  HOME="$odd" everywhere_roots="$odd" run "$workflow/library.sh" "plist"
  [ "$(paths)" = "$odd/Library/Prefs/app.plist" ]
}

# --- everywhere-refresh ---

@test "refresh: starts a rebuild, then reports the count" {
  run "$workflow/refresh.sh"
  [ "$(jq '.rerun' <<<"$output")" -eq 1 ]
  started=$(jq -r '.variables.refresh_started' <<<"$output")
  [[ $started =~ ^[0-9]+$ ]]
  wait_for_rebuild
  refresh_started=$started run "$workflow/refresh.sh"
  [ "$(jq '.rerun' <<<"$output")" = "null" ]
  [[ "$(jq -r '.items[0].title' <<<"$output")" =~ ^[0-9]+\ files\ and\ folders\ listed$ ]]
}

@test "refresh: rebuilds an existing list so that new files are found" {
  build_list
  touch "$HOME/Documents/newcomer.txt"
  sleep 1
  run "$workflow/refresh.sh"
  started=$(jq -r '.variables.refresh_started' <<<"$output")
  wait_for_rebuild
  refresh_started=$started run "$workflow/refresh.sh"
  [[ "$(jq -r '.items[0].title' <<<"$output")" == *"files and folders listed" ]]
  run "$workflow/everywhere.sh" "newcomer"
  [ "$(paths)" = "$HOME/Documents/newcomer.txt" ]
}

@test "refresh: says so when the list was not rebuilt" {
  build_list
  refresh_started=$(($(date +%s) + 3600)) run "$workflow/refresh.sh"
  [ "$(jq -r '.items[0].title' <<<"$output")" = "The file list could not be rebuilt" ]
}

# --- workflow wiring ---

@test "plist: Command-Return on a result of each search reveals it in Finder" {
  run jq -r '
    . as $w
    | [$w.objects[] | select(.type == "alfred.workflow.action.revealfile").uid] as $reveal
    | [$w.objects[]
        | select(.config.scriptfile as $s | ["dotfiles.sh", "library.sh", "everywhere.sh"] | index($s))
        | select(any($w.connections[.uid][]?; .modifiers == 1048576 and (.destinationuid | IN($reveal[]))))
        | .config.scriptfile]
    | sort | join(" ")' <(plutil -convert json -o - "$workflow/info.plist")
  [ "$output" = "dotfiles.sh everywhere.sh library.sh" ]
}

# --- browse in Alfred ---

@test "browse: Tab fills the search field with the browse mark and the path" {
  run "$workflow/dotfiles.sh" "zshrc"
  [ "$(jq -r '.items[0].autocomplete' <<<"$output")" = "⇥ $HOME/.zshrc" ]
}

@test "browse: a query with the browse mark opens the path in Alfred instead of searching" {
  mkdir "$tmp/bin"
  export browsed="$tmp/browsed"
  cat >"$tmp/bin/osascript" <<'STUB'
#!/bin/bash
printf '%s\n' "${@: -1}" >"$browsed"
STUB
  chmod +x "$tmp/bin/osascript"
  for script in dotfiles.sh library.sh everywhere.sh; do
    rm -f "$tmp/browsed"
    PATH="$tmp/bin:$PATH" run "$workflow/$script" "⇥ $HOME/.config/shell/Env File.txt"
    [ "$(jq '.items | length' <<<"$output")" -eq 0 ]
    tries=0
    until [ -s "$tmp/browsed" ] || ((tries++ >= 50)); do sleep 0.1; done
    [ "$(cat "$tmp/browsed")" = "$HOME/.config/shell/Env File.txt" ]
  done
  run list_files
  [ "$status" -ne 0 ]
}
