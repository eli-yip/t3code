#!/usr/bin/env bash
set -euo pipefail

# Sync fork hack/main onto upstream/main and rebuild the T3 server bundle.
# Usage:
#   ./scripts/hack-sync.sh            # rebase onto upstream/main + build server & web
#   ./scripts/hack-sync.sh --build-only
#   ./scripts/hack-sync.sh --desktop  # also build macOS arm64 desktop DMG

REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO_DIR"

BUILD_ONLY=false
BUILD_DESKTOP=false
for arg in "$@"; do
  case "$arg" in
    --build-only) BUILD_ONLY=true ;;
    --desktop) BUILD_DESKTOP=true ;;
    *)
      echo "Unknown option: $arg" >&2
      exit 1
      ;;
  esac
done

run_pnpm() {
  if command -v mise >/dev/null 2>&1; then
    mise exec node@26.15.1 pnpm@12.26.0 -- pnpm "$@"
  else
    pnpm "$@"
  fi
}

if [[ "$BUILD_ONLY" == "false" ]]; then
  echo "==> Fetching upstream/main..."
  git fetch upstream main
  echo "==> Rebasing hack/main onto upstream/main..."
  git checkout hack/main
  git rebase upstream/main
  echo "==> Installing dependencies..."
  run_pnpm install --frozen-lockfile
fi

echo "==> Building @t3tools/web and t3 server..."
run_pnpm exec vp run --filter @t3tools/web --filter t3 build

if [[ "$BUILD_DESKTOP" == "true" ]]; then
  echo "==> Building macOS arm64 desktop DMG..."
  run_pnpm dist:desktop:dmg:arm64
fi

echo "==> Done! Start custom server with:"
echo "    T3CODE_DISABLE_AUTO_UPDATE=true T3CODE_WORKTREE_LFS=cached mise exec node@26.15.1 -- node $REPO_DIR/apps/server/dist/bin.mjs"
