#!/usr/bin/env bash
# Formal equivalence of Mod 1: a proof over ALL inputs, not simulation.
#   flow/equiv/run_equiv.sh                       all checks, ABC engine
#   CHECKS="bank19 evg19" flow/equiv/run_equiv.sh
#   ENGINE=abc|sat flow/equiv/run_equiv.sh        one engine only (default auto: ABC, and
#                                                 Yosys SAT as a fallback if ABC errors or gives up)
#
#   bank17 / bank19   generated CSE bank == independent multipliers          (2^16 inputs)
#   evg17  / evg19    rs_ssec_err_vec_gen USE_CSE=1 == USE_CSE=0             (2^32 inputs)
#   dec               rs_ssec_decoder USE_CSE=1 == USE_CSE=0                 (2^304 inputs)
#
# Each miter (flow/equiv/equiv_miters.v) has one output, "mismatch", that is 1 for an
# input where the two implementations differ. The proof shows it is 0 for every input.
#
# ENGINE=abc (default): Yosys flattens the miter to an and-inverter graph (AIGER) and
#   ABC's iprove proves the output is constant 0. iprove first merges internal nodes that are provably equal in
#   both halves (SAT sweeping / fraiging), so the two XOR networks collapse onto each other
#   and the final SAT calls are small. This is the standard combinational equivalence
#   method (the same idea as commercial LEC tools) and finishes evg19 in minutes.
# ENGINE=sat: Yosys "sat -prove mismatch 0" on the whole cone in one SAT call. Simple, but
#   XOR-heavy cones are hard for plain SAT, so evg19 can time out.
source "$(dirname "$0")/../common.sh"
ENGINE="${ENGINE:-auto}"
need yosys
if [ "$ENGINE" != sat ] && ! command -v yosys-abc >/dev/null 2>&1; then
  [ "$ENGINE" = abc ] && need yosys-abc
  c_info "yosys-abc not found: using Yosys SAT"; ENGINE=sat
fi
out="$BUILD/equiv"; mkdir -p "$out"
CHECKS="${CHECKS:-bank17 bank19 evg17 evg19 dec}"
declare -A TOP=( [bank17]="miter_cse_bank -chparam NPOS 17" [bank19]="miter_cse_bank -chparam NPOS 19"
                 [evg17]="miter_err_vec_gen -chparam NPOS 17" [evg19]="miter_err_vec_gen -chparam NPOS 19"
                 [dec]="miter_decoder" )
# time limit per check (s); TIMEOUT=<s> overrides all of them
declare -A LIMIT=( [bank17]=600 [bank19]=600 [evg17]=1200 [evg19]=3600 [dec]=1200 )
pipe() { if [ "$VERBOSE" = 1 ]; then sed 's/^/    | /'; else cat > /dev/null; fi; }

# classify a finished attempt from its log: pass | mismatch | inconclusive | error
verdict() {  # verdict <log> <engine> <seconds> <limit>
  if   [ "$2" = abc ] && grep -qE "UNSATISFIABLE|Networks are equivalent" "$1"; then echo pass
  elif [ "$2" = sat ] && grep -q "SUCCESS" "$1"; then echo pass
  elif grep -qE "NOT EQUIVALENT|(^|[^N])SATISFIABLE|FAIL|[Cc]ounter.?example" "$1"; then echo mismatch
  elif [ "$3" -ge "$4" ] || grep -qiE "time ?out|UNDECIDED" "$1"; then echo inconclusive
  else echo error; fi
}

prove_abc() {  # prove_abc <check> <front-end script> <limit> <log>
  printf '%s\ntechmap\nopt -fast\naigmap\nopt_clean\nwrite_aiger %s\n' "$2" "$out/$1.aig" > "$out/$1_abc.ys"
  c_info "$1: ABC iprove (limit $3s)"
  if yosys $YQ -l "$4.yosys" -s "$out/$1_abc.ys" 2>&1 | pipe; then
    cat "$4.yosys" >> "$4" 2>/dev/null || true
    # iprove on a miter: UNSATISFIABLE = mismatch can never be 1 (equivalent);
    # SATISFIABLE = counterexample; UNDECIDED = gave up
    timeout "$3" yosys-abc -c "read_aiger $out/$1.aig; strash; print_stats; iprove -v" 2>&1 | tee -a "$4" | pipe || true
  else
    cat "$4.yosys" >> "$4" 2>/dev/null || true
  fi
  rm -f "$4.yosys"
}

prove_sat() {  # prove_sat <check> <front-end script> <limit> <log>
  printf '%s\nsat -verify -prove mismatch 0 -timeout %s -show-ports\n' "$2" "$3" > "$out/$1_sat.ys"
  c_info "$1: Yosys sat -prove (limit $3s)"
  yosys $YQ -l "$4.yosys" -s "$out/$1_sat.ys" 2>&1 | pipe || true
  cat "$4.yosys" >> "$4" 2>/dev/null || true; rm -f "$4.yosys"
}

fail=0; rows=""
for c in $CHECKS; do
  read -r top chp <<<"${TOP[$c]}"
  lim="${TIMEOUT:-${SAT_TIMEOUT:-${LIMIT[$c]}}}"
  log="$out/$c.log"; : > "$log"; t0=$(date +%s)
  front="read_verilog -I$RTL_DIR ${RTL_FILES[*]} flow/equiv/equiv_miters.v
hierarchy -check -top $top $chp
proc
flatten
opt -full"
  used=""
  for eng in $( [ "$ENGINE" = auto ] && echo "abc sat" || echo "$ENGINE" ); do
    ta=$(date +%s); echo "===== engine: $eng =====" >> "$log"
    prove_$eng "$c" "$front" "$lim" "$log"
    elog="$out/$c.$eng.log"; sed -n "/===== engine: $eng =====/,\$p" "$log" > "$elog"
    res=$(verdict "$elog" "$eng" $(( $(date +%s) - ta )) "$lim"); used="$eng"
    # fall back to the next engine only if this one errored or gave up (never on a mismatch)
    [ "$res" = pass ] || [ "$res" = mismatch ] && break
    [ "$ENGINE" = auto ] && [ "$eng" = abc ] && c_info "$c: ABC result '$res', trying Yosys SAT"
  done
  dt=$(( $(date +%s) - t0 ))
  case $res in
    pass)         c_ok "$c: equivalent (${dt}s, $used)"; rows+="| \`$c\` | proven equivalent | $used | ${dt}s |\n"; continue ;;
    mismatch)     why="MISMATCH: counterexample in log" ;;
    inconclusive) why="inconclusive: limit ${lim}s reached (not a mismatch; retry with TIMEOUT=7200)" ;;
    *)            why="error (see log)" ;;
  esac
  c_fail "$c: $why (see $log)"; grep -E "ERROR|NOT EQUIVALENT|SATISFIABLE|UNDECIDED|FAIL" "$log" | head -10
  fail=1; rows+="| \`$c\` | **not proven**: $why | $used | ${dt}s |\n"
done
printf "### Formal equivalence of Mod 1\n\n| Check | Result | Engine | Time |\n|---|---|---|---:|\n$rows\n" | summary
exit $fail
