#!/usr/bin/env bash
# Run the SymbiYosys tasks of flow/formal/rs_ssec_ft.sby.
#   flow/formal/run_sby.sh                 all tasks
#   flow/formal/run_sby.sh protocol data   selected tasks
# Work directories: build/formal/rs_ssec_ft_<task>/  (counterexample traces: engine_0/trace*.vcd)
source "$(dirname "$0")/../common.sh"
need sby yosys yices-smt2
mkdir -p "$BUILD/formal"; logs="$(cd "$BUILD/formal" && pwd)"
# SBY needs a work dir and source paths without spaces: use the alias from common.sh if needed
if [ -n "$SCRATCH" ]; then out="$SCRATCH/formal"; src="$SCRATCH/src"; else out="$logs"; src="$ROOT"; fi
mkdir -p "$out"
cp flow/formal/rs_ssec_ft.sby "$out/"
# point the [files] paths (written relative to build/formal) at the repo
sed -i "s#^\.\./\.\./#$src/#" "$out/rs_ssec_ft.sby"
[ -n "$SCRATCH" ] && c_info "repo path has spaces; SBY work dirs in $out (logs copied to $logs)"
cd "$out"
tasks=("$@"); [ ${#tasks[@]} -eq 0 ] && tasks=(protocol protocol_ref protocol_19 data cover)
fail=0; rows=""
for t in "${tasks[@]}"; do
  t0=$(date +%s)
  c_info "sby task $t"
  if logged "sby_$t.log" sby -f rs_ssec_ft.sby "$t"; then
    st=PASS; c_ok "$t ($(( $(date +%s) - t0 ))s)"
  else
    st=FAIL; fail=1; c_fail "$t (see $out/sby_$t.log)"; grep -E "Assert failed|failed assertion|trace|ERROR|summary" "sby_$t.log" | head -15
  fi
  rows+="| \`$t\` | $st | $(( $(date +%s) - t0 ))s |\n"
done
[ "$out" != "$logs" ] && cp sby_*.log "$logs/"
printf "### Formal (SymbiYosys)\n\n| Task | Result | Time |\n|---|---|---:|\n$rows\n" | summary
exit $fail
