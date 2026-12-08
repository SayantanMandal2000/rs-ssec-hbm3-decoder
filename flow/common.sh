# shellcheck shell=bash
# Shared helpers for the open-source EDA flow. Source from scripts in flow/.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD="${BUILD:-$ROOT/build}"
RTL_DIR="$ROOT/rtl"
# RTL files in compile order, read from rtl/rtl.f (comments and +incdir skipped)
mapfile -t RTL_FILES < <(grep -vE '^\s*(//|\+incdir|$)' "$ROOT/rtl/rtl.f" | sed "s#^#$ROOT/#")

c_info() { printf '\033[1;34m[%s]\033[0m %s\n' "$(basename "$0" .sh)" "$*"; }
c_ok()   { printf '\033[1;32m[ OK ]\033[0m %s\n' "$*"; }
c_fail() { printf '\033[1;31m[FAIL]\033[0m %s\n' "$*"; }

need() {  # need <tool>...  : exit 127 with a hint if a tool is missing
  local t missing=0
  for t in "$@"; do
    command -v "$t" >/dev/null 2>&1 || { c_fail "'$t' not found. Install the OSS CAD Suite (see flow/README.md) or run inside the Docker image."; missing=1; }
  done
  [ $missing -eq 0 ] || exit 127
}

# append a markdown fragment to the GitHub Actions job summary when running in CI
summary() { if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then cat >> "$GITHUB_STEP_SUMMARY"; else cat > /dev/null; fi; }
