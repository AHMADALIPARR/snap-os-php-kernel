<?php
// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKitty West
// Status: RUNTIME
declare(strict_types=1);

namespace SnapOs\PhpKernel\Messaging;

use SnapOs\PhpKernel\Sessions\PacketSession;
use SnapOs\PhpKernel\ParrHash\ParrHash;

/**
 * Local authenticated messaging with persistent inboxes/outboxes,
 * attachment validation and explicit session lifecycle.
 * No network transport; messages are stored under a root directory.
 */
final class MessagingEngine
{
    private string $root;
    private string $inboxDir;
    private string $outboxDir;
    private string $attachDir;

    public function __construct(string $root)
    {
        $this->root = rtrim($root, DIRECTORY_SEPARATOR);
        $this->inboxDir = $this->root . '/inbox';
        $this->outboxDir = $this->root . '/outbox';
        $this->attachDir = $this->root . '/attachments';
        foreach ([$this->inboxDir, $this->outboxDir, $this->attachDir] as $d) {
            if (!is_dir($d) && !mkdir($d, 0700, true) && !is_dir($d)) {
                throw new \RuntimeException("Cannot create $d");
            }
            @chmod($d, 0700);
        }
    }

    /**
     * Create a new session key and store the sender side header for later resume.
     * Returns [session_id, key_hex, header_hex]
     */
    public function createSession(): array
    {
        $key = sodium_crypto_secretstream_xchacha20poly1305_keygen();
        [$sender, $header] = PacketSession::sender($key);
        $id = bin2hex(random_bytes(16));
        $meta = [
            'id' => $id,
            'created' => gmdate('c'),
            'header' => bin2hex($header),
            'sequence' => 0,
            'closed' => false,
        ];
        $this->writeJson($this->outboxDir . "/session-$id.json", $meta);
        // Keep key only in memory for this call; caller must protect it.
        return [$id, bin2hex($key), bin2hex($header)];
    }

    /**
     * Seal a message into the outbox under an existing session.
     * Attachment path is optional; content is hashed and copied under attachments/.
     */
    public function send(string $sessionId, string $keyHex, string $payload, ?string $attachmentPath = null, bool $final = false): array
    {
        $key = hex2bin($keyHex);
        if ($key === false || strlen($key) !== SODIUM_CRYPTO_SECRETSTREAM_XCHACHA20POLY1305_KEYBYTES) {
            throw new \InvalidArgumentException('Bad key');
        }
        $metaPath = $this->outboxDir . "/session-$sessionId.json";
        if (!is_file($metaPath)) {
            throw new \RuntimeException('Unknown session');
        }
        $meta = $this->readJson($metaPath);
        if ($meta['closed']) {
            throw new \LogicException('Session already closed');
        }

        $attachMeta = null;
        if ($attachmentPath !== null) {
            if (!is_file($attachmentPath)) {
                throw new \RuntimeException('Attachment not found');
            }
            $hash = ParrHash::file($attachmentPath);
            $dest = $this->attachDir . '/' . $hash;
            if (!is_file($dest)) {
                if (!copy($attachmentPath, $dest)) {
                    throw new \RuntimeException('Failed to store attachment');
                }
                @chmod($dest, 0600);
            }
            $attachMeta = [
                'parrhash' => $hash,
                'size' => filesize($attachmentPath),
                'name' => basename($attachmentPath),
            ];
        }

        // For persistent sessions we re-init from header each time (stateless resume).
        // Full state continuity would require serializing secretstream state (not exposed).
        // This design treats each send as a fresh stream for the message envelope.
        [$sender, $header] = PacketSession::sender($key);
        $envelope = [
            'session' => $sessionId,
            'payload' => base64_encode($payload),
            'attachment' => $attachMeta,
            'ts' => gmdate('c'),
        ];
        $plain = json_encode($envelope, JSON_THROW_ON_ERROR);
        $packet = $sender->seal($plain, $final);
        sodium_memzero($key);

        $msgId = bin2hex(random_bytes(12));
        $record = [
            'id' => $msgId,
            'session' => $sessionId,
            'header' => bin2hex($header),
            'packet' => bin2hex($packet),
            'final' => $final,
            'created' => gmdate('c'),
        ];
        $this->writeJson($this->outboxDir . "/msg-$msgId.json", $record);
        $meta['sequence'] = ($meta['sequence'] ?? 0) + 1;
        $meta['closed'] = $final;
        $this->writeJson($metaPath, $meta);

        return ['message_id' => $msgId, 'session' => $sessionId, 'final' => $final];
    }

    /**
     * Receive and authenticate a packet into the inbox.
     */
    public function receive(string $keyHex, string $headerHex, string $packetHex): array
    {
        $key = hex2bin($keyHex);
        $header = hex2bin($headerHex);
        $packet = hex2bin($packetHex);
        if ($key === false || $header === false || $packet === false) {
            throw new \InvalidArgumentException('Bad hex');
        }
        $receiver = PacketSession::receiver($key, $header);
        [$plain, $final] = $receiver->open($packet);
        sodium_memzero($key);
        $envelope = json_decode($plain, true, 512, JSON_THROW_ON_ERROR);
        $msgId = bin2hex(random_bytes(12));
        $record = [
            'id' => $msgId,
            'session' => $envelope['session'] ?? null,
            'payload' => $envelope['payload'] ?? null,
            'attachment' => $envelope['attachment'] ?? null,
            'final' => $final,
            'received' => gmdate('c'),
        ];
        $this->writeJson($this->inboxDir . "/msg-$msgId.json", $record);
        return $record;
    }

    public function listInbox(): array
    {
        return $this->listDir($this->inboxDir, 'msg-');
    }

    public function listOutbox(): array
    {
        return $this->listDir($this->outboxDir, 'msg-');
    }

    public function validateAttachment(string $parrhash): bool
    {
        $path = $this->attachDir . '/' . $parrhash;
        if (!is_file($path)) {
            return false;
        }
        return hash_equals($parrhash, ParrHash::file($path));
    }

    private function listDir(string $dir, string $prefix): array
    {
        $out = [];
        foreach (glob($dir . '/' . $prefix . '*.json') ?: [] as $f) {
            $out[] = $this->readJson($f);
        }
        usort($out, fn($a, $b) => strcmp($a['created'] ?? $a['received'] ?? '', $b['created'] ?? $b['received'] ?? ''));
        return $out;
    }

    private function writeJson(string $path, array $data): void
    {
        if (file_put_contents($path, json_encode($data, JSON_PRETTY_PRINT | JSON_THROW_ON_ERROR) . "\n", LOCK_EX) === false) {
            throw new \RuntimeException("Write failed: $path");
        }
        @chmod($path, 0600);
    }

    private function readJson(string $path): array
    {
        return json_decode(file_get_contents($path), true, 512, JSON_THROW_ON_ERROR);
    }
}
