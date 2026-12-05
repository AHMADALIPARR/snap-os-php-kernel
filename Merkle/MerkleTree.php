<?php
// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKitty West
// Status: RUNTIME
declare(strict_types=1);

namespace SnapOs\PhpKernel\Merkle;

use SnapOs\PhpKernel\ParrHash\ParrHash;

/**
 * Thin wrapper around ParrHash forest for explicit Merkle inclusion proofs.
 * Uses the same domain-separated SHA-256 construction.
 */
final class MerkleTree
{
    private string $data;
    private string $root;
    private array $leaves = [];
    private int $leafCount = 0;
    private int $totalBytes = 0;

    public function __construct(string $data)
    {
        $this->data = $data;
        [$this->totalBytes, $this->leafCount, $peaks, $this->leaves] = ParrHash::buildTree($data);
        $this->root = ParrHash::digest($data);
    }

    public function root(): string
    {
        return $this->root;
    }

    public function leafCount(): int
    {
        return $this->leafCount;
    }

    public function totalBytes(): int
    {
        return $this->totalBytes;
    }

    public function inclusionProof(int $index): ?array
    {
        return ParrHash::inclusionProof($this->data, $index);
    }

    public static function verifyProof(array $proof, string $expectedRoot): bool
    {
        return ParrHash::verifyInclusion($proof, $expectedRoot);
    }
}
