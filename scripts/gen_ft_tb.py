#!/usr/bin/env python3
"""
gen_ft_tb.py - test vectors + self-checking testbench for rs_ssec_decoder_ft.

A bit-accurate model of rs_ssec_decoder_ft (same FSM, same syndrome-register
fault-injection point, same check rule) gives the exact expected outputs of
  DUT : proposed decoder   (USE_CSE=1, ENABLE_CHECK=1, Mods 1-3)
  REF : original decoder   (USE_CSE=0, ENABLE_CHECK=0, paper core, no check)
for every vector, including the latency in clocks.

Usage:  python3 gen_ft_tb.py [--npos 17] [--seed 2026] [--random 500] > tb_rs_ssec_decoder_ft.v
"""
import argparse, os, random, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gen_vectors import make_field, encode, syndromes, pack

ap = argparse.ArgumentParser()
ap.add_argument("--npos", type=int, default=17)
ap.add_argument("--seed", type=int, default=2026)
ap.add_argument("--random", type=int, default=500)
ap.add_argument("--poly", type=lambda s: int(s, 0), default=0x1100B)
a = ap.parse_args()
N, K, NPOS = 19, 17, a.npos
xt, mul, inv, apow, prim = make_field(a.poly)
assert prim


# ------------------------------------------------------------------ model of rs_ssec_decoder_ft
def decode_ft(rx, inj_en, inj_pers, mask, check):
    sym = [(rx >> 16 * i) & 0xFFFF for i in range(N)]
    attempt, fault_seen = 0, False
    while True:
        s1, s2 = syndromes(sym, mul, apow)
        if inj_en and (attempt == 0 or inj_pers):
            s1 ^= mask >> 16
            s2 ^= mask & 0xFFFF
        l_raw = [mul(s1, apow(i)) == s2 for i in range(NPOS)]
        L = [l_raw[i] and s1 != 0 for i in range(NPOS)]
        cor = list(sym)
        for i in range(NPOS):
            if l_raw[i]:
                cor[i] ^= mul(s1, apow(65535 - i))
        syn_nz = (s1 | s2) != 0
        ne, ue = not syn_nz, syn_nz and not any(L)
        sp_zero = syndromes(cor, mul, apow) == (0, 0)
        consistent = True if not check else ((not sp_zero) if ue else sp_zero)
        if check and attempt == 0 and (not consistent or ue):
            fault_seen = not consistent
            attempt = 1
            continue
        final_ok = consistent and not ue
        pos = next((i for i in range(NPOS) if L[i]), 31)
        flags = dict(verified=final_ok, no_error=final_ok and ne, corrected=final_ok and not ne,
                     uncorrectable=consistent and ue, fault_detected=fault_seen or not consistent or (final_ok and attempt == 1),
                     recovered=final_ok and attempt == 1, recovery_fail=not consistent)
        lat = 8 if attempt else 4
        data = pack(cor[:K])
        return flags, pos, lat, data


ORDER = ["verified", "no_error", "corrected", "uncorrectable", "fault_detected", "recovered", "recovery_fail"]


def status_word(flags, pos, lat):
    v = 0
    for f in ORDER:
        v = (v << 1) | int(flags[f])
    return (v << 9) | (pos << 4) | lat


# ------------------------------------------------------------------ vectors
rnd = random.Random(a.seed)
vecs = []   # (rx, data, inj_en, inj_pers, mask, label)


def cw():
    d = [rnd.randrange(65536) for _ in range(K)]
    return encode(d, N, K, mul, inv, apow), pack(d)


def nz16():
    return rnd.randrange(1, 65536)


def mask32():
    return rnd.randrange(1, 1 << 32)


def add(label, err=(), inj=None):
    c, d = cw()
    rx = list(c)
    for p, e in err:
        rx[p] ^= e
    ie, ip, m = (0, 0, 0) if inj is None else inj
    vecs.append((pack(rx), d, ie, ip, m, label))


