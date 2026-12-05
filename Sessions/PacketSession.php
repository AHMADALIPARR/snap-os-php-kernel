<?php
// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKitty West
// Status: RUNTIME
declare(strict_types=1);

namespace SnapOs\PhpKernel\Sessions;

/**
 * Ordered, local packet stream using sodium secretstream.
 * Create fresh endpoints for each session. No network.
 */
final class PacketSession
{
    public const MAX_PAYLOAD = 1048576;
    private const MAGIC = 'L74P';
    private const MAX_SEQ = 0x7fffffff;

    private string $state;
    private int $sequence = 0;
    private bool $closed = false;

    private function __construct(string $state, private readonly bool $sender)
    {
        $this->state = $state;
    }

    public static function sender(string $key): array
    {
        self::checkKey($key);
        [$state, $header] = sodium_crypto_secretstream_xchacha20poly1305_init_push($key);
        return [new self($state, true), $header];
    }

    public static function receiver(string $key, string $header): self
    {
        self::checkKey($key);
        if (strlen($header) !== SODIUM_CRYPTO_SECRETSTREAM_XCHACHA20POLY1305_HEADERBYTES) {
            throw new \InvalidArgumentException('Invalid stream header length');
        }
        return new self(sodium_crypto_secretstream_xchacha20poly1305_init_pull($header, $key), false);
    }

    private static function checkKey(string $key): void
    {
        if (strlen($key) !== SODIUM_CRYPTO_SECRETSTREAM_XCHACHA20POLY1305_KEYBYTES) {
            throw new \InvalidArgumentException('Invalid key length');
        }
    }

    private function ready(bool $sender): void
    {
        if ($this->closed || $this->sender !== $sender || $this->sequence > self::MAX_SEQ) {
            throw new \LogicException('Endpoint unavailable');
        }
    }

    public function sequence(): int
    {
        return $this->sequence;
    }

    public function isClosed(): bool
    {
        return $this->closed;
    }

    public function seal(string $payload, bool $final = false): string
    {
        $this->ready(true);
        if (strlen($payload) > self::MAX_PAYLOAD) {
            throw new \LengthException('Payload too large');
        }
        if ($this->sequence === self::MAX_SEQ && !$final) {
            throw new \LogicException('Last frame must close session');
        }
        $prefix = self::MAGIC . pack('NN', $this->sequence, strlen($payload));
        $tag = $final
            ? SODIUM_CRYPTO_SECRETSTREAM_XCHACHA20POLY1305_TAG_FINAL
            : SODIUM_CRYPTO_SECRETSTREAM_XCHACHA20POLY1305_TAG_REKEY;
        $next = $this->state;
        try {
            $cipher = sodium_crypto_secretstream_xchacha20poly1305_push($next, $payload, $prefix, $tag);
            $this->commit($next, $final);
            return $prefix . $cipher;
        } finally {
            sodium_memzero($next);
        }
    }

    /** Returns [payload, final]. Rejects without advancing receiver state. */
    public function open(string $packet): array
    {
        $this->ready(false);
        $overhead = 12 + SODIUM_CRYPTO_SECRETSTREAM_XCHACHA20POLY1305_ABYTES;
        if (strlen($packet) < $overhead || strlen($packet) > self::MAX_PAYLOAD + $overhead ||
            substr($packet, 0, 4) !== self::MAGIC) {
            throw new \UnexpectedValueException('Invalid frame');
        }
        $fields = unpack('Nseq/Nlen', substr($packet, 4, 8));
        if ($fields['seq'] !== $this->sequence || $fields['len'] !== strlen($packet) - $overhead) {
            throw new \UnexpectedValueException('Invalid sequence or length');
        }
        $next = $this->state;
        try {
            $result = sodium_crypto_secretstream_xchacha20poly1305_pull($next, substr($packet, 12), substr($packet, 0, 12));
            if ($result === false) {
                throw new \UnexpectedValueException('Authentication failed');
            }
            [$payload, $tag] = $result;
            $final = $tag === SODIUM_CRYPTO_SECRETSTREAM_XCHACHA20POLY1305_TAG_FINAL;
            if ((!$final && $tag !== SODIUM_CRYPTO_SECRETSTREAM_XCHACHA20POLY1305_TAG_REKEY) ||
                (!$final && $this->sequence === self::MAX_SEQ) || strlen($payload) !== $fields['len']) {
                sodium_memzero($payload);
                throw new \UnexpectedValueException('Invalid authenticated frame semantics');
            }
            $this->commit($next, $final);
            return [$payload, $final];
        } finally {
            sodium_memzero($next);
        }
    }

    private function commit(string $next, bool $final): void
    {
        sodium_memzero($this->state);
        $this->state = $final ? '' : $next;
        ++$this->sequence;
        $this->closed = $final;
    }

    public function __destruct()
    {
        if (isset($this->state)) {
            sodium_memzero($this->state);
        }
    }

    private function __clone() {}

    public function __serialize(): array
    {
        throw new \LogicException('Session export forbidden');
    }

    public function __unserialize(array $data): void
    {
        throw new \LogicException('Session import forbidden');
    }

    public function __debugInfo(): array
    {
        return ['sequence' => $this->sequence, 'closed' => $this->closed];
    }
}
