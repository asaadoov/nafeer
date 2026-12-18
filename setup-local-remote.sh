#!/usr/bin/env bash
# Creates a local "production" Git remote whose post-receive hook runs pipeline.sh.
# After this, `git push production main` triggers the full pipeline, with no internet needed.
set -euo pipefail
DEMO_DIR="$(cd "$(dirname "$0")" && pwd)"
REMOTE_DIR="${REMOTE_DIR:-$HOME/nafeer-production.git}"
cd "$DEMO_DIR"

if [ "$(git rev-parse --show-toplevel 2>/dev/null || true)" != "$DEMO_DIR" ]; then
  if git rev-parse --show-toplevel >/dev/null 2>&1; then
    echo "This folder is inside another Git repository. Copy it somewhere else first, e.g.:"
    echo "  cp -r \"$DEMO_DIR\" ~/nafeer-demo && ~/nafeer-demo/setup-local-remote.sh"
    exit 1
  fi
  git init -q -b main
  git add -A
  git -c user.name="Nafeer Demo" -c user.email="demo@example.com" commit -q -m "Nafeer: first version"
  echo "Initialised a Git repository in $DEMO_DIR"
fi

rm -rf "$REMOTE_DIR"
git init -q --bare -b main "$REMOTE_DIR"
cat >"$REMOTE_DIR/hooks/post-receive" <<'HOOK'
#!/usr/bin/env bash
# Runs the pipeline for every push to main.
GIT_DIR_ABS="$(cd "${GIT_DIR:-.}" && pwd)"
while read -r _old new ref; do
  [ "$ref" = "refs/heads/main" ] || continue
  work="$(mktemp -d)"
  git --git-dir="$GIT_DIR_ABS" --work-tree="$work" checkout -q -f "$new"
  sha="$(git --git-dir="$GIT_DIR_ABS" rev-parse --short "$new")"
  (cd "$work" && unset GIT_DIR && ./pipeline.sh "$sha")
  rm -rf "$work"
done
HOOK
chmod +x "$REMOTE_DIR/hooks/post-receive"

git remote remove production 2>/dev/null || true
git remote add production "$REMOTE_DIR"
if gh_url="$(git remote get-url github 2>/dev/null)"; then
  git remote set-url --add --push production "$REMOTE_DIR"
  git remote set-url --add --push production "$gh_url"
  echo "A push to production also goes to GitHub: $gh_url"
fi
echo "Ready. Push with:  git push production main"
