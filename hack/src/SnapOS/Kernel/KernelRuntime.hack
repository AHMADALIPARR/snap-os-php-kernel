<?hh // strict
// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKitty West
// Status: RUNTIME

namespace SnapOS\Kernel;

final class KernelRuntime {
  public function __construct(
    public Vault $vault,
    public Messaging $messaging,
    public Ledger $ledger,
    public Registry $registry,
    public NativeBridge $bridge,
  ) {}

  public static function boot(string $stationId = '7319'): this {
    $vault = new Vault();
    $messaging = new Messaging();
    $ledger = new Ledger();
    $registry = new Registry();
    $bridge = new NativeBridge();

    $subsystems = vec[
      'PARRHASH', 'Vault', 'Messaging', 'Ledger', 'Registry', 'Math', 'NativeBridge',
    ];
    foreach ($subsystems as $sub) {
      $registry->register($sub, "snapos://kernel/{$stationId}/{$sub}");
    }

    $ledger->append(dict[
      'event' => 'kernel_boot',
      'station' => $stationId,
      'subsystems' => $subsystems,
    ]);

    return new self($vault, $messaging, $ledger, $registry, $bridge);
  }

  public function stationId(): ?string {
    foreach ($this->ledger->records() as $r) {
      $payload = $r['payload'];
      if (($payload['event'] ?? null) === 'kernel_boot') {
        $s = $payload['station'] ?? null;
        return $s === null ? null : (string)$s;
      }
    }
    return null;
  }
}
