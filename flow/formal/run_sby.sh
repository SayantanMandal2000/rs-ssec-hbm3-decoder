#!/usr/bin/env bash
# Run the SymbiYosys tasks of flow/formal/rs_ssec_ft.sby.
#   flow/formal/run_sby.sh                 all tasks
#   flow/formal/run_sby.sh protocol data   selected tasks
# Work directories: build/formal/rs_ssec_ft_<task>/  (counterexample traces: engine_0/trace*.vcd)
source "$(dirname "$0")/../common.sh"
need sby yosys yices-smt2
out="$BUILD/formal"; mkdir -p "$out"
cp "$ROOT/flow/formal/rs_ssec_ft.sby" "$out/"
# keep the relative [files] paths valid from build/formal
sed -i "s#^\.\./\.\./#$ROOT/#" "$out/rs_ssec_ft.sby"
cd "$out"
tasks=("$@"); [ ${#tasks[@]} -eq 0 ] && tasks=(protocol protocol_ref protocol_19 data cover)
fail=0; rows=""
for t in "${tasks[@]}"; do
  t0=$(date +%s)
  if sby -f rs_ssec_ft.sby "$t" > "sby_$t.log" 2>&1; then
    st=PASS; c_ok "$t ($(( $(date +%s) - t0 ))s)"
  else
    st=FAIL; fail=1; c_fail "$t (see $out/sby_$t.log)"; grep -E "Assert failed|failed assertion|trace|ERROR|summary" "sby_$t.log" | head -15
  fi
  rows+="| \`$t\` | $st | $(( $(date +%s) - t0 ))s |\n"
done
printf "### Formal (SymbiYosys)\n\n| Task | Result | Time |\n|---|---|---:|\n$rows\n" | summary
exit $fail
