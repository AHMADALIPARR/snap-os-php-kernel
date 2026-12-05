<?php
// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKitty West
// Status: RUNTIME
declare(strict_types=1);

namespace SnapOS\Kernel;

final class Math
{
    public static function dot(array $a, array $b): float
    {
        if (count($a) !== count($b)) {
            throw new \InvalidArgumentException('Vector length mismatch');
        }
        $sum = 0.0;
        foreach ($a as $i => $val) {
            $sum += (float)$val * (float)$b[$i];
        }
        return $sum;
    }

    public static function l2Norm(array $v): float
    {
        return sqrt(self::dot($v, $v));
    }

    public static function clamp(float $x, float $lo, float $hi): float
    {
        return max($lo, min($hi, $x));
    }

    public static function lerp(float $a, float $b, float $t): float
    {
        return $a + ($b - $a) * self::clamp($t, 0.0, 1.0);
    }

    public static function modAdd(int $a, int $b, int $m): int
    {
        if ($m <= 0) {
            throw new \InvalidArgumentException('modulus must be positive');
        }
        $r = ($a % $m + $b % $m) % $m;
        return $r < 0 ? $r + $m : $r;
    }
}
