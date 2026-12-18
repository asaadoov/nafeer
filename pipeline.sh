#!/usr/bin/env bash
# The Nafeer delivery pipeline: TEST -> BUILD -> DEPLOY -> VERIFY.
# Any failing step stops the pipeline, and production keeps running the old version.
set -euo pipefail

SHA="${1:-$(git rev-parse --short HEAD 2>/dev/null || echo dev)}"
PORT="${PORT:-8080}"
CANDIDATE_PORT="${CANDIDATE_PORT:-8081}"
IMAGE="nafeer:${SHA}"
PUBLIC_URL="${PUBLIC_URL:-https://nafeer.249x.si}"
NAME="${NAME:-nafeer}"   # container name prefix (the self-test uses its own)
LOG="$(mktemp)"
START=$(date +%s)

blue=$'\033[1;34m'; green=$'\033[1;32m'; red=$'\033[1;31m'; dim=$'\033[2m'; off=$'\033[0m'
stage() { printf '\n%s▶ %s%s\n' "$blue" "$1" "$off"; }
ok()    { printf '%s✔ %s%s\n' "$green" "$1" "$off"; }
fail()  {
  printf '%s✘ %s%s\n' "$red" "$1" "$off"
  [ -s "$LOG" ] && { printf '%s' "$dim"; tail -n 25 "$LOG"; printf '%s' "$off"; }
  printf '%s✘ Pipeline stopped. Production is still running the previous version.%s\n' "$red" "$off"
  exit 1
}

printf '%s━━━ Nafeer pipeline · commit %s ━━━%s\n' "$blue" "$SHA" "$off"

stage "1/4 TEST    run the automated tests"
docker build --progress=plain --target test . >"$LOG" 2>&1 || fail "Tests failed"
grep -Eo '[0-9]+ passed[^"]*' "$LOG" | tail -n 1 | sed 's/^/  /' || true
ok "All tests passed"

stage "2/4 BUILD   package one immutable image"
docker build --progress=plain --target release --build-arg "VERSION=${SHA}" -t "$IMAGE" . >"$LOG" 2>&1 \
  || fail "Image build failed"
ok "Built ${IMAGE}"

stage "3/4 DEPLOY  start the new version, check it, then switch"
docker rm -f ${NAME}-candidate >/dev/null 2>&1 || true
docker run -d --name ${NAME}-candidate -p "${CANDIDATE_PORT}:8080" "$IMAGE" >/dev/null
healthy=""
for _ in $(seq 1 30); do
  if curl -fsS "http://localhost:${CANDIDATE_PORT}/healthz" >/dev/null 2>&1; then healthy=yes; break; fi
  sleep 0.5
done
if [ -z "$healthy" ]; then
  docker logs ${NAME}-candidate >"$LOG" 2>&1 || true
  docker rm -f ${NAME}-candidate >/dev/null 2>&1 || true
  fail "New version is unhealthy, so it was never switched on"
fi
docker rm -f ${NAME}-candidate >/dev/null
docker rm -f ${NAME}-prod >/dev/null 2>&1 || true
docker run -d --name ${NAME}-prod --restart unless-stopped -p "${PORT}:8080" "$IMAGE" >/dev/null
ok "Production now runs ${IMAGE}"

stage "4/4 VERIFY  is production healthy?"
for _ in $(seq 1 30); do
  if curl -fsS "http://localhost:${PORT}/healthz" >"$LOG" 2>/dev/null; then break; fi
  sleep 0.5
done
grep -q '"status":"ok"' "$LOG" || fail "Production health check failed"
URL="http://localhost:${PORT}"
[ "$PORT" = 8080 ] && curl -fsS -m 3 "${PUBLIC_URL}/healthz" >/dev/null 2>&1 && URL="$PUBLIC_URL"
ok "${URL} is healthy: $(tr -d '\n' <"$LOG")"

printf '\n%s━━━ Done in %ss. No SSH, no ticket, no manual steps. ━━━%s\n' "$green" "$(( $(date +%s) - START ))" "$off"
rm -f "$LOG"
