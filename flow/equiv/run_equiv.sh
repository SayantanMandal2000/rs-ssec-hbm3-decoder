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
# SAT time limit per check (s). evg19 is the hardest (19 searched positions over 2^32
# syndromes); it needs ~10-20 min on a laptop, so it gets a longer default.
# SAT_TIMEOUT=<s> overrides all of them.
declare -A LIMIT=( [bank17]=600 [bank19]=600 [evg17]=1200 [evg19]=3600 [dec]=1200 )
fail=0; rows=""
for c in $CHECKS; do
  read -r top chp <<<"${TOP[$c]}"
  cat > "$out/$c.ys" <<YS
read_verilog -I$RTL_DIR ${RTL_FILES[*]} flow/equiv/equiv_miters.v
hierarchy -check -top $top $chp
proc
flatten
opt -full
sat -verify -prove ok 1 -timeout ${SAT_TIMEOUT:-${LIMIT[$c]}} -show-ports
YS
  t0=$(date +%s)
  c_info "$c: yosys sat -prove (limit ${SAT_TIMEOUT:-${LIMIT[$c]}}s)"
  if yosys $YQ -l "$out/$c.log" -s "$out/$c.ys" 2>&1 | { if [ "$VERBOSE" = 1 ]; then sed 's/^/    | /'; else cat > /dev/null; fi; } &&
     grep -q "SUCCESS" "$out/$c.log"; then
    c_ok "$c: equivalent ($(( $(date +%s) - t0 ))s)"; rows+="| \`$c\` | proven equivalent | $(( $(date +%s) - t0 ))s |\n"
  else
    if grep -qi "time out\|timeout" "$out/$c.log"; then
      why="timed out after ${SAT_TIMEOUT:-${LIMIT[$c]}}s (inconclusive, NOT a mismatch; retry: SAT_TIMEOUT=7200 CHECKS=$c make equiv)"
    else
      why="counterexample or error"
    fi
    c_fail "$c: $why (see $out/$c.log)"; grep -E "FAIL|ERROR|counter" "$out/$c.log" | head -10
    fail=1; rows+="| \`$c\` | **not proven**: $why | $(( $(date +%s) - t0 ))s |\n"
  fi
done
printf "### Formal equivalence (Yosys SAT)\n\n| Check | Result | Time |\n|---|---|---:|\n$rows\n" | summary
exit $fail