for _ in range(5):
    add("clean")
for p in range(K):
    for k in range(3):
        add(f"single data sym {p}", [(p, 0xFFFF if k == 0 else nz16())])
for p in (17, 18):
    for _ in range(4):
        add(f"single parity sym {p}", [(p, nz16())])
for _ in range(6):
    p1, p2 = rnd.sample(range(N), 2)
    add("double", [(p1, nz16()), (p2, nz16())])
for k in range(10):
    err = [] if k % 2 == 0 else [(rnd.randrange(K), nz16())]
    add("transient fault" + (" + data error" if err else ""), err, (1, 0, mask32()))
for _ in range(4):
    add("permanent fault", [], (1, 1, mask32()))
n_directed = len(vecs)
for _ in range(a.random):
    x = rnd.random()
    if x < 0.20:
        add("rnd clean")
    elif x < 0.60:
        add("rnd single data", [(rnd.randrange(K), nz16())])
    elif x < 0.70:
        add("rnd single parity", [(rnd.randrange(K, N), nz16())])
    elif x < 0.80:
        err = [] if rnd.random() < 0.5 else [(rnd.randrange(K), nz16())]
        add("rnd transient fault", err, (1, 0, mask32()))
    elif x < 0.90:
        add("rnd permanent fault", [], (1, 1, mask32()))
    else:
        p1, p2 = rnd.sample(range(N), 2)
        add("rnd double", [(p1, nz16()), (p2, nz16())])

# ------------------------------------------------------------------ expected results + statistics
rows, stats = [], {"dut": {}, "ref": {}}
cnt = dict(words=0, faults=0, recovered=0)
for rx, d, ie, ip, m, label in vecs:
    exp = {}
    for name, chk in (("dut", True), ("ref", False)):
        fl, pos, lat, data = decode_ft(rx, ie, ip, m, chk)
        exp[name] = (status_word(fl, pos, lat), data)
        ok = data == d
        cls = ("verified, correct" if fl["verified"] and ok else
               "verified, WRONG (silent)" if fl["verified"] else
               "flagged, data correct" if ok else "flagged, data wrong")
        stats[name][cls] = stats[name].get(cls, 0) + 1
        if name == "dut":
            cnt["words"] += 1
            cnt["faults"] += int(fl["fault_detected"])
            cnt["recovered"] += int(fl["recovered"])
    rows.append((rx, d, ie, ip, m, label, exp))

for name in ("dut", "ref"):
    print(f"// {name}: " + ", ".join(f"{k} {v}" for k, v in sorted(stats[name].items())), file=sys.stderr)
print(f"// expected DUT counters: {cnt}", file=sys.stderr)

# ------------------------------------------------------------------ testbench
NV = len(rows)
o = []
w = o.append
w("// " + "=" * 76)
w("// tb_rs_ssec_decoder_ft.v  --  GENERATED by gen_ft_tb.py, self-checking")
w(f"// {NV} vectors ({n_directed} directed + {a.random} random, seed {a.seed}), NPOS = {NPOS}, poly 0x{a.poly:05X}")
w("//   DUT : rs_ssec_decoder_ft, USE_CSE=1, ENABLE_CHECK=1  (proposed, Mods 1-3)")
w("//   REF : rs_ssec_decoder_ft, USE_CSE=0, ENABLE_CHECK=0  (original paper core, no check)")
w("// Both see the same word and the same injected syndrome-register fault.")
w("// Checks every output flag, error position, latency and data against a")
w("// bit-accurate model, then prints how many words each decoder delivered")
w("// correct / silently wrong / flagged.")
w("// " + "=" * 76)
w("`timescale 1ns/1ps")
w("module tb_rs_ssec_decoder_ft;")
w(f"    localparam N = {N}, K = {K}, NPOS = {NPOS}, NV = {NV};")
w("")
w("    reg clk = 1'b0;")
w("    always #5 clk = ~clk;")
w("    reg rst_n = 1'b0;")
w("    reg            in_valid = 1'b0;")
w("    reg [16*N-1:0] in_cw    = {16*N{1'b0}};")
w("    reg            inj_en = 1'b0, inj_persistent = 1'b0;")
w("    reg [31:0]     inj_mask = 32'd0;")
w("")
for p in ("d", "r"):
    w(f"    wire            {p}_ready, {p}_valid, {p}_ne, {p}_cor, {p}_ue, {p}_fd, {p}_rec, {p}_rf, {p}_ver;")
    w(f"    wire [16*K-1:0] {p}_data;")
    w(f"    wire [16*N-1:0] {p}_cw;")
    w(f"    wire [NPOS-1:0] {p}_L;")
    w(f"    wire [4:0]      {p}_pos;")
    w(f"    wire [31:0]     {p}_cwords, {p}_cfaults, {p}_crec;")
