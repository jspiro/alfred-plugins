#!/bin/bash
# Alfred Script Filter: rebuild the saved file list now and show progress.
# Alfred re-runs this every second with the variables it printed, so
# refresh_started is empty only on the first run.
# shellcheck source=filelist.sh
source "$(dirname "$0")/filelist.sh"
require_tools
require_roots

started=${refresh_started:-}
if [[ -z $started ]]; then
  rebuild_in_background
  started=$(date +%s)
fi

if [[ -d $lock ]]; then
  jq -n --arg started "$started" --arg elapsed "$(($(date +%s) - started))" '{
    rerun: 1,
    variables: {refresh_started: $started},
    items: [{title: "Rebuilding the file list…", subtitle: ($elapsed + " s so far"), valid: false}]
  }'
elif [[ -f $list ]] && (($(stat -f %m "$list") >= started)); then
  jq -n --arg count "$(wc -l <"$list" | tr -d ' ')" '{
    items: [{title: ($count + " files and folders listed"), subtitle: "↩ Search everywhere", arg: ""}]
  }'
else
  message_row "The file list could not be rebuilt" "The walk was interrupted. Run the refresh again."
fi
