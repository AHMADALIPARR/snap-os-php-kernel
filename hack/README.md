# Hack backend — full SnapOS\Kernel surface

Parallel implementation of the kernel modules in strict Hack.

```
hack/src/SnapOS/Kernel/
  ParrHash.hack
  Vault.hack
  Messaging.hack
  Ledger.hack
  Registry.hack
  Math.hack
  NativeBridge.hack
  KernelRuntime.hack
```

Wire matches the PHP `src/SnapOS/Kernel/` tree: same domains, same AES-GCM vault, same ledger chain, same registry URIs, same station CDEF.

Boot:

```hack
$rt = KernelRuntime::boot('7319');
```

Requires HHVM with openssl/hash. Same station ABI as PHP NativeBridge for shared `.so` hooks.
