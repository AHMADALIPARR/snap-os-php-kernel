<!-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 -->
<!-- Copyright (C) 2026 SnapKitty West -->
<!-- Status: DOCUMENTATION -->

# SNAP-OS // PHP Sovereign Services Kernel

```
 ▄█████▄███   ███ ▄▄▄▄   █████  ██▀███  
▒██▀ ▀█ ▒██  ██▒█████▄ ██   ▀ ███ ▒ ██▒
▒███    ▄ ▒██ ██░▒██▒ ▄██▒███   ███ ░▄█ ▒
▒███▄ ▄██▒░ ▌███░▒██░█▀  ▒██  ▄ ▒██▀▀█▄  
▒ ████▀ ░░ ██▒█░░██  ▀██░▒████▒░███ ▒██▒
░ ░▒ ▒  ░ ▒ ▒▒░ ░▒████▀▒░░ ▒░  ░░ ▒█ ░▒█░
  ░  ▒    ░ ▒░  ▒░▒   ░  ░ ░  ░  ░▒ ░ ▒░
░         ░ ░    ░    ░    ░     ░░   ░ 
░ ░         ░    ░         ░  ░   ░     
░                     ░                 
```

[![station](https://img.shields.io/badge/station-7319-ff2d55?style=flat-square&labelColor=0a0a0f)](https://github.com/AHMADALIPARR/snap-os-php-kernel)
[![php](https://img.shields.io/badge/php-8.1%2B-777bb4?style=flat-square&labelColor=0a0a0f)](https://www.php.net/)
[![hack](https://img.shields.io/badge/hack-strict-c4b5fd?style=flat-square&labelColor=0a0a0f)](https://hacklang.org/)
[![ffi](https://img.shields.io/badge/ffi-native-00f5d4?style=flat-square&labelColor=0a0a0f)](src/SnapOS/Kernel/NativeBridge.php)
[![tests](https://img.shields.io/badge/tests-43%20pass-39ff14?style=flat-square&labelColor=0a0a0f)](tests/)

**Offline numbers-station kernel.** Domain-separated digests, sealed vaults, hash-chained ledger, local messaging, FFI into the station binary.

```
carrier  ·  1800 Hz sync
digits   ·  500–1400 Hz  (100 Hz steps)
control  ·  1800 / 2000 Hz
frame    ·  1600 samples @ 16 kHz
```

---

## Boot

```sh
php tests/kernel_runtime.php  # SnapOS\Kernel  ·  21 pass
php tests/run_all.php         # extended surface · 22 pass
```

```php
require 'src/autoload.php';
$rt = SnapOS\Kernel\KernelRuntime::boot('7319');
```

```hack
$rt = KernelRuntime::boot('7319');
```

---

## Architecture

```mermaid
flowchart LR
  subgraph STATION["station 7319"]
    ENC[encode]
    DEC[decode]
  end

  subgraph KERNEL["SnapOS::Kernel"]
    PH[ParrHash]
    V[Vault]
    M[Messaging]
    L[Ledger]
    R[Registry]
    MATH[Math]
    NB[NativeBridge]
  end

  KR[KernelRuntime] --> KERNEL
  NB -->|FFI / C ABI| STATION
  PH --> L
  PH --> M
  V --> KR
  M --> KR
  L --> KR
  R --> KR
```

```mermaid
sequenceDiagram
  participant App
  participant Runtime as KernelRuntime
  participant Ledger
  participant Vault
  participant Bridge as NativeBridge

  App->>Runtime: boot(7319)
  Runtime->>Ledger: append(kernel_boot)
  Runtime->>Vault: ready
  App->>Vault: store / load
  App->>Bridge: attachCdef(station)
  Bridge->>Bridge: FFI · libsnap_os.so
```

---

## Tree

| Path | Role |
|------|------|
| `src/SnapOS/Kernel/KernelRuntime.php` | Boot + subsystem wiring |
| `src/SnapOS/Kernel/ParrHash.php` | Domain-separated SHA-256 |
| `src/SnapOS/Kernel/Vault.php` | AES-256-GCM sealed store |
| `src/SnapOS/Kernel/Messaging.php` | Tagged local channels |
| `src/SnapOS/Kernel/Ledger.php` | Append-only hash chain |
| `src/SnapOS/Kernel/Registry.php` | `snapos://kernel/7319/…` |
| `src/SnapOS/Kernel/Math.php` | Dot · L2 · clamp · modAdd |
| `src/SnapOS/Kernel/NativeBridge.php` | PHP FFI → station C ABI |
| `src/autoload.php` | Class loader |
| `hack/src/SnapOS/Kernel/*.hack` | Strict Hack mirror |
| `ParrHash/` `Vault/` `Sessions/` | Extended LAB-7319 surface |
| `NativeBridge/FfiBridge.php` | Shared-lib loader |
| `tests/kernel_runtime.php` | Kernel suite |
| `tests/run_all.php` | Extended suite |
| `formal/lean/.../FieldElement.lean` | ZMod field · Mathlib |
| `formal/coq/FieldElement.v` | FieldElementSpec · Coq |
| `formal/coq/Lattice.v` `formal/lean/Lattice.lean` | Z[x]/(x^n+1) · centered reduction · ML-KEM/ML-DSA parameters |
| `formal/coq/LatticeNTT.v` `formal/lean/LatticeNTT.lean` | NTT layer · open round-trip obligation |
| `formal/coq/OneTimeState.v` `formal/lean/OneTimeState.lean` | Durable one-time signing state machine |
| `formal/coq/LamportOTS.v` `formal/coq/MerkleTree.v` | Hash-based PQ formal · Lean mirrors alongside |
| `formal/check_gate.sh` | Fail-closed header/proof gate |
| `native/pqc_backend.c` | OpenSSL 3.5 PQC boundary · ML-KEM-768 · ML-DSA-65 · SLH-DSA-SHAKE-256s |
| `native/test_pqc_backend.c` | Round-trip, tamper-rejection and benchmark driver |
| `Vault/PqcBackend.php` | PHP FFI binding · transcript binding · fail-closed |
| `Vault/OneTimeStateStore.php` | Durable one-time state · commit-before-emit |

---

## Post-quantum backend

Standardized primitives through the native OpenSSL 3.5 provider, isolated behind `native/pqc_backend.c` and bound from PHP by `Vault/PqcBackend.php`. Algorithm identifiers, protocol version, identity and session context are bound into every signed transcript. One-time signing state is durable and monotonic (`Vault/OneTimeStateStore.php`, specified in `formal/coq/OneTimeState.v`): commit persists before any signature is emitted, crash recovery consumes, corrupt state fails closed.

Measured on the build host, single run of `native/test_pqc_backend.c` (all round-trip and tamper-rejection checks pass):

| Operation | Time | Sizes (DER) |
|-----------|------|-------------|
| ML-KEM-768 keygen | 1.95 ms | pk 1206 B · sk 2498 B |
| ML-KEM-768 encap | 0.69 ms | ct 1088 B · ss 32 B |
| ML-KEM-768 decap | 0.35 ms | |
| ML-DSA-65 keygen | 0.71 ms | pk 1974 B · sk 4098 B |
| ML-DSA-65 sign | 3.83 ms | sig 3309 B |
| ML-DSA-65 verify | 0.52 ms | |
| SLH-DSA-SHAKE-256s keygen | 205 ms | pk 82 B · sk 150 B |
| SLH-DSA-SHAKE-256s sign | 2187 ms | sig 29792 B |
| SLH-DSA-SHAKE-256s verify | 3.25 ms | |
| KMAC256 (64 B out) | 2.8 µs/op | |

---

## Frequency map

| Symbol | Hz | Role |
|--------|-----|------|
| `0`–`9` | 500–1400 | Payload digits |
| sync A | 1800 | Frame lock |
| sync B | 2000 | Frame lock / end |
| gap | — | 320 samples silence |
| active | — | 1280 samples tone |

Mono PCM16 · 16 000 Hz · 1600 samples / symbol.

---

## Native ABI

```c
int snap_os_version(void);
int snap_os_ping(void);
int snap_os_station_encode(const char *id, const char *payload,
                           const char *out_path, size_t out_path_len);
int snap_os_station_decode(const char *wav_path,
                           char *out_buf, size_t out_buf_len);
```

```php
$rt->bridge->attachCdef(
    SnapOS\Kernel\NativeBridge::stationCdef(),
    getenv('SNAP_OS_LIB') ?: 'libsnap_os.so'
);
```

---

## Stack

Sodium · OpenSSL · Hash · FFI · GMP/BCMath when present.  
No cloud. No framework. No shell from the bridge.
