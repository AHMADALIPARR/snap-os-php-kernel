// strict
// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKitty West
// Status: RUNTIME

// Smoke test for the SnapOS\Kernel Hack backend, mirroring the
// PHP kernel suite's boot assertions. Throws on any failure so
// HHVM exits nonzero in CI.
<<__EntryPoint>>
function kernel_runtime_test_main(): void {
  include_once __DIR__.'/../autoload.hack';
  snapos_kernel_autoload();
  $rt = \SnapOS\Kernel\KernelRuntime::boot('7319');
  if ($rt->stationId() !== '7319') {
    throw new Exception('station id mismatch');
  }
  $found = false;
  foreach ($rt->ledger->records() as $r) {
    $payload = $r['payload'];
    if (($payload['event'] ?? null) === 'kernel_boot') {
      $found = true;
    }
  }
  if (!$found) {
    throw new Exception('kernel_boot ledger record missing');
  }
  echo "hack kernel_runtime: PASS\n";
}
