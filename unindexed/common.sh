#!/bin/bash
# Shared by every script in the workflow: the skip list, query parsing,
# matching, and printing paths as Alfred results.
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"

max_results=40

# Names and globs to skip, one per line, from the Workflow's Configuration.
# fd skips a plain name wherever it appears. An entry containing a slash is a
# path, which fd would only look for at the top of the first folder it walks;
# the **/ prefix makes it match wherever that path appears.
exclude_list=${excludes:-}
fd_exclude_args=()
while IFS= read -r exclude; do
  [[ -n $exclude ]] || continue
  if [[ $exclude == */* && $exclude != '**/'* ]]; then
    exclude="**/${exclude#/}"
  fi
  fd_exclude_args+=(--exclude "$exclude")
done <<<"$exclude_list"

# Prints one Alfred row that cannot be actioned, from a title and a subtitle
# that contain no quotes. A third argument asks Alfred to run the script again
# after that many seconds.
message_row() {
  local rerun=
  [[ -n ${3:-} ]] && rerun="\"rerun\":$3,"
  printf '{%s"items":[{"title":"%s","subtitle":"%s","valid":false}]}\n' "$rerun" "$1" "$2"
}

# Returns when fd, jq, rg and perl are all installed. Otherwise prints an
# Alfred row naming the first one that is missing and ends the calling script.
require_tools() {
  local tool
  for tool in fd jq rg perl; do
    command -v "$tool" >/dev/null && continue
    message_row "$tool is not installed" \
      "Run: brew install fd jq ripgrep — or use Resolve Dependencies in Alfred Preferences. perl comes with macOS."
    exit 0
  done
}

# Tab on a result fills Alfred's search field with this mark and the result's
# path, which runs the script again with that as the query.
browse_mark='⇥ '

# Returns when the query is an ordinary search. When it is the browse mark and
# a path, shows that path in Alfred's own file navigation, where Alfred's file
# shortcuts apply, and ends the calling script with no results. The command is
# sent after the script has ended, so the empty results cannot replace the
# navigation.
browse_when_asked() {
  [[ $1 == "$browse_mark"* ]] || return 0
  (
    sleep 0.1
    osascript -e 'on run argv' \
      -e 'tell application id "com.runningwithcrayons.Alfred" to browse (item 1 of argv)' \
      -e 'end run' "${1#"$browse_mark"}"
  ) >/dev/null 2>&1 &
  printf '{"items":[]}\n'
  exit 0
}

# Splits the query into query_words and type_filter. The words -d and -f are
# not searched for: they limit results to folders (d) or files (f).
parse_query() {
  local words word
  query_words=()
  type_filter=
  read -r -a words <<<"$1"
  for word in "${words[@]}"; do
    case $word in
      -d) type_filter=d ;;
      -f) type_filter=f ;;
      *) query_words+=("$word") ;;
    esac
  done
}

# Reads paths separated by NUL bytes, as fd --print0 writes them, and prints
# them one per line, shortest first. A newline inside a name becomes the byte
# 0x01 so that every path stays on one line; to_alfred_json turns it back.
# The whole input is held in memory until it has all been read.
sort_by_length() {
  perl -0 -ne '
    chomp;
    tr/\n/\x01/;
    push @{$by_length[length]}, "$_\n";
    END { for (@by_length) { print @$_ if $_ } }'
}

# Prints the given text with regular-expression characters escaped.
regex_escape() {
  printf '%s' "$1" | sed 's/[][(){}.*+?^$|\\]/\\&/g'
}

# Keeps paths inside the given folder, or every path when it is empty.
keep_inside() {
  if [[ -n $1 ]]; then
    rg --no-line-number --regexp "^$(regex_escape "$1")."
  else
    cat
  fi
}

# Keeps paths containing the word, in any case. With a folder, the word must
# be in the part of the path inside that folder.
match_word() {
  local folder=$1 word=$2
  if [[ -n $folder ]]; then
    rg --no-line-number --regexp "^$(regex_escape "$folder").*(?i:$(regex_escape "$word"))"
  else
    rg --ignore-case --fixed-strings -e "$word"
  fi
}

# Keeps paths containing every word given after the first argument. The first
# argument is a folder ending with a slash, or empty to search every path.
filter_words() {
  local folder=$1 word=$2
  if (($# < 2)); then
    keep_inside "$folder"
    return
  fi
  shift 2
  match_word "$folder" "$word" | filter_words "$folder" "$@"
}

# Keeps folders, files or everything, as type_filter from parse_query says.
# Folders are the paths ending with a slash, as fd prints them.
filter_type() {
  case $type_filter in
    d) rg '/$' ;;
    f) rg --invert-match '/$' ;;
    *) cat ;;
  esac
}

# Reads paths, one per line, and prints them as Alfred file results. The
# argument is the folder the paths are relative to, ending with a slash, or
# empty when they are absolute.
to_alfred_json() {
  jq -R -n --arg home "$HOME" --arg base "$1" --arg mark "$browse_mark" '
    {items: [inputs | rtrimstr("/") | gsub("\u0001"; "\n") | ($base + .) as $abs | {
      title: ($abs | split("/") | last),
      subtitle: (if $abs | startswith($home + "/") then "~" + $abs[($home | length):] else $abs end),
      arg: $abs,
      autocomplete: ($mark + $abs),
      type: "file:skipcheck",
      icon: {type: "fileicon", path: $abs}
    }]}'
}

# Reads paths sorted shortest first and prints the first matches for the
# parsed query as Alfred results. The first argument limits the search to one
# folder, given with a trailing slash, or is empty. The second is the folder
# the paths are relative to, or empty when they are absolute.
print_matches() {
  filter_words "$1" "${query_words[@]}" | filter_type | head -n "$max_results" |
    to_alfred_json "$2"
}
