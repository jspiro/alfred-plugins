#!/bin/bash
# Alfred Script Filter: search dot-prefixed files and folders in $HOME by path.
# Spotlight skips them, so this walks the disk with fd on every query.
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"

query=$1
# Names and globs skipped everywhere, one per line, from the workflow's configuration.
exclude_list=${excludes:-.git}

cd "$HOME" || exit 1

if ! command -v fd >/dev/null || ! command -v jq >/dev/null; then
  echo '{"items":[{"title":"Dotfiles Search needs fd and jq","subtitle":"Install them with: brew install fd jq","valid":false}]}'
  exit 0
fi

is_excluded() {
  local name=$1 ex
  while IFS= read -r ex; do
    [[ $name == "$ex" ]] && return 0
  done <<<"$exclude_list"
  return 1
}

list_candidates() {
  local roots=() fd_args=() entry ex
  while IFS= read -r ex; do
    [[ -n $ex ]] && fd_args+=(--exclude "$ex")
  done <<<"$exclude_list"
  for entry in .[!.]*; do
    is_excluded "$entry" && continue
    printf '%s\n' "$entry"
    [[ -d $entry ]] && roots+=("$entry")
  done
  fd --hidden --no-ignore "${fd_args[@]}" . "${roots[@]}"
}

# Keep paths containing every query word (case-insensitive), shortest first.
match_and_rank() {
  awk -v q="$query" '
    BEGIN { n = split(tolower(q), words, " ") }
    {
      path = tolower($0)
      for (i = 1; i <= n; i++) if (!index(path, words[i])) next
      sub(/\/$/, "")
      print length($0) "\t" $0
    }' | sort -n | head -n 40 | cut -f2-
}

list_candidates | match_and_rank | jq -R -n --arg home "$HOME" '
  {items: [inputs | ($home + "/" + .) as $abs | {
    title: (split("/") | last),
    subtitle: ("~/" + .),
    arg: $abs,
    type: "file:skipcheck",
    icon: {type: "fileicon", path: $abs}
  }]}'
