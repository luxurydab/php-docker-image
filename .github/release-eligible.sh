#!/bin/sh
set -eu

version=${1:?expected PHP minor version}
today=${2:?expected UTC date in YYYY-MM-DD format}
selected=${3:-All}
case "$version" in
    7.4|8.0|8.1)
        if [ "$selected" = "PHP $version" ]; then
            echo true
        else
            echo false
        fi
        exit 0 ;;
    # Inclusive security support dates: https://www.php.net/supported-versions.php
    8.2) support_until=2026-12-31 ;;
    8.3) support_until=2027-12-31 ;;
    8.4) support_until=2028-12-31 ;;
    8.5) support_until=2029-12-31 ;;
    8.6) support_until=2030-12-31 ;;
    *) echo "No release policy for PHP $version" >&2; exit 1 ;;
esac

if [ "$today" \> "$support_until" ]; then
    echo false
else
    echo true
fi