for p, inst, cse, chk in (("d", "u_dut", 1, 1), ("r", "u_ref", 0, 0)):  # "ref" is an SV keyword
    w("")
    w(f"    rs_ssec_decoder_ft #(.N(N), .K(K), .NPOS(NPOS), .USE_CSE({cse}), .ENABLE_CHECK({chk})) {inst} (")
    w("        .clk(clk), .rst_n(rst_n), .in_valid(in_valid), .in_ready(" + p + "_ready), .in_cw(in_cw),")
    w("        .inj_en(inj_en), .inj_persistent(inj_persistent), .inj_mask(inj_mask),")
    w(f"        .out_valid({p}_valid), .out_data({p}_data), .out_cw({p}_cw), .out_L({p}_L), .out_pos({p}_pos),")
    w(f"        .no_error({p}_ne), .corrected({p}_cor), .uncorrectable({p}_ue), .fault_detected({p}_fd),")
    w(f"        .recovered({p}_rec), .recovery_fail({p}_rf), .verified({p}_ver),")
    w(f"        .cnt_words({p}_cwords), .cnt_faults({p}_cfaults), .cnt_recovered({p}_crec));")
w("")
w("    reg [16*N-1:0] rx_mem   [0:NV-1];")
w("    reg [16*K-1:0] dat_mem  [0:NV-1];   // original data")
w("    reg [33:0]     inj_mem  [0:NV-1];   // {inj_en, inj_persistent, inj_mask}")
w("    reg [15:0]     dst_mem  [0:NV-1];   // DUT expected {flags[6:0], pos[4:0], latency[3:0]}")
w("    reg [16*K-1:0] ddat_mem [0:NV-1];")
w("    reg [15:0]     rst_mem  [0:NV-1];   // REF expected status")
w("    reg [16*K-1:0] rdat_mem [0:NV-1];")
w("")
w("    initial begin")
for i, (rx, d, ie, ip, m, label, exp) in enumerate(rows):
    inj = (ie << 33) | (ip << 32) | m
    w(f"        rx_mem[{i}] = 304'h{rx:076x}; dat_mem[{i}] = 272'h{d:068x}; inj_mem[{i}] = 34'h{inj:09x}; "
      f"dst_mem[{i}] = 16'h{exp['dut'][0]:04x}; ddat_mem[{i}] = 272'h{exp['dut'][1]:068x}; "
      f"rst_mem[{i}] = 16'h{exp['ref'][0]:04x}; rdat_mem[{i}] = 272'h{exp['ref'][1]:068x}; // {label}")
