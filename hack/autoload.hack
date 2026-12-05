// strict
// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKitty West
// Status: RUNTIME

// Autoload for the SnapOS\Kernel Hack backend.
// Includes every kernel class in dependency order. The Hack
// typechecker resolves classes by scanning the project rooted
// at hack/.hhconfig; this function performs the runtime load.
function snapos_kernel_autoload(): void {
  include_once __DIR__.'/src/SnapOS/Kernel/Math.hack';
  include_once __DIR__.'/src/SnapOS/Kernel/ParrHash.hack';
  include_once __DIR__.'/src/SnapOS/Kernel/Vault.hack';
  include_once __DIR__.'/src/SnapOS/Kernel/Messaging.hack';
  include_once __DIR__.'/src/SnapOS/Kernel/Ledger.hack';
  include_once __DIR__.'/src/SnapOS/Kernel/Registry.hack';
  include_once __DIR__.'/src/SnapOS/Kernel/NativeBridge.hack';
  include_once __DIR__.'/src/SnapOS/Kernel/KernelRuntime.hack';
}
