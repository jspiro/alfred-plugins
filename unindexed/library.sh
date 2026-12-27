#!/bin/bash
# Alfred Script Filter: search ~/Library, using the paths in the saved file list that are inside it.
# shellcheck source=filelist.sh
source "$(dirname "$0")/filelist.sh"
require_tools
parse_query "$1"
search_list "$HOME/Library/"
