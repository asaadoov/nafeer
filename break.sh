#!/usr/bin/env bash
# Commits a change that breaks the health check, to show the pipeline stopping it.
set -euo pipefail
cd "$(dirname "$0")"
sed -i.bak 's/status="ok"/status="broken"/' app.py && rm -f app.py.bak
git commit -q -am "Refactor health check"
echo "Committed a breaking change. Now run:  git push production main"
