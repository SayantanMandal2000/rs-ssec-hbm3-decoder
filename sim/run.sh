#!/usr/bin/env bash
# RTL regression over sim/regress.list with an open-source or Vivado simulator.
#
#   sim/run.sh                         all testbenches, Icarus Verilog
#   sim/run.sh -t verilator            all testbenches, Verilator (--binary --timing)
#   sim/run.sh -t xsim [--sva]         Vivado xsim, optionally with the SVA checkers bound
#   sim/run.sh --waves -t verilator tb_rs_ssec_decoder_ft   one testbench + FST waveform
#
# Logs and waveforms: build/sim/<tool>/<tb>.{log,fst}. Exit code = number of failing testbenches.
set -uo pipefail
cd "$(dirname "$0")/.."
tool=iverilog; sva=0; waves=0
while [[ "${1:-}" == -* ]]; do
  case $1 in
    -t) tool=$2; shift 2 ;;
    --sva) sva=1; shift ;;
    --waves) waves=1; shift ;;
    -h|--help) sed -n '2,10p' "$0"; exit 0 ;;
    *) echo "unknown option $1"; exit 2 ;;
  esac
done
[[ $sva == 1 && $tool != xsim ]] && { echo "--sva needs -t xsim (concurrent SVA); open-source property checks: make formal"; exit 2; }
only="${1:-}"
out=build/sim/$tool; mkdir -p "$out"
rtl=$(grep -vE '^\s*(//|\+incdir|$)' rtl/rtl.f | xargs)
fail=0; n=0; rows=""
while read -r tb rest; do
  [[ -z "$tb" || "$tb" == \#* ]] && continue
  [[ -n "$only" && "$tb" != "$only" ]] && continue
  pattern=$(echo "$rest" | sed -E 's/[[:space:]]+\+.*$//; s/[[:space:]]+$//')
  plus=$(echo "$rest" | grep -oE '\+[A-Za-z_]+=[^ ]+' || true)
  log=$out/$tb.log; n=$((n+1)); t0=$(date +%s)
  top=$tb; extra=""; wplus=""
  if [[ $waves == 1 ]]; then top=tb_waves; extra="verif/tb/tb_waves.v"; wplus="+dumpfile=$out/$tb.fst"; fi
  case $tool in
    iverilog)
      iverilog -g2005 -Wall -I rtl -DTBTOP="$tb" -s "$top" -o "$out/$tb.vvp" $rtl "verif/tb/$tb.v" $extra > "$log" 2>&1 &&
      vvp -n "$out/$tb.vvp" $([[ $waves == 1 ]] && echo -fst) $plus $wplus >> "$log" 2>&1 ;;
    verilator)
      verilator --binary --timing -j 0 -Wno-fatal -Wno-lint -Wno-style -O2 \
        $([[ $waves == 1 ]] && echo --trace-fst) -Irtl -DTBTOP="$tb" --top-module "$top" \
        -Mdir "$out/$tb.obj" -o "$tb" $rtl "verif/tb/$tb.v" $extra > "$log" 2>&1 &&
      "$out/$tb.obj/$tb" $plus $wplus >> "$log" 2>&1 ;;
    xsim)
      ( cd "$out" &&
        xvlog -i ../../../rtl $(for f in $rtl; do echo ../../../$f; done) ../../../verif/tb/$tb.v &&
        if [[ $sva == 1 ]]; then xvlog -sv -i ../../../rtl ../../../verif/sva/*.sv && tops="$tb rs_ssec_sva_bind"; else tops=$tb; fi &&
        xelab -debug typical -s "${tb}_snap" $tops &&
        xsim "${tb}_snap" -R $(for p in $plus; do echo -testplusarg "${p#+}" | sed 's#=verif/tb/#=../../../verif/tb/#'; done)
      ) > "$log" 2>&1 ;;
    *) echo "unknown tool $tool (iverilog | verilator | xsim)"; exit 2 ;;
  esac
  dt=$(( $(date +%s) - t0 ))
  if grep -qF "$pattern" "$log" && ! grep -qE "Assertion .* failed|ASSERTION FAILED|^%Error|Error:" "$log"; then
    echo "PASS  $tb  (${dt}s)"; rows+="| \`$tb\` | pass | ${dt}s |\n"
  else
    echo "FAIL  $tb  (see $log)"; tail -5 "$log"; fail=$((fail+1)); rows+="| \`$tb\` | **FAIL** | ${dt}s |\n"
  fi
  [[ $waves == 1 && -f $out/$tb.fst ]] && echo "      waveform: $out/$tb.fst  (gtkwave $out/$tb.fst)"
done < sim/regress.list
echo "$((n-fail))/$n testbenches passed ($tool)"
if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
  printf "### RTL regression (%s): %d/%d passed\n\n| Testbench | Result | Time |\n|---|---|---:|\n$rows\n" "$tool" $((n-fail)) "$n" >> "$GITHUB_STEP_SUMMARY"
fi
exit $fail
