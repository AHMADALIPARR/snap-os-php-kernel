# SNAP-OS PHP Sovereign Services Kernel

Expansion of LAB-7319 v4 PHP implementation into a native subsystem for SNAP-OS.

**Preserve**: existing C++ station, elliptic-curve synthesizer, Fibonacci braid engine, Pascal/6502 kernel and all other native functionality remain untouched. This tree is the PHP service layer only.

## Runtime requirements

- PHP 8.1+ CLI (tested 8.3.6)
- Extensions: **sodium**, **hash**, **json**, **openssl** (required)
- **gmp** or **bcmath** (required for MATH; currently BLOCKED in this environment)
- **sqlite3** (optional for future persistent indexes)
- No Laravel, Symfony, React, TypeScript or external cloud services
- Fail-closed when required dependencies are missing (`bootstrap.php`)

## Modules

| Module | Path | Status |
|--------|------|--------|
| PARRHASH | `ParrHash/` | ADMIT (extended with manifests + partial Merkle) |
| Merkle | `Merkle/` | OPEN (proof path) |
| VAULT | `Vault/` | ADMIT |
| MESSAGING | `Messaging/` + `Sessions/` | ADMIT (local) |
| LEDGER | `Ledger/` | ADMIT |
| MATH | `Mathematics/` | BLOCKED (no gmp/bcmath) |
| REGISTRY | `Registry/` | ADMIT |
| NATIVE BRIDGE | `NativeBridge/` | ADMIT |
| UI tabs | — | OPEN (host integration) |

## Quick start

```sh
php bootstrap.php          # dependency gate (exits 1 on missing required ext)
php tests/run_all.php      # regression suite
```

Expected (on a machine with sodium):

```
=== SUMMARY ===
Passed: 22  Failed: 0
```

MATH tests are skipped with an explicit BLOCKED message when gmp/bcmath are absent.

## Verification commands (reproducible)

```sh
# Core suite
php tests/run_all.php

# Original LAB-7319 ParrHash vectors (if original tree present)
php -r 'require "ParrHash/ParrHash.php"; /* use namespaced call */'

# Ledger self-check after appends is covered inside the suite
```

## Architecture notes

- All cryptographic operations use **libsodium** primitives only.
- Hash construction remains domain-separated `LAB-7319/PARRHASH/V1` for backward compatibility.
- Ledger is append-only JSONL with hash chaining; **physical immutability is not claimed**.
- NativeBridge never invokes shell, `exec`, `system`, `passthru`, or `proc_open`.
- Identity seeds and session keys are zeroized on destruction where practical.

## Proof debt

See `PROOF_DEBT.md` for exact obligations, ADMIT/OPEN/BLOCKED status, and evidence pointers.

## File inventory (core)

```
bootstrap.php
ParrHash/ParrHash.php
ParrHash/reference.py
Merkle/MerkleTree.php
Vault/Vault.php
Sessions/PacketSession.php
Messaging/MessagingEngine.php
Ledger/Ledger.php
Registry/ContentAddressedStore.php
Mathematics/Modular.php
Mathematics/FiniteField/FieldElement.php
NativeBridge/Bridge.php
tests/run_all.php
PROOF_DEBT.md
README.md
formal/lean/   (placeholder)
formal/coq/    (placeholder)
```

## SHA-256 release manifest

Generate after final freeze:

```sh
find . -type f ! -path './.git/*' -print0 | sort -z | xargs -0 sha256sum > SHA256SUMS
```

## ADMIT discipline

Only functionality supported by actual evidence is marked ADMIT. Missing dependencies and unresolved obligations remain explicitly BLOCKED or OPEN. No mocks, placeholder success values, or weakened mathematical propositions.
