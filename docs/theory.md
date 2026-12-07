# Theory

This note states the properties the design relies on and proves them. Each one is
also checked mechanically: the test or experiment is named next to it.

**Notation.** GF(q), q = 2¹⁶, primitive polynomial `0x1100B`, α = x. Code length n,
k = n − 2 data symbols, minimum distance d = 3. Received word r = c + ε, where c is
a codeword and ε is the error pattern. Syndromes S₁ = r(α), S₂ = r(α²).
NPOS is the number of positions searched (NPOS = k in the base paper).

---

## 1. Inverse-free location

**Lemma 1.** Let S₁ ≠ 0. The relation S₁αⁱ = S₂ holds for at most one i ∈ [0, q−2].

*Proof.* Two solutions give α^{i} = S₂/S₁ = α^{j}. Since α has order q − 1, i = j. ∎

**Lemma 2 (single error).** If ε has one non-zero symbol e at position p, then
S₁ = eαᵖ ≠ 0 and S₂ = eα²ᵖ, so the search fires exactly at i = p, and
S₁α⁻ᵖ = e. If p < NPOS the decoder outputs c. *(tests/test_codec.py)*

**Lemma 3 (at most one symbol is modified).** For any register contents (S₁, S₂),
the correction network changes at most one symbol, or none.

*Proof.* A cell i adds S₁α⁻ⁱ when l_raw,i = [S₁αⁱ = S₂]. If S₁ ≠ 0, Lemma 1 allows
one i. If S₁ = 0 then either S₂ ≠ 0 (no cell fires) or S₂ = 0 (all fire, but every
magnitude S₁α⁻ⁱ is 0). ∎

Lemma 3 holds for *any* value in the syndrome register, including a faulty one.
That is what makes the check below work under faults.

## 2. The consistency check (Mod 2)

The decoder writes the corrected word ĉ and its claim ue ∈ {0, 1}, then computes
S′ = (ĉ(α), ĉ(α²)) and accepts the claim iff

```
consistent = [S′ = 0] ⊕ ue .
```

**Theorem 1 (no silent miscorrection from a decoder fault).** Assume the received
word has at most one erroneous symbol (wt(ε) ≤ 1) and the fault acts on the
syndrome register, the claim registers or the location register. If the decoder
marks the output verified, the output equals c.

*Proof.* Verified means consistent and ue = 0, so S′ = 0 and ĉ is a codeword. By
Lemma 3, ĉ differs from r in at most one symbol. So
d(ĉ, c) ≤ d(ĉ, r) + d(r, c) ≤ 1 + 1 = 2 < 3 = d. Two codewords this close must be
equal, so ĉ = c. ∎

*Checked by* `tests/test_fault_model.py` (all 32 single-bit syndrome upsets, random
masks, transient and permanent) and experiments E2/E3: 0 silent corruptions in
310,000 faulty words over all four register sites (95 % upper bound 1.2 × 10⁻⁵).

**Theorem 2 (corrected-word register).** Under the same assumption, a fault that
flips bits within one symbol of the corrected-word register is either harmless or
detected.

*Proof.* Let f ≠ 0 be the flip, confined to one symbol. If the claim is ue = 0,
then without the fault ĉ = c (Lemma 2), so the register holds c + f with
wt(f) = 1 < d. That is not a codeword, so S′ ≠ 0 and the check fails. If the
claim is ue = 1 (an error in an unsearched parity position), the register holds
r + f. Either S′ ≠ 0 and the word is reported uncorrectable, not verified, or
S′ = 0 and the claim is inconsistent and flagged. In no case is wrong data marked
verified. ∎

Flips spread over several symbols are not covered by the proof. In E3 every
single-bit upset of this register was detected (20,000 words, transient and
permanent).

**Remark (what the check cannot see).** The location register L and the
no-error/corrected distinction (`ne`) do not feed the data path or the check. A
flip there leaves the data correct but can mis-report `out_L`, `out_pos`, or
`no_error` vs `corrected` (E3: "location" and half of "claim" rows). Protecting
these needs a parity bit or deriving them again from S′. This is left as future work.

## 3. Recovery (Mod 3)

**Proposition 3.** A transient fault, meaning one present on the first attempt
only, with wt(ε) ≤ 1, is always delivered verified and correct after at most one
retry.

*Proof.* If the first attempt is consistent and ue = 0, Theorem 1 gives the right
output. Otherwise the controller clears all state and decodes again without the
fault, which is the fault-free case of Lemma 2. A first attempt that is
consistent with ue = 1 also triggers the retry, by design. ∎

E2: 100,000 transient-fault words, all recovered (95 % lower bound 99.996 %).

## 4. Undetectable miscorrection of multi-symbol errors

No decoder for a d = 3 code can catch every double error. Some double errors are
one symbol away from a different codeword, and the decoder "corrects" to it. The
check cannot help, because the result is a valid codeword. The rate can be
computed exactly.

**Theorem 4.** Pick a double-symbol error uniformly at random: positions p₁ ≠ p₂
uniform among the C(n, 2) pairs, values uniform in GF(q)*. The probability that
the decoder locates a position, and therefore miscorrects, is

```
P₂ = (1 / C(n,2)) · Σ_{p₁<p₂} m(p₁,p₂) / (q − 1),
m(p₁,p₂) = NPOS − |{p₁, p₂} ∩ [0, NPOS)| .
```

*Proof.* For fixed p₁ ≠ p₂, the map (e₁, e₂) ↦ (S₁, S₂) is linear with the
Vandermonde matrix [[α^{p₁}, α^{p₂}], [α^{2p₁}, α^{2p₂}]], which is invertible.
So the (q−1)² admissible pairs map one-to-one onto the syndromes whose
pre-image has both coordinates non-zero. The search fires at position i when
(S₁, S₂) = (s, sα^{i}) with s ≠ 0. That pre-image has e₁ = 0 exactly when
α^{i} = α^{p₂} (and symmetrically for e₂). So for i ∉ {p₁, p₂} all q − 1 such
syndromes are admissible, and for i ∈ {p₁, p₂} none are. The searched positions
outside {p₁, p₂} therefore contribute m(p₁,p₂)·(q−1) of the (q−1)² equally
likely syndromes. ∎

| Code | NPOS | P₂ (exact) |
|---|---:|---:|
| RS(19,17) | 17 | 2601 / 171 / 65535 = **2.321 × 10⁻⁴** |
| RS(19,17) | 19 | 17 / 65535 = 2.594 × 10⁻⁴ |
| RS(29,27) | 27 | 3.836 × 10⁻⁴ |

For weight w ≥ 3 the syndrome is very close to uniform over the non-zero pairs, so
P_w ≈ NPOS · (q−1)/(q²−1) = NPOS/(q+1).

*Checked by* experiment E4: 10⁷ patterns per point. All nine measured rates fall
inside their 95 % intervals around the formula, with ratios 0.97–1.03. The
vectorised evaluator agrees with the bit-level decoder on 3,000/3,000 patterns.

**Consequence.** The proposed decoder flags a random double error with
probability 1 − P₂ ≈ 99.977 %. The paper-wise datapath has no uncorrectable
output, so it returns every multi-symbol error without any indication. Searching
the parity positions (NPOS = 19) corrects parity errors, but it raises P₂ by
about 12 %. That trade-off is quantified in E5.
