# SNAP-OS PHP Sovereign Services Kernel

Expansion of LAB-7319 v4 PHP implementation into a native subsystem for SNAP-OS.

**Preserve**: existing C++ station, elliptic-curve synthesizer, Fibonacci braid engine, Pascal/6502 kernel and all other native functionality remain untouched. This tree is the PHP service layer only.

## Runtime requirements

- PHP 8.1+ CLI (tested 8.3.6)
- Extensions: **sodium**, **hash**, **json**, **openssl** (required)
- **FFI** (for NativeBridge C ABI; present in this environment)
- **gmp** or **bcmath** (required for MATH; currently BLOCKED)
- **sqlite3** (optional)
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
| NATIVE BRIDGE | `NativeBridge/` | ADMIT (PHP registry) + FFI adapter; native .so BLOCKED |
| Hack backend | `hack/` | OPEN (skeleton only) |
| UI tabs | — | OPEN (host integration) |

## Quick start

```sh
php bootstrap.php          # dependency gate
php tests/run_all.php      # regression suite (22 PASS)
```

## NativeBridge + FFI + Hack

- **PHP 8 FFI** (`NativeBridge/FfiBridge.php`) is the supported path into a SNAP-OS C ABI shared library (`libsnap_os.so`). Fail-closed until the library is present.
- **HHVM / Hack bytecode cannot be targeted from standard PHP.** They are separate VMs. A parallel Hack skeleton lives under `hack/` and remains OPEN.
- See `PROOF_DEBT.md` for exact status.

## Verification

```sh
php tests/run_all.php
```

## ADMIT discipline

Only functionality supported by actual evidence is marked ADMIT. Missing dependencies and unresolved obligations remain explicitly BLOCKED or OPEN. No mocks, placeholder success values, or weakened mathematical propositions.
