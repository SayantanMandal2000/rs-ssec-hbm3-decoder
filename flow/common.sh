# shellcheck shell=bash
# Shared helpers for the open-source EDA flow. Source from scripts in flow/.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# Every flow script runs from the repo root and writes repo-relative paths into the
# Yosys / SBY scripts it generates, so a clone under a path with spaces
# (e.g. "/mnt/d/My Classes/...") still works: those script languages split on spaces.
cd "$ROOT"
BUILD="${BUILD:-build}"
RTL_DIR="rtl"
# RTL files in compile order, read from rtl/rtl.f (comments and +incdir skipped)
mapfile -t RTL_FILES < <(grep -vE '^\s*(//|\+incdir|$)' rtl/rtl.f)
# Tools that need absolute paths (SymbiYosys work dirs) get a space-free alias of the repo.
SCRATCH=""
if [[ "$ROOT" == *" "* ]]; then
  SCRATCH="${XDG_CACHE_HOME:-$HOME/.cache}/rs-ssec/$(printf '%s' "$ROOT" | cksum | cut -d' ' -f1)"
  mkdir -p "$SCRATCH" && ln -sfn "$ROOT" "$SCRATCH/src"
fi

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

# Run a tool and keep its output in a log file. VERBOSE=1 (default) also shows the
# output live in the terminal; VERBOSE=0 only writes the file.
#   logged <logfile> <command...>       overwrite the log
#   logged -a <logfile> <command...>    append to it
VERBOSE="${VERBOSE:-1}"
logged() {
  local mode=""; [ "$1" = "-a" ] && { mode="-a"; shift; }
  local log="$1"; shift
  if [ "$VERBOSE" = 1 ]; then
    "$@" 2>&1 | tee $mode "$log" | sed 's/^/    | /'; return "${PIPESTATUS[0]}"
  elif [ -n "$mode" ]; then "$@" >> "$log" 2>&1
  else "$@" > "$log" 2>&1; fi
}
# yosys: -q keeps its banner/progress off the terminal when not verbose (the -l log is always full)
YQ=""; [ "$VERBOSE" = 1 ] || YQ="-q"

# append a markdown fragment to the GitHub Actions job summary when running in CI
summary() { if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then cat >> "$GITHUB_STEP_SUMMARY"; else cat > /dev/null; fi; }
