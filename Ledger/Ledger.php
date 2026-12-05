<?php
// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKitty West
// Status: RUNTIME
declare(strict_types=1);

namespace SnapOs\PhpKernel\Ledger;

use SnapOs\PhpKernel\ParrHash\ParrHash;
use SnapOs\PhpKernel\Vault\Vault;

/**
 * Append-only, hash-chained audit records with signed checkpoints.
 * Does NOT claim physical immutability from hash chaining alone.
 * Independent verification is supported by replaying the chain.
 */
final class Ledger
{
    private string $path;
    private ?Vault $vault;

    public function __construct(string $path, ?Vault $vault = null)
    {
        $this->path = $path;
        $this->vault = $vault;
        $dir = dirname($path);
        if (!is_dir($dir) && !mkdir($dir, 0700, true) && !is_dir($dir)) {
            throw new \RuntimeException('Cannot create ledger directory');
        }
        if (!is_file($path)) {
            $genesis = [
                'index' => 0,
                'prev' => str_repeat('0', 64),
                'ts' => gmdate('c'),
                'type' => 'genesis',
                'body' => ['note' => 'SNAP-OS ledger genesis'],
                'hash' => null,
            ];
            $genesis['hash'] = $this->recordHash($genesis);
            file_put_contents($path, json_encode($genesis) . "\n", LOCK_EX);
            @chmod($path, 0600);
        }
    }

    public function append(string $type, array $body): array
    {
        $prev = $this->lastRecord();
        $rec = [
            'index' => $prev['index'] + 1,
            'prev' => $prev['hash'],
            'ts' => gmdate('c'),
            'type' => $type,
            'body' => $body,
            'hash' => null,
        ];
        $rec['hash'] = $this->recordHash($rec);
        $line = json_encode($rec, JSON_THROW_ON_ERROR) . "\n";
        if (file_put_contents($this->path, $line, FILE_APPEND | LOCK_EX) === false) {
            throw new \RuntimeException('Append failed');
        }
        return $rec;
    }

    public function checkpoint(string $note = ''): array
    {
        $last = $this->lastRecord();
        $body = [
            'note' => $note,
            'last_index' => $last['index'],
            'last_hash' => $last['hash'],
            'chain_digest' => $this->chainDigest(),
        ];
        $cp = $this->append('checkpoint', $body);
        if ($this->vault !== null && $this->vault->isUnlocked()) {
            $sig = $this->vault->sign($cp['hash']);
            $this->append('signature', [
                'target_index' => $cp['index'],
                'target_hash' => $cp['hash'],
                'public' => $this->vault->publicKey(),
                'signature' => $sig,
            ]);
        }
        return $cp;
    }

    public function verify(): array
    {
        $errors = [];
        $prevHash = str_repeat('0', 64);
        $index = -1;
        $fh = fopen($this->path, 'rb');
        if ($fh === false) {
            return ['ok' => false, 'errors' => ['cannot open ledger']];
        }
        try {
            while (($line = fgets($fh)) !== false) {
                $line = rtrim($line, "\r\n");
                if ($line === '') {
                    continue;
                }
                $rec = json_decode($line, true);
                if (!is_array($rec) || !isset($rec['index'], $rec['prev'], $rec['hash'])) {
                    $errors[] = "malformed record after index $index";
                    break;
                }
                if ($rec['index'] !== $index + 1) {
                    $errors[] = "index gap at {$rec['index']}";
                }
                if (!hash_equals($rec['prev'], $prevHash)) {
                    $errors[] = "prev hash mismatch at index {$rec['index']}";
                }
                $computed = $this->recordHash($rec);
                if (!hash_equals($rec['hash'], $computed)) {
                    $errors[] = "record hash mismatch at index {$rec['index']}";
                }
                $prevHash = $rec['hash'];
                $index = $rec['index'];
            }
        } finally {
            fclose($fh);
        }
        return [
            'ok' => $errors === [],
            'last_index' => $index,
            'last_hash' => $prevHash,
            'errors' => $errors,
        ];
    }

    public function chainDigest(): string
    {
        // Hash the entire file content for a compact chain fingerprint.
        return ParrHash::file($this->path);
    }

    public function lastRecord(): array
    {
        $lines = file($this->path, FILE_IGNORE_NEW_LINES | FILE_SKIP_EMPTY_LINES);
        if ($lines === false || $lines === []) {
            throw new \RuntimeException('Empty ledger');
        }
        return json_decode(end($lines), true, 512, JSON_THROW_ON_ERROR);
    }

    private function recordHash(array $rec): string
    {
        $copy = $rec;
        unset($copy['hash']);
        $canonical = json_encode($copy, JSON_UNESCAPED_SLASHES | JSON_THROW_ON_ERROR);
        return hash('sha256', 'SNAP-LEDGER-V1' . $canonical);
    }
}
