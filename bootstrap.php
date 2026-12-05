<?php
// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKitty West
// Status: RUNTIME
declare(strict_types=1);

/**
 * SNAP-OS PHP Sovereign Services Kernel — bootstrap
 *
 * Fail-closed dependency gate. No Laravel/Symfony/cloud.
 * Requires: PHP 8.1+ CLI, sodium, hash. GMP/BCMath/SQLite preferred for full MATH/LEDGER.
 */

namespace SnapOs\PhpKernel;

final class Bootstrap
{
    public const MIN_PHP = '8.1.0';
    public const REQUIRED_EXTENSIONS = ['sodium', 'hash', 'json', 'openssl'];
    public const OPTIONAL_EXTENSIONS = ['gmp', 'bcmath', 'sqlite3'];

    /** @var array<string,bool> */
    private static array $status = [];

    public static function boot(bool $strict = true): void
    {
        if (version_compare(PHP_VERSION, self::MIN_PHP, '<')) {
            self::fail('PHP ' . self::MIN_PHP . '+ required; found ' . PHP_VERSION);
        }
        if (PHP_INT_SIZE < 8) {
            self::fail('64-bit PHP required (PHP_INT_SIZE=' . PHP_INT_SIZE . ')');
        }
        if (PHP_SAPI !== 'cli' && PHP_SAPI !== 'phpdbg') {
            // Allow non-CLI for UI bridge, but log.
            fwrite(STDERR, "WARN: non-CLI SAPI " . PHP_SAPI . "\n");
        }

        foreach (self::REQUIRED_EXTENSIONS as $ext) {
            if (!extension_loaded($ext)) {
                self::fail("Required extension missing: $ext");
            }
            self::$status[$ext] = true;
        }
        foreach (self::OPTIONAL_EXTENSIONS as $ext) {
            self::$status[$ext] = extension_loaded($ext);
            if (!self::$status[$ext] && $strict) {
                fwrite(STDERR, "BLOCKED: optional extension $ext not loaded — related modules remain OPEN\n");
            }
        }
    }

    public static function has(string $ext): bool
    {
        return self::$status[$ext] ?? extension_loaded($ext);
    }

    public static function requireExt(string $ext): void
    {
        if (!self::has($ext)) {
            self::fail("Module requires extension: $ext (currently BLOCKED)");
        }
    }

    private static function fail(string $msg): never
    {
        fwrite(STDERR, "REJECT: $msg\n");
        exit(1);
    }
}

// Auto-load under SnapOs\PhpKernel
spl_autoload_register(static function (string $class): void {
    $prefix = 'SnapOs\\PhpKernel\\';
    if (!str_starts_with($class, $prefix)) {
        return;
    }
    $rel = substr($class, strlen($prefix));
    $path = __DIR__ . '/' . str_replace('\\', '/', $rel) . '.php';
    if (is_file($path)) {
        require_once $path;
    }
});

Bootstrap::boot(false);