w("    end")
w("""
    // flags as reported: {verified, no_error, corrected, uncorrectable, fault_detected, recovered, recovery_fail}
    integer v, cyc, errors;
    reg     d_done, r_done;
    reg [3:0]      d_lat, r_lat;
    reg [15:0]     d_st, r_st;
    reg [16*K-1:0] d_d, r_d;
    integer d_good, d_silent, d_flag_ok, d_flag_bad;
    integer r_good, r_silent, r_flag_ok, r_flag_bad;

    initial begin
        errors = 0;
        d_good = 0; d_silent = 0; d_flag_ok = 0; d_flag_bad = 0;
        r_good = 0; r_silent = 0; r_flag_ok = 0; r_flag_bad = 0;
        repeat (3) @(posedge clk);
        rst_n = 1'b1;
        @(posedge clk);
        for (v = 0; v < NV; v = v + 1) begin
            @(negedge clk);
            if (!d_ready || !r_ready) begin
                errors = errors + 1;
                $display("FAIL vector %0d : decoder not ready", v);
            end
            in_cw = rx_mem[v];
            {inj_en, inj_persistent, inj_mask} = inj_mem[v];
            in_valid = 1'b1;
            d_done = 1'b0; r_done = 1'b0; cyc = 0;
            while (!(d_done && r_done) && cyc < 20) begin
                @(posedge clk); #1;
                cyc = cyc + 1;
                if (cyc == 1) in_valid = 1'b0;
                if (d_valid && !d_done) begin
                    d_done = 1'b1; d_lat = cyc; d_d = d_data;
                    d_st = {d_ver, d_ne, d_cor, d_ue, d_fd, d_rec, d_rf, d_pos, d_lat};
                end
                if (r_valid && !r_done) begin
                    r_done = 1'b1; r_lat = cyc; r_d = r_data;
                    r_st = {r_ver, r_ne, r_cor, r_ue, r_fd, r_rec, r_rf, r_pos, r_lat};
                end
            end
            if (!d_done || !r_done) begin
                errors = errors + 1;
                $display("FAIL vector %0d : no output (dut %0d, ref %0d)", v, d_done, r_done);
            end else begin
                if (d_st !== dst_mem[v] || d_d !== ddat_mem[v]) begin
                    errors = errors + 1;
                    $display("FAIL vector %0d DUT: status %h expected %h", v, d_st, dst_mem[v]);
                end
                if (r_st !== rst_mem[v] || r_d !== rdat_mem[v]) begin
                    errors = errors + 1;
                    $display("FAIL vector %0d REF: status %h expected %h", v, r_st, rst_mem[v]);
                end
                // independent of the model: compare with the original data
                if (d_st[15])  begin if (d_d === dat_mem[v]) d_good = d_good + 1; else d_silent = d_silent + 1; end
                else           begin if (d_d === dat_mem[v]) d_flag_ok = d_flag_ok + 1; else d_flag_bad = d_flag_bad + 1; end
                if (r_st[15])  begin if (r_d === dat_mem[v]) r_good = r_good + 1; else r_silent = r_silent + 1; end
                else           begin if (r_d === dat_mem[v]) r_flag_ok = r_flag_ok + 1; else r_flag_bad = r_flag_bad + 1; end
            end
        end
        @(negedge clk);
        $display("");
        $display("                         verified   verified   flagged     flagged");
        $display("                         correct    WRONG      data ok     data wrong");
        $display("Proposed (Mods 1-3)  : %8d %10d %10d %11d", d_good, d_silent, d_flag_ok, d_flag_bad);
        $display("Original (no check)  : %8d %10d %10d %11d", r_good, r_silent, r_flag_ok, r_flag_bad);
        $display("DUT counters: words %0d, faults detected %0d, recovered %0d", d_cwords, d_cfaults, d_crec);""")
w(f"        if (d_cwords !== {cnt['words']} || d_cfaults !== {cnt['faults']} || d_crec !== {cnt['recovered']}) begin")
w("            errors = errors + 1;")
w(f"            $display(\"FAIL counters: expected words {cnt['words']}, faults {cnt['faults']}, recovered {cnt['recovered']}\");")
w("        end")
w("""        if (errors == 0) $display("*** TB_RS_SSEC_DECODER_FT PASSED (%0d vectors) ***", NV);
        else             $display("*** %0d ERRORS ***", errors);
        $finish;
    end
endmodule""")
print("\n".join(o))
