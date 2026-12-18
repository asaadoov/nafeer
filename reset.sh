#!/usr/bin/env bash
# Restarts production from the current commit (images and build cache are kept).
# A push with no new commit runs no pipeline, so this deploys HEAD itself.
cd "$(dirname "$0")"
docker rm -f nafeer-prod nafeer-candidate >/dev/null 2>&1 || true
echo "Demo containers removed. Redeploying the current commit…"
./pipeline.sh "$(git rev-parse --short HEAD)"
