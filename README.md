<!-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 -->
<!-- Copyright (C) 2026 SnapKitty West -->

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
