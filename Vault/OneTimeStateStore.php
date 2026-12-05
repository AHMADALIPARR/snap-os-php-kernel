<?php
// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKitty West
// Status: RUNTIME-UNVERIFIED
declare(strict_types=1);

namespace SnapOs\PhpKernel\Vault;

/**
 * Durable one-time signing state.
 *
 * Implements the formal state machine in
 * formal/coq/OneTimeState.v / formal/lean/OneTimeState.lean:
 * Unused -> Committed -> Used, with Corrupt failing closed.
 * Commit is persisted atomically (write temp file, fsync,
 * rename, fsync directory) BEFORE any signature is emitted;
 * a crash after commit recovers as Used, never as Unused.
 * There is no in-memory fallback: missing, unreadable or
 * malformed state throws instead of defaulting to ready.
 *
 * Concurrency: an exclusive flock on the state file serializes
 * transitions across processes.
 */
final class OneTimeStateStore
{
    public const UNUSED = 'unused';
    public const COMMITTED = 'committed';
    public const USED = 'used';

    private string $path;

    public function __construct(string $path)
    {
        $this->path = $path;
    }

    /** Initialize a fresh Unused state. Refuses to overwrite. */
    public function initialize(): void
    {
        $this->withLock(function (): void {
            if (file_exists($this->path)) {
                throw new \RuntimeException(
                    'OneTimeStateStore: state already exists'
                );
            }
            $this->persist(self::UNUSED);
        });
    }

    public function state(): string
    {
        return $this->withLock(fn (): string => $this->read());
    }

    /**
     * Crash recovery: Committed recovers as Used (consumed),
     * Used stays Used, Unused stays Unused. Corrupt throws.
     */
    public function recover(): string
    {
        return $this->withLock(function (): string {
            $state = $this->read();
            if ($state === self::COMMITTED) {
                $this->persist(self::USED);
                return self::USED;
            }
            return $state;
        });
    }

    /**
     * Consume the one-time material exactly once.
     *
     * Persists Committed durably, then invokes $emit (the
     * signing operation), then persists Used. If $emit throws
     * or the process crashes after commit, the state remains
     * Committed and recovery marks it Used: the material can
     * never sign twice. Any state other than Unused throws
     * before $emit is invoked.
     *
     * @template T
     * @param callable(): T $emit
     * @return T
     */
    public function consume(callable $emit): mixed
    {
        return $this->withLock(function () use ($emit): mixed {
            $state = $this->read();
            if ($state !== self::UNUSED) {
                throw new \RuntimeException(
                    'OneTimeStateStore: material not unused ('
                    . $state . ')'
                );
            }
            $this->persist(self::COMMITTED);
            $result = $emit();
            $this->persist(self::USED);
            return $result;
        });
    }

    private function read(): string
    {
        if (!is_file($this->path)) {
            throw new \RuntimeException(
                'OneTimeStateStore: state file missing'
            );
        }
        $raw = file_get_contents($this->path);
        if ($raw === false) {
            throw new \RuntimeException(
                'OneTimeStateStore: state file unreadable'
            );
        }
        $state = trim($raw);
        if (!in_array(
            $state,
            [self::UNUSED, self::COMMITTED, self::USED],
            true
        )) {
            throw new \RuntimeException(
                'OneTimeStateStore: corrupt state'
            );
        }
        return $state;
    }

    /** Atomic durable write: temp file, fsync, rename, dir fsync. */
    private function persist(string $state): void
    {
        $dir = dirname($this->path);
        $tmp = $this->path . '.tmp.' . getmypid();
        $fh = fopen($tmp, 'wb');
        if ($fh === false) {
            throw new \RuntimeException(
                'OneTimeStateStore: cannot open temp state'
            );
        }
        try {
            if (fwrite($fh, $state . "\n") === false
                || !fflush($fh)
                || !fsync($fh)) {
                throw new \RuntimeException(
                    'OneTimeStateStore: state write failed'
                );
            }
        } finally {
            fclose($fh);
        }
        if (!rename($tmp, $this->path)) {
            @unlink($tmp);
            throw new \RuntimeException(
                'OneTimeStateStore: state rename failed'
            );
        }
        $dh = fopen($dir, 'rb');
        if ($dh !== false) {
            fsync($dh);
            fclose($dh);
        }
    }

    private function withLock(callable $fn): mixed
    {
        $lockPath = $this->path . '.lock';
        $lh = fopen($lockPath, 'cb');
        if ($lh === false) {
            throw new \RuntimeException(
                'OneTimeStateStore: cannot open lock file'
            );
        }
        try {
            if (!flock($lh, LOCK_EX)) {
                throw new \RuntimeException(
                    'OneTimeStateStore: cannot acquire lock'
                );
            }
            try {
                return $fn();
            } finally {
                flock($lh, LOCK_UN);
            }
        } finally {
            fclose($lh);
        }
    }
}
