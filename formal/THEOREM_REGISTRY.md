<!-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 -->
<!-- Copyright (C) 2026 SnapKitty West -->
<!-- Status: LEDGER -->

# Cross-Language Theorem Registry — SNAP-OS Formal

Coq and Lean 4 developments proving equivalent propositions.
Correctness, computational security, and implementation
conformance are separate categories; assumptions are inventoried
explicitly and never derived from correctness.

## Build evidence (2026-12-04)

- Coq 8.18.0: `coqc -Q . ""` exit 0 for Euclid.v, FieldElement.v,
  LamportOTS.v, MerkleTree.v, Modular.v, ModularArith.v.
  Zero `Admitted`. `Print Assumptions` closed under the global
  context for egcd_correct, mod_inv_correct, fe_inv_correct,
  has_inv_of_prime, one_time, opening_binds_leaf, leaves_build.
- Lean 4.34.1: `lean` exit 0 for LamportOTS.lean, MerkleTree.lean.
  Zero `sorry`. `#print axioms` shows only standard Lean axioms
  (propext, Classical.choice, Quot.sound); no sorryAx, no
  introduced axioms.

## Repairs to pre-existing formal files

- `formal/coq/FieldElement.v` did not compile: `fe_pow_nat`
  passed `eq_refl` where a modulus-preservation proof was
  required; three lemma proofs rewrote in the wrong direction;
  `fe_inv` took a `Z.ggcd` component (reduced divisor, not a
  Bezout coefficient) and did not compute an inverse. Repaired
  minimally; interface and theorem statements preserved.
  `fe_inv` now uses the extended Euclidean algorithm (Euclid.v).
- `formal/coq/Modular.v` did not compile: modulus binder inferred
  as `nat`. Added `Open Scope Z_scope` and explicit `Z` binders;
  statement preserved.

## Lamport one-time signatures (hash-based PQ)

| Proposition | Coq (LamportOTS.v) | Lean (LamportOTS.lean) | Assumptions |
|---|---|---|---|
| Sign/verify correctness | sign_verify_correct | SnapOS.Lamport.sign_verify_correct | none (any Hash) |
| Signature length = message length | sign_length | sign_length | none |
| Verify enforces exact lengths | verify_lengths | verify_lengths | none |
| Public key length = secret length | pub_of_length | pubOf_length | none |
| Keygen from supplied entropy verifies | keygen_correct | keygen_correct | none |
| Consumed key rejected | consumed_rejected | consumed_rejected | none |
| Atomic sign-and-consume | sign_once_atomic | signOnce_atomic | none |
| Sign-once correctness | sign_once_correct | signOnce_correct | none |
| Sign-once length enforcement | sign_once_length | signOnce_length | none |
| One-time property (no second sign) | one_time | one_time | none |
| Failed sign preserves key | failed_sign_preserves | failed_sign_preserves | none |
| Accepted signature unique | verify_unique_signature | verify_unique_signature | hash_injective / hashInjective (explicit) |

Dependencies: keygen/sign_once theorems depend on
sign_verify_correct and sign_length. Unforgeability is NOT
claimed; it requires computational preimage/collision resistance
of the production hash. Production one-time enforcement requires
durable persistence of the consumed state across restarts and
concurrency; the state machine is the functional specification.

## Merkle authentication (hash-based PQ)

| Proposition | Coq (MerkleTree.v) | Lean (MerkleTree.lean) | Assumptions |
|---|---|---|---|
| Proof concatenation folds | verify_app | verify_app | none |
| Inclusion proof reconstructs root | inclusion_correct | inclusion_correct | none |
| Proof length = path length | prove_length | prove_length | none |
| Canonical build preserves leaves | leaves_build | leaves_build | none |
| Singleton/pair build roots | build_singleton_root, build_pair_root | build_singleton_root, build_pair_root | none |
| Path length ≤ tree depth | path_length_le_depth | path_length_le_depth | none |
| Opening binds leaf index+value | opening_binds_leaf | opening_binds_leaf | leaf_injective + node_injective (explicit) |
| Fail-closed verify: correct path accepted | verify_path_correct | verifyPath_correct | none |
| Fail-closed verify: malformed rejected | verify_path_rejects_malformed | verifyPath_rejects_malformed | none |
| Fail-closed verify: sound | verify_path_sound | verifyPath_sound | none |

Domain separation: leaf and node hashing are distinct functions
(HashLeaf vs Hash2); `domain_separated` / `domainSeparated`
states the separation assumption for production instantiations
(e.g. tagged hashing). Dependencies: opening_binds_leaf depends
on verify_app; leaves_build depends on leaves_build_level and
leaves_build_fuel.

Original Merkle debt reconciliation: the formal inclusion-proof
proposition is discharged in both languages. Runtime PHP path
reconstruction (Merkle/MerkleTree.php, approximate) remains OPEN
until it conforms to this specification under differential tests.

## Modular arithmetic / finite-field foundation (Coq)

