#!/usr/bin/env bash
# Maintainer check. Never include matching content in CI output.
set -eu
exec python3 -I -B "$(dirname "$0")/check-privacy.py" "$@"
