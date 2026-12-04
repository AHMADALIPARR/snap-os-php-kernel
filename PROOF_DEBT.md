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
| Merkle inclusion proof generation | OPEN | Merkle/MerkleTree.php | Path reconstruction is approximate; full forest-aware proof OPEN |
| Directory manifest + verify | ADMIT | ParrHash::directoryManifest / verifyDirectoryManifest | |
| Independent Python reference | ADMIT | ParrHash/reference.py (from v4) | |
| Lean/Coq formalization of forest construction | OPEN | formal/ | |

## VAULT
| Obligation | Status | Evidence | Notes |
|------------|--------|----------|-------|
| Ed25519 keygen / sign / verify | ADMIT | tests | sodium |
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
| Lean 4 / Coq specs for modular ops | OPEN | formal/ | |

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
| Hack parallel backend | OPEN | hack/ | Skeleton only; no HHVM evidence |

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
| Preserve C++ station, helix, Fibonacci, Pascal/6502 | ADMIT | not modified; original LAB-7319-v4 artifacts kept separate | |