| Proposition | Coq | Assumptions |
|---|---|---|
| Extended Euclid Bezout + gcd | Euclid.v: egcd_correct | none |
| Modular inverse coefficient | Euclid.v: mod_inv_correct | gcd a m = 1 |
| Negation correctness | ModularArith.v: fe_neg_correct | none |
| Inverse correctness | ModularArith.v: fe_inv_correct | has_inv (gcd = 1) |
| Division cancellation | ModularArith.v: fe_div_mul_cancel | has_inv divisor |
| Prime modulus: nonzero invertible | ModularArith.v: has_inv_of_prime | prime modulus |

Lean parity for the field-element development is OPEN (existing
Lean FieldElement uses Mathlib ZMod; not re-verified in this
round). Lattice foundations (polynomial quotient rings,
negacyclic multiplication, centered reduction, NTT/inverse NTT,
ML-KEM/ML-DSA parameter arithmetic) are OPEN and tracked as the
next formal phase; no complete ML-KEM/ML-DSA security claim is
made.

## Assumption inventory

1. hash_injective / hashInjective — formal-model assumption for
   Lamport signature uniqueness. Production: computational
   collision resistance of the instantiated hash.
2. leaf_injective / leafInjective, node_injective /
   nodeInjective — formal-model assumptions for Merkle opening
   binding. Production: computational collision resistance.
3. domain_separated / domainSeparated — leaf/node hash domain
   separation for production instantiation.
4. Standard Lean axioms (propext, Classical.choice, Quot.sound).
   Coq developments are closed under the global context.

## Lattice foundations (formal/coq/Lattice.v, formal/lean/Lattice.lean)

Polynomial quotient ring Z[x]/(x^n + 1), coefficient lists over
Z/Int, negacyclic convolution in coefficient form, centered
reduction, module vectors, matrix-vector products, ML-KEM
(q = 3329, n = 256) and ML-DSA (q = 8380417, n = 256)
parameter constants. Equivalent propositions in both languages.

| Declaration | Proposition |
|---|---|
| padd_comm / paddComm | polynomial addition commutes |
| padd_assoc / paddAssoc | polynomial addition associates |
| padd_pneg / paddPneg | p + (-p) = zero coefficients |
| pscale_padd_distrib | scalar multiplication distributes over addition |
| center_mod / centerEmod | (center q a) mod q = a mod q |
| center_bound / centerBound | -(q/2) <= center q a <= q/2 for q > 0 |
| center_idempotent | center q (center q a) = center q a |
| pcenter_bound | every centered coefficient within bound |
| mlkem_center_bound | coefficients in [-1664, 1664] at q = 3329 |
| mldsa_center_bound | coefficients in [-4190208, 4190208] at q = 8380417 |
| mlkem_zeta | 17^128 mod 3329 = 3328 (primitive 256th root) |
| mldsa_zeta | 1753^256 mod 8380417 = 8380416 (primitive 512th root) |
| pmul_length | negacyclic product has exactly n coefficients |
| pmul_padd_distrib_l | multiplication distributes over addition (left) |
| pmul_zero_l | zero polynomial annihilates (left) |
| vadd_comm / vaddComm | module vector addition commutes |
| matvec_length | matrix-vector product preserves row count |
| ntt_length | NTT evaluation form returns n coefficients |

Build results: Coq 8.18.0 exit 0, zero Admitted, Print
Assumptions closed under the global context (center_bound,
pmul_padd_distrib_l, mlkem_zeta). Lean 4.34.1 exit 0, zero
sorry; axioms standard only (propext, Classical.choice,
Quot.sound); mlkem_zeta depends on no axioms.

OPEN (not claimed): NTT / inverse-NTT round-trip correctness,
negacyclic multiplication associativity and commutativity in
full generality, polynomial multiplication correspondence with
the NTT, ML-KEM/ML-DSA encapsulation/signature correctness,
and any complete ML-KEM/ML-DSA security claim.

## NTT layer (formal/coq/LatticeNTT.v, formal/lean/LatticeNTT.lean)

Status: OPEN-OBLIGATION. Proved: inverse-NTT definition and
length, NTT of zero, root_sq (zeta^n = -1 mod q implies
zeta^(2n) = 1 mod q), geom_sum_factor orthogonality identity,
right distributivity, left identity pmul_one_l. OPEN: NTT /
inverse-NTT round-trip, multiplication associativity and
commutativity in full generality, NTT multiplication
correspondence. Coq 8.18 exit 0 zero Admitted closed
assumptions; Lean 4.34.1 exit 0 zero sorry.

## One-time signing state (formal/coq/OneTimeState.v, formal/lean/OneTimeState.lean)

Status: PROVED-CORE. Monotonic Unused -> Committed -> Used
state machine, Corrupt fail-closed. Proved:
emit_only_from_committed, corrupt_fail_closed,
used_absorbing, used_emit_rejected,
crash_after_commit_consumed, rank_monotonic,
run_used_no_reuse, emit_at_most_once. Implemented by
Vault/OneTimeStateStore.php (atomic persist + fsync +
flock); PHP runtime evidence pending CI.
