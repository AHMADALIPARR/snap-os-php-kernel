<?php
// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKitty West
// Status: RUNTIME
declare(strict_types=1);

namespace SnapOS\Kernel;

final class Vault
{
    /** @var array<string, array{iv: string, cipher: string, tag: string}> */
    private array $entries = [];

    public function store(string $keyId, string $secret, string $masterKey): void
    {
        $rawKey = hash('sha256', $masterKey, true);
        $iv = random_bytes(12);
        $tag = '';
        $cipher = openssl_encrypt($secret, 'aes-256-gcm', $rawKey, OPENSSL_RAW_DATA, $iv, $tag, $keyId);
        if ($cipher === false) {
            throw new \RuntimeException('Vault encryption failed');
        }
        $this->entries[$keyId] = ['iv' => $iv, 'cipher' => $cipher, 'tag' => $tag];
    }

    public function load(string $keyId, string $masterKey): ?string
    {
        if (!isset($this->entries[$keyId])) {
            return null;
        }
        $rawKey = hash('sha256', $masterKey, true);
        $rec = $this->entries[$keyId];
        $plain = openssl_decrypt($rec['cipher'], 'aes-256-gcm', $rawKey, OPENSSL_RAW_DATA, $rec['iv'], $rec['tag'], $keyId);
        return $plain === false ? null : $plain;
    }

    public function has(string $keyId): bool
    {
        return isset($this->entries[$keyId]);
    }

    /** @return list<string> */
    public function keys(): array
    {
        return array_keys($this->entries);
    }
}
