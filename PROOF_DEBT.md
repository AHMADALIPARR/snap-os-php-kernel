<!-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 -->
<!-- Copyright (C) 2026 SnapKitty West -->
<!-- Status: LEDGER -->

# Proof-Debt Ledger — SNAP-OS PHP Sovereign Services Kernel

Last updated: 2026-12-04

## Status legend
- ADMIT: supported by runtime evidence in this tree
- OPEN: specification exists; implementation or proof incomplete
- BLOCKED: missing dependency or platform capability

---

## PARRHASH
| Obligation | Status | Evidence | Notes |
|------------|--------|----------|-------|
| Digest matches independent vectors (empty, abc, 4 KiB, 4 KiB+1) | ADMIT | tests/run_all.php + original php/test.php | Vectors preserved from LAB-7319 v4 |
| Streaming = memory agreement | ADMIT | original test | |
| Order / length / substitution sensitivity | ADMIT | tests | |
| Merkle inclusion proof generation | OPEN | Merkle/MerkleTree.php; formal/coq/MerkleTree.v; formal/lean/MerkleTree.lean | Formal inclusion proposition discharged in Coq + Lean (inclusion_correct, opening_binds_leaf under explicit collision-resistance assumptions, fail-closed verify_path). Runtime PHP path reconstruction is approximate; conformance to the formal specification OPEN |
| Directory manifest + verify | ADMIT | ParrHash::directoryManifest / verifyDirectoryManifest | |
| Independent Python reference | — | — | ParrHash/reference.py deleted by owner 2026-12-04; zero-Python |
| Lean/Coq formalization of forest construction | OPEN | formal/ | Canonical balanced Merkle construction formalized (leaves_build, Coq + Lean). PARRHASH forest correspondence OPEN |

## POST-QUANTUM FORMAL (hash-based)
| Obligation | Status | Evidence | Notes |
|------------|--------|----------|-------|
| Lamport OTS lifecycle (keygen from entropy, UNUSED→CONSUMED, consumed rejection, atomic sign-and-consume, length enforcement) | ADMIT (formal) | formal/coq/LamportOTS.v; formal/lean/LamportOTS.lean; formal/THEOREM_REGISTRY.md | Zero Admitted / zero sorry; assumptions inventoried. Unforgeability NOT claimed; requires computational collision resistance |
| Merkle authentication (domain-separated hashing, canonical build, inclusion, conditional soundness, malformed-path rejection) | ADMIT (formal) | formal/coq/MerkleTree.v; formal/lean/MerkleTree.lean | Soundness conditional on explicit leaf/node injectivity assumptions |
| Modular inverse + prime-field properties | ADMIT (formal, Coq) | formal/coq/Euclid.v; formal/coq/ModularArith.v | fe_inv repaired to extended Euclid; has_inv_of_prime proved |
| Lattice foundations (poly quotient rings, negacyclic mul, centered reduction, NTT + inverse NTT, ML-KEM/ML-DSA parameters) | OPEN | — | Next formal phase; no complete ML-KEM/ML-DSA security claim |
| Production PQC migration (OpenSSL 3.5+: SLH-DSA-SHAKE-256s root, ML-DSA-65 operational, ML-KEM-768 session, KMAC256, AES-256-GCM) | OPEN | — | Ed25519 is classical-only; retain exclusively for explicitly identified classical compatibility; never silently downgrade PQ sessions |
| Durable one-time signing state (restart/concurrency/recovery) | OPEN | — | In-memory state insufficient for production enforcement |

## VAULT
| Obligation | Status | Evidence | Notes |
|------------|--------|----------|-------|
| Ed25519 keygen / sign / verify | ADMIT | tests | sodium; classical security only, not post-quantum |
| Password-sealed identity storage (Argon2id + secretbox) | ADMIT | tests | |
| Wrong-password rejection | ADMIT | tests | |
| Memory zeroization of seed | ADMIT | code | __destruct |
| Hardware-backed key custody | OPEN | — | Software only |

## MESSAGING
| Obligation | Status | Evidence | Notes |
|------------|--------|----------|-------|
| Authenticated packet session (secretstream) | ADMIT | PacketSession + original session/test.php | |
| Persistent outbox/inbox records | ADMIT | MessagingEngine | |
| Attachment content-address + validate | ADMIT | code | |
| Full session-state resume across processes | OPEN | — | secretstream state not serializable |
| Crash-recovery of partial writes | OPEN | — | |

## LEDGER
| Obligation | Status | Evidence | Notes |
|------------|--------|----------|-------|
| Append-only hash chain | ADMIT | tests | |
| Independent verify() replay | ADMIT | tests | |
| Signed checkpoints when Vault unlocked | ADMIT | code | |
| Physical immutability claim | — | — | Explicitly NOT claimed |
| Tamper detection on mid-chain rewrite | ADMIT | verify() | |

