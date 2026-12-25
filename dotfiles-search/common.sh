#!/bin/bash
# Shared by the workflow's Script Filters: find paths with fd, keep the ones
# matching every query word, and print them as Alfred results.
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"

# Names and globs skipped everywhere, one per line, from the Workflow's Configuration.
exclude_list=${excludes:-.git}
fd_exclude_args=()
while IFS= read -r exclude; do
  [[ -n $exclude ]] && fd_exclude_args+=(--exclude "$exclude")
done <<<"$exclude_list"

require_tools() {
  command -v fd >/dev/null && command -v jq >/dev/null && return
  echo '{"items":[{"title":"fd and jq are required","subtitle":"Install via Homebrew: brew install fd jq — or use Resolve Dependencies in Alfred Preferences","valid":false}]}'
  exit 0
}

# Keep paths containing every query word (case-insensitive), shortest first.
match_and_rank() {
  awk -v q="$1" '
    BEGIN { n = split(tolower(q), words, " ") }
    {
      path = tolower($0)
      for (i = 1; i <= n; i++) if (!index(path, words[i])) next
      sub(/\/$/, "")
      print length($0) "\t" $0
    }' | sort -n | head -n 40 | cut -f2-
}

# Reads paths relative to $HOME, one per line.
to_alfred_json() {
  jq -R -n --arg home "$HOME" '
    {items: [inputs | ($home + "/" + .) as $abs | {
      title: (split("/") | last),
      subtitle: ("~/" + .),
      arg: $abs,
      type: "file:skipcheck",
      icon: {type: "fileicon", path: $abs}
    }]}'
}
