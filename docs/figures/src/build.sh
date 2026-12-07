#!/usr/bin/env bash
# Rebuild figures from TikZ sources.
# usage: docs/figures/src/build.sh [name ...]      (default: all fig*.tex)
# needs: pdflatex (TeX Live with tikz, circuitikz, pgfplots, tikz-timing), pdftocairo, pdftoppm
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
out="$(cd "$here/.." && pwd)"
cd "$here"
names=("$@"); [ ${#names[@]} -eq 0 ] && names=($(ls fig*.tex | sed 's/\.tex$//'))
for n in "${names[@]}"; do
  pdflatex -interaction=nonstopmode -halt-on-error "$n.tex" > "$n.log" 2>&1 || { echo "FAIL $n (see $n.log)"; exit 1; }
  cp "$n.pdf" "$out/$n.pdf"
  pdftocairo -svg "$out/$n.pdf" "$out/$n.svg"
  pdftoppm -png -r 600 -singlefile "$out/$n.pdf" "$out/$n"
  rm -f "$n.aux" "$n.log" "$n.pdf"
  echo "ok $n"
done