## MATH
| Obligation | Status | Evidence | Notes |
|------------|--------|----------|-------|
| Modular add/mul/pow/inv | BLOCKED | — | Requires gmp or bcmath; neither loaded in this environment |
| Finite-field element | BLOCKED | same | |
| Rational arithmetic | OPEN | — | |
| Polynomial evaluation | OPEN | — | |
| Lean 4 / Coq specs for modular ops | OPEN | formal/ | Coq ADMIT: FieldElement.v repaired (did not compile as found), Euclid.v + ModularArith.v inverse/prime-field proofs, zero Admitted. Lean FieldElement (Mathlib ZMod) not re-verified this round |

## REGISTRY
| Obligation | Status | Evidence | Notes |
|------------|--------|----------|-------|
| Content-addressed put/get by PARRHASH | ADMIT | tests | |
| Integrity check on read | ADMIT | tests | |

## NATIVE BRIDGE
| Obligation | Status | Evidence | Notes |
|------------|--------|----------|-------|
| No shell interpolation / exec | ADMIT | code inspection | Bridge never calls exec family |
| Service registration + call | ADMIT | tests | |
| PHP 8 FFI → C ABI (libsnap_os.so) | ADMIT (adapter) | NativeBridge/FfiBridge.php | Fail-closed until .so present; symbols defined |
| Native library present + station encode/decode | BLOCKED | runtimeInfo() | libsnap_os.so not shipped in this tree |
| Call into HHVM / Hack bytecode from PHP | — | — | Explicitly impossible; different VMs |
| Hack parallel backend | OPEN | hack/ | Wiring PR #1 open (hhconfig/autoload/boot/smoke test); no HHVM evidence yet; CI workflow blocked on GitHub App workflows permission |

## UI tabs
| Obligation | Status | Evidence | Notes |
|------------|--------|----------|-------|
| PARRHASH / Messaging / Vault / Ledger / Verification tabs | OPEN | — | Existing interface technology not present in this PHP-only tree; deferred to SNAP-OS host integration |

## Cross-cutting
| Obligation | Status | Evidence | Notes |
|------------|--------|----------|-------|
| Fail-closed on missing required extensions | ADMIT | bootstrap.php | |
| Real PHP runtime testing | ADMIT | tests/run_all.php (22 PASS) | |
| Malformed binary / tampering tests | ADMIT | session + vault + ledger | |
| Reproducible verification commands | ADMIT | README | |
| Preserve C++ station, helix, Fibonacci, Pascal/6502 | ADMIT | not modified; original LAB-7319-v4 artifacts kept separate |

## Lattice foundations (formal/coq/Lattice.v, formal/lean/Lattice.lean)

| Obligation | Status | Evidence | Notes |
|------------|--------|----------|-------|
| Polynomial quotient ring arithmetic Z[x]/(x^n+1) | ADMIT (formal) | Lattice.v / Lattice.lean | additive laws, negacyclic mul length/distributivity/zero |
| Centered modular reduction | ADMIT (formal) | center_mod/bound/idempotent | congruence, bound, idempotence proved |
| ML-KEM / ML-DSA parameter arithmetic | ADMIT (formal) | mlkem/mldsa center bounds, zeta root facts | q=3329, q=8380417, n=256 |
| Module-vector / matrix arithmetic | ADMIT (formal) | vadd_comm, matvec_length | definitions + basic laws |
| NTT / inverse-NTT round-trip | OPEN | — | evaluation form defined; round-trip not proved |
| Negacyclic mul associativity/commutativity | OPEN | — | not yet proved in full generality |
| ML-KEM/ML-DSA production integration | OPEN | — | OpenSSL 3.5 native backend + Vault binding pending |

## PQC production backend (native/, Vault/PqcBackend.php)

| Obligation | Status | Evidence | Notes |
|------------|--------|----------|-------|
| ML-KEM-768 / ML-DSA-65 / SLH-DSA-SHAKE-256s native backend | ADMIT (native) | native/test_pqc_backend.c ALL_PASS | OpenSSL 3.5.10 default provider; round-trip + tamper rejection |
| KMAC256 / AES-256-GCM / SHA3-512 | ADMIT (native) | test_pqc_backend.c | SHA3-512 empty-string KAT; GCM tamper/tag rejection |
| Algorithm binding on key import | ADMIT (native) | alg_binding_rejects_wrong_id | wrong algorithm id fails closed |
| PHP FFI binding + transcript binding | OPEN | Vault/PqcBackend.php | no PHP runtime on build host; CI evidence pending |
| Durable one-time signing state | ADMIT (formal) / OPEN (runtime) | OneTimeState.v/.lean; Vault/OneTimeStateStore.php | commit-before-emit, crash consumes, corrupt fails closed |
| NTT round-trip / mul assoc-comm | OPEN | LatticeNTT.v/.lean | supporting lemmas proved; core obligation isolated |
| Header + proof gate | ADMIT | formal/check_gate.sh | SPDX + status tags, Admitted/sorry scan, assumptions closed |
| CI workflow | BLOCKED | GitHub App workflows permission | least-privilege workflow ready to add manually |
