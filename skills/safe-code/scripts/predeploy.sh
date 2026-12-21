#!/usr/bin/env bash
# Called from the project root as a blocking pre-deploy step. Never deploys.
set -eu
here="$(cd "$(dirname "$0")" && pwd -P)"
if [ "$#" -gt 1 ]; then
  echo 'Expected at most one relative migrations directory.' >&2
  exit 2
fi
if [ "$#" -eq 1 ]; then
  DIR="$1"
else
  DIR=''
  for path in migrations db/migrations database/migrations drizzle; do
    [ -d "$path" ] || continue
    if [ -n "$DIR" ]; then
      echo 'Multiple migration directories. Check each explicitly.' >&2
      exit 2
    fi
    DIR="$path"
  done
fi
if [ -z "$DIR" ]; then
  echo 'No SQL directory detected. Check the native migration runner.' >&2
  exit 2
fi
exec python3 -I -B "$here/check-migrations.py" "$DIR"
