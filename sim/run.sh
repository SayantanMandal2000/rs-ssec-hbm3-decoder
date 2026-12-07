#!/usr/bin/env bash
# Run the regression with Icarus Verilog (default) or Vivado xsim.
#   sim/run.sh                    all testbenches, iverilog
#   sim/run.sh -t xsim            all testbenches, Vivado xsim (xvlog/xelab/xsim on PATH)
#   sim/run.sh -t xsim --sva      xsim with the SVA checkers bound (verif/sva)
#   sim/run.sh tb_rs_ssec_decoder_ft   one testbench
# Logs: build/sim/<simulator>/<tb>.log. Exit code 0 only if every testbench passes.
set -uo pipefail
cd "$(dirname "$0")/.."
tool=iverilog
sva=0
while [[ "${1:-}" == -* ]]; do
  case $1 in
    -t) tool=$2; shift 2 ;;
    --sva) sva=1; shift ;;
    *) echo "unknown option $1"; exit 2 ;;
  esac
done
[[ $sva == 1 && $tool != xsim ]] && { echo "--sva needs -t xsim (Icarus has no concurrent SVA)"; exit 2; }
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
      iverilog -g2005 -Wall -I rtl -s "$tb" -o "$out/$tb.vvp" $rtl "verif/tb/$tb.v" > "$log" 2>&1 &&
      vvp -n "$out/$tb.vvp" $plus >> "$log" 2>&1 ;;
    xsim)
      ( cd "$out" &&
        xvlog -i ../../../rtl $(for f in $rtl; do echo ../../../$f; done) ../../../verif/tb/$tb.v &&
        if [[ $sva == 1 ]]; then xvlog -sv -i ../../../rtl ../../../verif/sva/*.sv && tops="$tb rs_ssec_sva_bind"; else tops=$tb; fi &&
        xelab -debug typical -s "${tb}_snap" $tops &&
        xsim "${tb}_snap" -R $(for p in $plus; do echo -testplusarg "${p#+}" | sed 's#=verif/tb/#=../../../verif/tb/#'; done)
      ) > "$log" 2>&1 ;;
    *) echo "unknown tool $tool"; exit 2 ;;
  esac
  if grep -qF "$pattern" "$log" && ! grep -qE "Assertion .* failed|ASSERTION FAILED|Error:" "$log"; then echo "PASS  $tb"; else echo "FAIL  $tb   (see $log)"; fail=$((fail+1)); fi
done < sim/regress.list
echo "$((n-fail))/$n testbenches passed ($tool)"
exit $fail
