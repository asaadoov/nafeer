#!/usr/bin/env bash
# Rehearsal check for the demo. Runs the whole demo automatically in a throwaway copy,
# on ports 18080/18081, without touching your demo repo or the app on :8080.
# Usage: ./selftest.sh        (add --offline after turning Wi-Fi off, to prove it works offline)
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
pass=0; fail=0
green=$'\033[1;32m'; red=$'\033[1;31m'; blue=$'\033[1;34m'; off=$'\033[0m'
ok()   { printf '%sPASS%s %s\n' "$green" "$off" "$1"; pass=$((pass + 1)); }
bad()  { printf '%sFAIL%s %s\n' "$red" "$off" "$1"; fail=$((fail + 1)); }
step() { printf '\n%s== %s%s\n' "$blue" "$1" "$off"; }

step "Prerequisites"
command -v git  >/dev/null && ok "git installed"  || bad "git is not installed"
command -v curl >/dev/null && ok "curl installed" || bad "curl is not installed"
if docker info >/dev/null 2>&1; then ok "Docker is running"; else bad "Docker is not running: start Docker Desktop, then run this again"; exit 1; fi
if git config user.name >/dev/null && git config user.email >/dev/null; then ok "git name and email are set"
else bad "git identity missing: git config --global user.name \"Your Name\" && git config --global user.email you@example.com"; fi
if docker image inspect python:3.12-slim >/dev/null 2>&1; then ok "base image is cached (needed offline)"
else bad "base image not cached: run ./prewarm.sh while you have internet"; fi
if [ "${1:-}" = "--offline" ]; then
  if curl -fsS -m 5 https://pypi.org >/dev/null 2>&1; then bad "--offline given, but the internet is still reachable (turn Wi-Fi off)"
  else ok "no internet connection, as intended"; fi
fi

WORK="$(mktemp -d)"
export NAME=nafeer-selftest PORT=18080 CANDIDATE_PORT=18081
cleanup() { docker rm -f "${NAME}-prod" "${NAME}-candidate" >/dev/null 2>&1; rm -rf "$WORK"; }
trap cleanup EXIT
cp -R "$HERE" "$WORK/app" && rm -rf "$WORK/app/.git"
cd "$WORK/app" || exit 1
if REMOTE_DIR="$WORK/production.git" ./setup-local-remote.sh >"$WORK/setup.log" 2>&1; then ok "local production remote created"
else bad "setup failed:"; cat "$WORK/setup.log"; exit 1; fi

health() { curl -fsS "http://localhost:${PORT}/healthz" 2>/dev/null; }
show_log() { printf '  last lines of the pipeline output:\n'; sed 's/\x1b\[[0-9;]*m//g' "$1" | tail -n 12 | sed 's/^/    /'; }

step "1 · First push deploys the app"
t0=$(date +%s); git push production main >"$WORK/p1.log" 2>&1
if curl -fsS "http://localhost:${PORT}" 2>/dev/null | grep -q "Hello from Nafeer"; then ok "app is live in $(( $(date +%s) - t0 ))s"
else bad "app did not come up"; show_log "$WORK/p1.log"; fi

step "2 · A code change goes live (the stage demo)"
sed -i.bak 's/Hello from Nafeer/Hello DevFest Khartoum/' app.py && rm -f app.py.bak
git commit -qam "New greeting"; good="$(git rev-parse --short HEAD)"
t0=$(date +%s); git push production main >"$WORK/p2.log" 2>&1
if curl -fsS "http://localhost:${PORT}" 2>/dev/null | grep -q "Hello DevFest Khartoum"; then ok "new greeting is live in $(( $(date +%s) - t0 ))s"
else bad "new greeting is not live"; show_log "$WORK/p2.log"; fi
health | grep -q "\"$good\"" && ok "page shows version $good (the commit ID)" || bad "version on the page is not $good"

step "3 · A broken commit is stopped"
./break.sh >/dev/null
git push production main >"$WORK/p3.log" 2>&1
grep -q "Tests failed" "$WORK/p3.log" && ok "pipeline stopped at the TEST stage" || { bad "pipeline did not stop at TEST"; show_log "$WORK/p3.log"; }
health | grep -q "\"$good\"" && ok "production still runs the good version $good" || bad "production changed after a broken commit"

step "4 · Fix and redeploy"
./fix.sh >/dev/null; fixed="$(git rev-parse --short HEAD)"
git push production main >"$WORK/p4.log" 2>&1
health | grep -q "\"$fixed\"" && ok "fixed version $fixed is live" || { bad "fixed version is not live"; show_log "$WORK/p4.log"; }

step "Result"
if [ "$fail" -eq 0 ]; then printf '%sAll %d checks passed. The demo is ready.%s\n' "$green" "$pass" "$off"
else printf '%s%d failed, %d passed.%s Fix the FAIL lines above, then run ./selftest.sh again.\n' "$red" "$fail" "$pass" "$off"; fi
[ "$fail" -eq 0 ]
