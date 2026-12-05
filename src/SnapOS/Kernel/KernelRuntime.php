<?php
// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKitty West
// Status: RUNTIME
declare(strict_types=1);

namespace SnapOS\Kernel;

final class KernelRuntime
{
    public function __construct(
        public readonly Vault $vault,
        public readonly Messaging $messaging,
        public readonly Ledger $ledger,
        public readonly Registry $registry,
        public readonly NativeBridge $bridge,
    ) {}

    public static function boot(string $stationId = '7319'): self
    {
        $vault = new Vault();
        $messaging = new Messaging();
        $ledger = new Ledger();
        $registry = new Registry();
        $bridge = new NativeBridge();

        $subsystems = [
            'PARRHASH', 'Vault', 'Messaging', 'Ledger', 'Registry', 'Math', 'NativeBridge',
        ];
        foreach ($subsystems as $sub) {
            $registry->register($sub, "snapos://kernel/{$stationId}/{$sub}");
        }

        $ledger->append([
            'event' => 'kernel_boot',
            'station' => $stationId,
            'subsystems' => $subsystems,
        ]);

        return new self($vault, $messaging, $ledger, $registry, $bridge);
    }

    public function stationId(): ?string
    {
        $recs = $this->ledger->records();
        foreach ($recs as $r) {
            if (($r['payload']['event'] ?? '') === 'kernel_boot') {
                return (string)($r['payload']['station'] ?? null);
            }
        }
        return null;
    }
}
