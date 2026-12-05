<?php
// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKitty West
// Status: RUNTIME
declare(strict_types=1);

namespace SnapOs\PhpKernel\Mathematics;

/**
 * Arbitrary-precision modular arithmetic.
 * Prefer GMP when available; fall back to BCMath.
 */
final class Modular
{
    public static function available(): string
    {
        if (extension_loaded('gmp')) {
            return 'gmp';
        }
        if (extension_loaded('bcmath')) {
            return 'bcmath';
        }
        return 'none';
    }

    public static function requireBackend(): void
    {
        if (self::available() === 'none') {
            throw new \RuntimeException('MATH requires gmp or bcmath extension');
        }
    }

    /** (a + b) mod m */
    public static function add(string $a, string $b, string $m): string
    {
        self::requireBackend();
        if (extension_loaded('gmp')) {
            return gmp_strval(gmp_mod(gmp_add($a, $b), $m));
        }
        return bcmod(bcadd($a, $b, 0), $m, 0);
    }

    /** (a * b) mod m */
    public static function mul(string $a, string $b, string $m): string
    {
        self::requireBackend();
        if (extension_loaded('gmp')) {
            return gmp_strval(gmp_mod(gmp_mul($a, $b), $m));
        }
        return bcmod(bcmul($a, $b, 0), $m, 0);
    }

    /** (a - b) mod m */
    public static function sub(string $a, string $b, string $m): string
    {
        self::requireBackend();
        if (extension_loaded('gmp')) {
            return gmp_strval(gmp_mod(gmp_sub($a, $b), $m));
        }
        $r = bcmod(bcsub($a, $b, 0), $m, 0);
        if (bccomp($r, '0', 0) < 0) {
            $r = bcadd($r, $m, 0);
        }
        return $r;
    }

    /** a^e mod m (binary exponentiation) */
    public static function pow(string $a, string $e, string $m): string
    {
        self::requireBackend();
        if (extension_loaded('gmp')) {
            return gmp_strval(gmp_powm($a, $e, $m));
        }
        $result = '1';
        $base = bcmod($a, $m, 0);
        $exp = $e;
        while (bccomp($exp, '0', 0) > 0) {
            if (bcmod($exp, '2', 0) === '1') {
                $result = bcmod(bcmul($result, $base, 0), $m, 0);
            }
            $base = bcmod(bcmul($base, $base, 0), $m, 0);
            $exp = bcdiv($exp, '2', 0);
        }
        return $result;
    }

    /** Modular inverse via extended Euclidean (returns null if not invertible) */
    public static function inv(string $a, string $m): ?string
    {
        self::requireBackend();
        if (extension_loaded('gmp')) {
            $g = gmp_gcdext($a, $m);
            if (gmp_cmp($g['g'], 1) !== 0) {
                return null;
            }
            $inv = gmp_mod($g['s'], $m);
            if (gmp_cmp($inv, 0) < 0) {
                $inv = gmp_add($inv, $m);
            }
            return gmp_strval($inv);
        }
        $old_r = $a;
        $r = $m;
        $old_s = '1';
        $s = '0';
        while (bccomp($r, '0', 0) !== 0) {
            $q = bcdiv($old_r, $r, 0);
            [$old_r, $r] = [$r, bcsub($old_r, bcmul($q, $r, 0), 0)];
            [$old_s, $s] = [$s, bcsub($old_s, bcmul($q, $s, 0), 0)];
        }
        if (bccomp($old_r, '1', 0) !== 0) {
            return null;
        }
        if (bccomp($old_s, '0', 0) < 0) {
            $old_s = bcadd($old_s, $m, 0);
        }
        return $old_s;
    }
}
