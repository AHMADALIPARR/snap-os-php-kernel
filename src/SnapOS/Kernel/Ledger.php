<?php
// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKitty West
// Status: RUNTIME
declare(strict_types=1);

namespace SnapOS\Kernel;

final class Ledger
{
    /** @var list<array{seq: int, prev_hash: string, entry_hash: string, payload: array<string, mixed>}> */
    private array $chain = [];

    /** @param array<string, mixed> $payload */
    public function append(array $payload): array
    {
        $seq = count($this->chain) + 1;
        $prevHash = $this->chain === []
            ? str_repeat('0', 64)
            : $this->chain[count($this->chain) - 1]['entry_hash'];
        $encoded = json_encode($payload, JSON_THROW_ON_ERROR);
        $entryHash = ParrHash::digest("ledger:{$seq}", $prevHash . '|' . $encoded);
        $record = [
            'seq' => $seq,
            'prev_hash' => $prevHash,
            'entry_hash' => $entryHash,
            'payload' => $payload,
        ];
        $this->chain[] = $record;
        return $record;
    }

    public function verifyChain(): bool
    {
        $expectedPrev = str_repeat('0', 64);
        foreach ($this->chain as $idx => $rec) {
            if ($rec['seq'] !== $idx + 1 || $rec['prev_hash'] !== $expectedPrev) {
                return false;
            }
            $encoded = json_encode($rec['payload'], JSON_THROW_ON_ERROR);
            if (!ParrHash::verify("ledger:{$rec['seq']}", $expectedPrev . '|' . $encoded, $rec['entry_hash'])) {
                return false;
            }
            $expectedPrev = $rec['entry_hash'];
        }
        return true;
    }

    public function length(): int
    {
        return count($this->chain);
    }

    /** @return list<array{seq: int, prev_hash: string, entry_hash: string, payload: array<string, mixed>}> */
    public function records(): array
    {
        return $this->chain;
    }

    public function lastHash(): string
    {
        if ($this->chain === []) {
            return str_repeat('0', 64);
        }
        return $this->chain[count($this->chain) - 1]['entry_hash'];
    }
}
