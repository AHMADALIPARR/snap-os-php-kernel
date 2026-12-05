<?php
// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKitty West
// Status: RUNTIME
declare(strict_types=1);

namespace SnapOS\Kernel;

final class Registry
{
    /** @var array<string, array{target: string, meta: array<string, string>}> */
    private array $services = [];

    /** @param array<string, string> $meta */
    public function register(string $name, string $target, array $meta = []): void
    {
        $this->services[$name] = ['target' => $target, 'meta' => $meta];
    }

    /** @return array{target: string, meta: array<string, string>}|null */
    public function resolve(string $name): ?array
    {
        return $this->services[$name] ?? null;
    }

    /** @return array<string, array{target: string, meta: array<string, string>}> */
    public function all(): array
    {
        return $this->services;
    }

    public function has(string $name): bool
    {
        return isset($this->services[$name]);
    }
}
