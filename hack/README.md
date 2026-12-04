# Hack backend (OPEN / experimental)

This directory is a **placeholder** for a possible parallel implementation of the SNAP-OS PHP kernel surface in Hack, runnable only on HHVM.

## Status: OPEN — not ADMIT

| Fact | Implication |
|------|-------------|
| HHVM dropped PHP compatibility in 4.0 (2019) | This is a *different* language/runtime, not a faster PHP. |
| Official OSS HHVM releases stopped ~2023 | Builds are Meta-centric; community packaging is limited. |
| No stable ABI to load HHVM bytecode from PHP 8 | You cannot “target HHVM bytecode” from standard PHP + FFI. |
| Sodium / GMP / BCMath surface differs | Crypto and MATH parity is not guaranteed without re-implementation. |
| Dual maintenance | Every PARRHASH / Vault / Ledger change must be ported and re-tested. |

## What is *not* claimed

- That HHVM can run the existing PHP 8 tree.
- That PHP FFI can invoke Hack bytecode.
- That the Hack stubs below pass the PHP regression suite.
- That a production SNAP-OS deployment depends on HHVM.

## Intended use (if pursued)

1. Port the pure-logic modules (PARRHASH forest, modular arithmetic, ledger hash chain) to strict Hack.
2. Use HHVM’s HNI or a thin C shim for any native station hooks (same C ABI as `FfiBridge`).
3. Keep the PHP 8 + FFI path as the primary, ADMIT surface.

## Skeleton

- `src/ParrHash.hack` — type-annotated stub of the digest API.
- No runnable tests until an HHVM environment is available and declared in PROOF_DEBT.

## Fail-closed rule

If HHVM is not present, the Hack backend remains **BLOCKED**. The PHP kernel continues to operate without it.
