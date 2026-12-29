#!/bin/bash
# Alfred Script Filter: search the saved list of every file under the configured folders.
# shellcheck source=filelist.sh
source "$(dirname "$0")/filelist.sh"
browse_when_asked "$1"
require_tools
parse_query "$1"
search_list ""
