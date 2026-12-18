#!/usr/bin/env bash
# Reverts the breaking change.
set -euo pipefail
cd "$(dirname "$0")"
git revert --no-edit HEAD >/dev/null
echo "Reverted. Push again with:  git push production main"
