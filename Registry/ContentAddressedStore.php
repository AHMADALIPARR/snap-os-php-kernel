<?php
// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKitty West
// Status: RUNTIME
declare(strict_types=1);

namespace SnapOs\PhpKernel\Registry;

use SnapOs\PhpKernel\ParrHash\ParrHash;

/**
 * Content-addressed artifact storage and integrity verification.
 * Objects stored by PARRHASH digest under a local root.
 */
final class ContentAddressedStore
{
    private string $root;

    public function __construct(string $root)
    {
        $this->root = rtrim($root, DIRECTORY_SEPARATOR);
        if (!is_dir($this->root) && !mkdir($this->root, 0700, true) && !is_dir($this->root)) {
            throw new \RuntimeException('Cannot create registry root');
        }
        @chmod($this->root, 0700);
    }

    /** Put bytes; returns PARRHASH digest (hex). */
    public function put(string $bytes): string
    {
        $digest = ParrHash::digest($bytes);
        $path = $this->objectPath($digest);
        $dir = dirname($path);
        if (!is_dir($dir) && !mkdir($dir, 0700, true) && !is_dir($dir)) {
            throw new \RuntimeException('Cannot create object directory');
        }
        if (!is_file($path)) {
            if (file_put_contents($path, $bytes, LOCK_EX) !== strlen($bytes)) {
                throw new \RuntimeException('Write failed');
            }
            @chmod($path, 0600);
        } else {
            // Verify existing
            if (!hash_equals($digest, ParrHash::file($path))) {
                throw new \RuntimeException('Collision or corruption detected');
            }
        }
        return $digest;
    }

    public function putFile(string $filePath): string
    {
        if (!is_file($filePath)) {
            throw new \RuntimeException('Not a file');
        }
        $digest = ParrHash::file($filePath);
        $path = $this->objectPath($digest);
        $dir = dirname($path);
        if (!is_dir($dir) && !mkdir($dir, 0700, true) && !is_dir($dir)) {
            throw new \RuntimeException('Cannot create object directory');
        }
        if (!is_file($path)) {
            if (!copy($filePath, $path)) {
                throw new \RuntimeException('Copy failed');
            }
            @chmod($path, 0600);
        }
        return $digest;
    }

    public function get(string $digest): ?string
    {
        $path = $this->objectPath($digest);
        if (!is_file($path)) {
            return null;
        }
        $data = file_get_contents($path);
        if ($data === false || !hash_equals($digest, ParrHash::digest($data))) {
            throw new \RuntimeException('Integrity failure on read');
        }
        return $data;
    }

    public function has(string $digest): bool
    {
        return is_file($this->objectPath($digest));
    }

    public function verify(string $digest): bool
    {
        $path = $this->objectPath($digest);
        if (!is_file($path)) {
            return false;
        }
        return hash_equals($digest, ParrHash::file($path));
    }

    private function objectPath(string $digest): string
    {
        if (!preg_match('/^[0-9a-f]{64}$/', $digest)) {
            throw new \InvalidArgumentException('Invalid digest');
        }
        return $this->root . '/' . substr($digest, 0, 2) . '/' . substr($digest, 2);
    }
}
