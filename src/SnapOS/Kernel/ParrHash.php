<?php
// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKitty West
// Status: RUNTIME
declare(strict_types=1);

namespace SnapOS\Kernel;

final class ParrHash
{
    public static function digest(string $domain, string $payload): string
    {
        return hash('sha256', $domain . '|' . strlen($payload) . '|' . $payload);
    }

    public static function verify(string $domain, string $payload, string $expectedHex): bool
    {
        return hash_equals(self::digest($domain, $payload), strtolower($expectedHex));
    }
}
