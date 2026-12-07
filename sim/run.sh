#!/usr/bin/env bash
# Run the regression with Icarus Verilog (default) or Vivado xsim.
#   sim/run.sh                    all testbenches, iverilog
#   sim/run.sh -t xsim            all testbenches, Vivado xsim (xvlog/xelab/xsim on PATH)
#   sim/run.sh tb_rs_ssec_decoder_ft   one testbench
# Logs: build/sim/<simulator>/<tb>.log. Exit code 0 only if every testbench passes.
set -uo pipefail
cd "$(dirname "$0")/.."
tool=iverilog
if [ "${1:-}" = "-t" ]; then tool=$2; shift 2; fi
only="${1:-}"
out=build/sim/$tool; mkdir -p "$out"
rtl=$(grep -v '^\s*//' rtl/rtl.f | grep -v '^+incdir' | xargs)
fail=0; n=0
while read -r tb rest; do
  [[ -z "$tb" || "$tb" == \#* ]] && continue
  [[ -n "$only" && "$tb" != "$only" ]] && continue
  pattern=$(echo "$rest" | sed -E 's/[[:space:]]+\+.*$//; s/[[:space:]]+$//')
  plus=$(echo "$rest" | grep -oE '\+[A-Za-z_]+=[^ ]+' || true)
  log=$out/$tb.log; n=$((n+1))
  case $tool in
    iverilog)
      iverilog -g2005 -Wall -I rtl -s "$tb" -o "$out/$tb.vvp" $rtl "tb/$tb.v" > "$log" 2>&1 &&
      vvp -n "$out/$tb.vvp" $plus >> "$log" 2>&1 ;;
    xsim)
      ( cd "$out" &&
        xvlog -i ../../../rtl $(for f in $rtl; do echo ../../../$f; done) ../../../tb/$tb.v &&
        xelab -debug typical -s "${tb}_snap" "$tb" &&
        xsim "${tb}_snap" -R $(for p in $plus; do echo -testplusarg "${p#+}" | sed 's#=tb/#=../../../tb/#'; done)
      ) > "$log" 2>&1 ;;
    *) echo "unknown tool $tool"; exit 2 ;;
  esac
  if grep -qF "$pattern" "$log"; then echo "PASS  $tb"; else echo "FAIL  $tb   (see $log)"; fail=$((fail+1)); fi
done < sim/regress.list
echo "$((n-fail))/$n testbenches passed ($tool)"
exit $fail
