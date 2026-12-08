#!/usr/bin/env bash
# Formal equivalence of Mod 1 with Yosys (SAT proof over ALL inputs, not simulation).
#   flow/equiv/run_equiv.sh            all checks
#   CHECKS="bank17 evg17" flow/equiv/run_equiv.sh
#
#   bank17 / bank19   generated CSE bank == independent multipliers          (2^16 inputs)
#   evg17  / evg19    rs_ssec_err_vec_gen USE_CSE=1 == USE_CSE=0             (2^32 inputs)
#   dec               rs_ssec_decoder USE_CSE=1 == USE_CSE=0                 (2^304 inputs)
source "$(dirname "$0")/../common.sh"
need yosys
out="$BUILD/equiv"; mkdir -p "$out"
CHECKS="${CHECKS:-bank17 bank19 evg17 evg19 dec}"
declare -A TOP=( [bank17]="miter_cse_bank -chparam NPOS 17" [bank19]="miter_cse_bank -chparam NPOS 19"
                 [evg17]="miter_err_vec_gen -chparam NPOS 17" [evg19]="miter_err_vec_gen -chparam NPOS 19"
                 [dec]="miter_decoder" )
fail=0; rows=""
for c in $CHECKS; do
  read -r top chp <<<"${TOP[$c]}"
  cat > "$out/$c.ys" <<YS
read_verilog -I$RTL_DIR ${RTL_FILES[*]} $ROOT/flow/equiv/equiv_miters.v
hierarchy -check -top $top $chp
proc
flatten
opt -full
sat -verify -prove ok 1 -timeout ${SAT_TIMEOUT:-600} -show-ports
YS
  t0=$(date +%s)
  if yosys -q -l "$out/$c.log" -s "$out/$c.ys" > /dev/null 2>&1 && grep -q "SUCCESS" "$out/$c.log"; then
    c_ok "$c: equivalent ($(( $(date +%s) - t0 ))s)"; rows+="| \`$c\` | proven equivalent | $(( $(date +%s) - t0 ))s |\n"
  else
    c_fail "$c (see $out/$c.log)"; grep -E "FAIL|ERROR|Timeout|counter" "$out/$c.log" | head -10
    fail=1; rows+="| \`$c\` | **not proven** | $(( $(date +%s) - t0 ))s |\n"
  fi
done
printf "### Formal equivalence (Yosys SAT)\n\n| Check | Result | Time |\n|---|---|---:|\n$rows\n" | summary
exit $fail
