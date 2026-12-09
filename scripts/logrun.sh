#!/usr/bin/env bash
# Run one task, show everything it prints live in the terminal, and keep a log of it.
#
#   scripts/logrun.sh <name> -- <command...>    run + log (used by every `make` target)
#   scripts/logrun.sh --summary                 table of every task in the current run
#
# Logs go to logs/<RUN_ID>/ (git-ignored; uploaded as a CI artifact instead):
#   <name>.log      full terminal output of the task (colour codes stripped), with a header
#                   (command, branch, commit, start time) and a footer (exit code, duration)
#   <name>/...      copies of the tool logs the task wrote under build/ and verif/cocotb/
#                   (per-testbench sim logs, yosys.log, sby logs, cocotb results xml, ...)
#   index.tsv       one line per task: name, PASS/FAIL, exit code, seconds, log file
# logs/latest points at the newest run. One `make` invocation = one RUN_ID (set in the
# Makefile), so `make oss` collects lint, sims, synth, equiv and formal in one folder.
# NO_LOG=1 runs the command without logging.
set -uo pipefail
cd "$(dirname "$0")/.."
LOG_ROOT="${LOG_ROOT:-logs}"
RUN_ID="${RUN_ID:-$(date +%Y%m%d-%H%M%S)}"
dir="$LOG_ROOT/$RUN_ID"

summary() {
  [ -f "$dir/index.tsv" ] || { echo "no tasks logged in $dir"; return 0; }
  echo
  echo "================ run $RUN_ID  ($dir) ================"
  awk -F'\t' '{ printf "  %-4s  %-22s %6ss   %s\n", $2, $1, $4, $5 }' "$dir/index.tsv"
  echo "======================================================"
}

if [ "${1:-}" = "--summary" ]; then summary; exit 0; fi

name="${1:?usage: logrun.sh <name> -- <command...>}"; shift
[ "${1:-}" = "--" ] && shift
[ $# -gt 0 ] || { echo "logrun.sh: no command"; exit 2; }
if [ "${NO_LOG:-0}" = 1 ]; then exec "$@"; fi

mkdir -p "$dir"
log="$dir/$name.log"
marker="$dir/.start_$name"; touch "$marker"
t0=$(date +%s)
{
  echo "### task    : $name"
  echo "### command : $*"
  echo "### branch  : $(git rev-parse --abbrev-ref HEAD 2>/dev/null) @ $(git rev-parse --short HEAD 2>/dev/null)$(git diff --quiet 2>/dev/null || echo ' (uncommitted changes)')"
  echo "### started : $(date '+%Y-%m-%d %H:%M:%S %Z')   host: $(hostname)"
  echo "### log     : $log"
  echo
} | tee "$log"

# live output + log; line-buffered so long tools (sby, yosys) stream instead of arriving in bursts
if command -v stdbuf >/dev/null 2>&1; then buf=(stdbuf -oL -eL); else buf=(); fi
"${buf[@]}" "$@" 2>&1 | tee -a "$log"
rc=${PIPESTATUS[0]}
dt=$(( $(date +%s) - t0 ))
st=PASS; [ "$rc" -ne 0 ] && st=FAIL

# copy the per-tool logs this task produced
find build verif/cocotb -newer "$marker" -type f \
     \( -name '*.log' -o -name 'results*.xml' -o -name 'summary.md' -o -name 'logfile.txt' -o -name 'stat*.txt' -o -name 'ltp.txt' \) \
     -not -path '*/sim_build/*' 2>/dev/null |
while read -r f; do mkdir -p "$dir/$name/$(dirname "$f")"; cp "$f" "$dir/$name/$f"; done
rm -f "$marker"

{
  echo
  echo "### finished: $(date '+%Y-%m-%d %H:%M:%S %Z')   exit code $rc   ($st, ${dt}s)"
  [ -d "$dir/$name" ] && echo "### tool logs: $dir/$name/"
} | tee -a "$log"
sed -i 's/\x1b\[[0-9;]*[A-Za-z]//g' "$log"          # keep the file readable (no colour codes)

printf '%s\t%s\t%s\t%s\t%s\n' "$name" "$st" "$rc" "$dt" "$log" >> "$dir/index.tsv"
ln -sfn "$RUN_ID" "$LOG_ROOT/latest" 2>/dev/null || true
if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
  echo "- **$name**: $st (${dt}s), full log in the \`logs\` artifact: \`$log\`" >> "$GITHUB_STEP_SUMMARY"
fi
exit "$rc"
