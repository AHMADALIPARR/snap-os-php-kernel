// strict
// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKitty West
// Status: RUNTIME

namespace SnapOS\Kernel;

final class Ledger {
  private vec<shape(
    'seq' => int,
    'prev_hash' => string,
    'entry_hash' => string,
    'payload' => dict<string, mixed>,
  )> $chain = vec[];

  public function append(dict<string, mixed> $payload): shape(
    'seq' => int,
    'prev_hash' => string,
    'entry_hash' => string,
    'payload' => dict<string, mixed>,
  ) {
    $seq = \count($this->chain) + 1;
    $prevHash = $this->chain === vec[]
      ? \str_repeat('0', 64)
      : $this->chain[\count($this->chain) - 1]['entry_hash'];
    $encoded = \json_encode($payload);
    if ($encoded === false) {
      throw new \RuntimeException('ledger payload encode failed');
    }
    $entryHash = ParrHash::digest("ledger:{$seq}", $prevHash.'|'.$encoded);
    $record = shape(
      'seq' => $seq,
      'prev_hash' => $prevHash,
      'entry_hash' => $entryHash,
      'payload' => $payload,
    );
    $this->chain[] = $record;
    return $record;
  }

  public function verifyChain(): bool {
    $expectedPrev = \str_repeat('0', 64);
    foreach ($this->chain as $idx => $rec) {
      if ($rec['seq'] !== $idx + 1 || $rec['prev_hash'] !== $expectedPrev) {
        return false;
      }
      $encoded = \json_encode($rec['payload']);
      if ($encoded === false) {
        return false;
      }
      if (!ParrHash::verify("ledger:{$rec['seq']}", $expectedPrev.'|'.$encoded, $rec['entry_hash'])) {
        return false;
      }
      $expectedPrev = $rec['entry_hash'];
    }
    return true;
  }

  public function length(): int {
    return \count($this->chain);
  }

  public function records(): vec<shape(
    'seq' => int,
    'prev_hash' => string,
    'entry_hash' => string,
    'payload' => dict<string, mixed>,
  )> {
    return $this->chain;
  }

  public function lastHash(): string {
    if ($this->chain === vec[]) {
      return \str_repeat('0', 64);
    }
    return $this->chain[\count($this->chain) - 1]['entry_hash'];
  }
}
