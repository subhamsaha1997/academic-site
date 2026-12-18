#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

# Build into a fresh directory so deleted notes and old drafts cannot linger.
output=$(mktemp -d .site-XXXXXXXX)
trap 'rm -rf -- "$output"' EXIT
hugo --destination "$output"
chmod 755 "$output"
rm -rf site
mv "$output" site
