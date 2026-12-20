#!/bin/sh
set -eu

version=${1:?expected PHP minor version}
today=${2:?expected UTC date in YYYY-MM-DD format}
if [ "$version" = 8.2 ] && [ "$today" \> 2026-12-31 ]; then
    echo false
else
    echo true
fi
