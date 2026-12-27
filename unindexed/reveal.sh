#!/bin/bash
# Alfred Run Script: show the saved file list in Finder, or its folder when
# the list has not been built yet.
# shellcheck source=filelist.sh
source "$(dirname "$0")/filelist.sh"

if [[ -f $list ]]; then
  open -R "$list"
else
  open "$cache_dir"
fi
