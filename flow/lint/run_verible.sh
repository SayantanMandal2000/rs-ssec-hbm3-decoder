#!/usr/bin/env bash
# Verible style/structure lint of hand-written RTL and verification code.
source "$(dirname "$0")/../common.sh"
need verible-verilog-lint
files=()
for f in "$ROOT"/rtl/*.v "$ROOT"/verif/sva/*.sv "$ROOT"/verif/formal/*.sv; do
  case "$f" in *gf16_cmul_bank_cse_p*) continue ;; esac     # generated
  [ -f "$f" ] && files+=("$f")
done
log="$BUILD/lint/verible.log"; mkdir -p "$(dirname "$log")"
c_info "verible-verilog-lint on ${#files[@]} files"
if logged "$log" verible-verilog-lint --rules_config="$ROOT/flow/lint/verible.rules" "${files[@]}"; then
  c_ok "verible: ${#files[@]} files clean"; echo "### Verible lint: ${#files[@]} files clean" | summary
else
  n=$(wc -l < "$log"); c_fail "verible: $n findings (see $log)"; head -40 "$log"
  { echo "### Verible lint: $n findings"; echo '```'; head -60 "$log"; echo '```'; } | summary
  exit 1
fi
