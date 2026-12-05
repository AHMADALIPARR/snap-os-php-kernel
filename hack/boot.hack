// strict
// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKitty West
// Status: RUNTIME

// Entry point for the SnapOS\Kernel Hack backend.
// Boots the kernel for station 7319 and fails closed if the
// boot ledger record does not carry the station id.
<<__EntryPoint>>
function boot_main(): void {
  include_once __DIR__.'/autoload.hack';
  snapos_kernel_autoload();
  $rt = \SnapOS\Kernel\KernelRuntime::boot('7319');
  $station = $rt->stationId();
  if ($station === null) {
    throw new Exception('kernel boot record missing station id');
  }
  echo 'SNAP-OS Hack kernel booted station '.$station."\n";
}
