#!/usr/bin/env python3
"""Make publication figures from experiments/results/*/summary.json.

python3 experiments/plot.py        -> docs/figures/experiments/*.svg, *.png (300 dpi)
"""

from __future__ import annotations

import json
from pathlib import Path

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402
import numpy as np  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]
RES = ROOT / "experiments" / "results"
OUT = ROOT / "docs" / "figures" / "experiments"
OUT.mkdir(parents=True, exist_ok=True)

plt.rcParams.update(
    {
        "font.family": "serif",
        "font.serif": ["Times New Roman", "Nimbus Roman", "DejaVu Serif"],
        "font.size": 8,
        "axes.labelsize": 8,
        "axes.titlesize": 8.5,
        "legend.fontsize": 7,
        "xtick.labelsize": 7,
        "ytick.labelsize": 7,
        "axes.linewidth": 0.6,
        "axes.spines.top": False,
        "axes.spines.right": False,
        "svg.fonttype": "none",
        "svg.hashsalt": "rs-ssec",
    }
)
COL = {"correct": "#9AA3AF", "recovered": "#1E8449", "DUE": "#E0A43A", "SDC": "#C0392B"}
BLUE, GREY = "#0E35B2", "#9AA3AF"


def load(i):
    return json.loads((RES / i / "summary.json").read_text())


def save(fig, name):
    for ext, kw in (("svg", {}), ("png", {"dpi": 300})):
        fig.savefig(OUT / f"{name}.{ext}", bbox_inches="tight", metadata={"Date": None} if ext == "svg" else None, **kw)
    plt.close(fig)
    print("wrote", OUT.relative_to(ROOT) / name)


def outcomes_figure(summary, name, title):
    rows = summary["results"]
    labels, data = [], []
    for e in rows:
        for d in ("reference", "proposed"):
            labels.append(f"{e['fault_model']['name']}\n{'REF' if d == 'reference' else 'Proposed'}")
            data.append([100 * e["decoders"][d][o]["p"] for o in ("correct", "recovered", "DUE", "SDC")])
    data = np.array(data)
    fig, ax = plt.subplots(figsize=(3.5, 0.24 * len(labels) + 0.7))
    y = np.arange(len(labels))[::-1]
    left = np.zeros(len(labels))
    for j, o in enumerate(("correct", "recovered", "DUE", "SDC")):
        ax.barh(y, data[:, j], left=left, color=COL[o], height=0.72, label=o, edgecolor="white", linewidth=0.3)
        left += data[:, j]
    for yi, row in zip(y, data):
        if row[3] >= 0.5:
            ax.text(101, yi, f"SDC {row[3]:.1f} %", va="center", fontsize=6.5, color=COL["SDC"])
    ax.set_yticks(y, labels)
    ax.set_xlim(0, 100)
    ax.set_xlabel("Words (%)")
    ax.set_title(title)
    ax.legend(
        ncol=4,
        loc="lower center",
        bbox_to_anchor=(0.45, 1.06 + 0.4 / len(labels)),
        frameon=False,
        handlelength=1,
        columnspacing=0.8,
    )
    save(fig, name)


def miscorrection_figure(s):
    rows = s["results"]
    fig, ax = plt.subplots(figsize=(3.5, 2.3))
    groups = sorted({(e["code"], e["npos"]) for e in rows}, key=lambda g: (g[0], g[1]))
    marks = {2: "o", 3: "s", 4: "^"}
    for gi, g in enumerate(groups):
        for e in rows:
            if (e["code"], e["npos"]) != g:
                continue
            x = gi + (e["weight"] - 3) * 0.18
            p, (lo, hi) = e["miscorrection"]["p"], e["miscorrection"]["ci95"]
            ax.errorbar(
                x,
                p * 1e4,
                yerr=[[(p - lo) * 1e4], [(hi - p) * 1e4]],
                fmt=marks[e["weight"]],
                ms=3.5,
                color=BLUE,
                mfc="white" if e["weight"] > 2 else BLUE,
                capsize=2,
                lw=0.8,
                label=f"measured, weight {e['weight']}" if gi == 0 else None,
            )
            ax.plot(
                [x - 0.08, x + 0.08],
                [e["theory"] * 1e4] * 2,
                color="#C0392B",
                lw=1.2,
                label="theory" if (gi == 0 and e["weight"] == 2) else None,
            )
    ax.set_xticks(range(len(groups)), [f"{c}\nNPOS={n}" for c, n in groups])
    ax.set_ylabel(r"$P$(miscorrection) $\times 10^{4}$")
    ax.set_ylim(1.8, 4.6)
    ax.legend(frameon=False, ncol=4, loc="upper center", bbox_to_anchor=(0.5, -0.28), handlelength=1.2, columnspacing=0.8)
    ax.set_title(f"E4: undetectable miscorrection ({s['samples'] / 1e6:.0f}M patterns/point, 95 % CI)", pad=8)
    save(fig, "e4_miscorrection")


def npos_figure(s):
    r = s["results"]
    fig, ax = plt.subplots(figsize=(2.6, 1.9))
    x = [e["xor2_shared"] for e in r]
    y = [100 * e["parity_errors_corrected"]["p"] for e in r]
    ax.plot(x, y, "-o", color=BLUE, ms=4)
    for e, xi, yi in zip(r, x, y):
        ax.annotate(
            f"NPOS={e['npos']}\n{xi} XOR2",
            (xi, yi),
            textcoords="offset points",
            xytext=(-44, -4) if yi > 50 else (6, -2),
            fontsize=6.5,
        )
    ax.set_xlabel("Shared CSE network (XOR2)")
    ax.set_ylabel("Parity-symbol errors corrected (%)")
    ax.set_xlim(150, 205)
    ax.set_ylim(-8, 112)
    ax.set_title("E5: cost of a 19-way search")
    save(fig, "e5_npos_tradeoff")


if __name__ == "__main__":
    outcomes_figure(load("E2"), "e2_syndrome_campaign", "E2: faults at the RTL injection point (50k words each)")
    outcomes_figure(load("E3"), "e3_fault_sites", "E3: single-bit upsets per state register (20k words each)")
    miscorrection_figure(load("E4"))
    npos_figure(load("E5"))
