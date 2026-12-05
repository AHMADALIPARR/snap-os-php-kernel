<?php
// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKitty West
// Status: RUNTIME
declare(strict_types=1);

namespace SnapOs\PhpKernel\Vault;

/**
 * Local key custody, Ed25519 signatures, encrypted storage and identity management.
 * Uses libsodium primitives only. No external KMS or cloud.
 * Fail-closed on missing sodium.
 */
final class Vault
{
    private string $rootDir;
    private ?string $identitySeed = null; // 32-byte seed, zeroed on destroy

    public function __construct(string $rootDir)
    {
        if (!extension_loaded('sodium')) {
            throw new \RuntimeException('Vault requires sodium extension');
        }
        $this->rootDir = rtrim($rootDir, DIRECTORY_SEPARATOR);
        if (!is_dir($this->rootDir)) {
            if (!mkdir($this->rootDir, 0700, true) && !is_dir($this->rootDir)) {
                throw new \RuntimeException('Cannot create vault directory');
            }
        }
        // Ensure restrictive permissions
        @chmod($this->rootDir, 0700);
    }

    /**
     * Generate or load a long-term Ed25519 identity.
     * Seed is stored encrypted under a password-derived key (Argon2id).
     */
    public function createIdentity(string $password, string $label = 'default'): array
    {
        $seed = random_bytes(SODIUM_CRYPTO_SIGN_SEEDBYTES);
        $keypair = sodium_crypto_sign_seed_keypair($seed);
        $public = sodium_crypto_sign_publickey($keypair);
        $secret = sodium_crypto_sign_secretkey($keypair);

        $salt = random_bytes(SODIUM_CRYPTO_PWHASH_SALTBYTES);
        $key = sodium_crypto_pwhash(
            SODIUM_CRYPTO_SECRETBOX_KEYBYTES,
            $password,
            $salt,
            SODIUM_CRYPTO_PWHASH_OPSLIMIT_MODERATE,
            SODIUM_CRYPTO_PWHASH_MEMLIMIT_MODERATE
        );
        $nonce = random_bytes(SODIUM_CRYPTO_SECRETBOX_NONCEBYTES);
        $cipher = sodium_crypto_secretbox($seed, $nonce, $key);
        sodium_memzero($key);
        sodium_memzero($seed);

        $blob = [
            'version' => 1,
            'label' => $label,
            'public' => bin2hex($public),
            'salt' => bin2hex($salt),
            'nonce' => bin2hex($nonce),
            'cipher' => bin2hex($cipher),
            'created' => gmdate('c'),
        ];
        $path = $this->rootDir . '/identity-' . preg_replace('/[^a-z0-9_-]/i', '', $label) . '.json';
        if (file_put_contents($path, json_encode($blob, JSON_PRETTY_PRINT | JSON_THROW_ON_ERROR) . "\n", LOCK_EX) === false) {
            sodium_memzero($secret);
            throw new \RuntimeException('Failed to write identity');
        }
        @chmod($path, 0600);
        sodium_memzero($secret);

        return [
            'label' => $label,
            'public' => bin2hex($public),
            'path' => $path,
        ];
    }

    /**
     * Unlock identity and keep seed in memory for the lifetime of this Vault instance.
     */
    public function unlock(string $password, string $label = 'default'): string
    {
        $path = $this->rootDir . '/identity-' . preg_replace('/[^a-z0-9_-]/i', '', $label) . '.json';
        if (!is_file($path)) {
            throw new \RuntimeException('Identity not found');
        }
        $blob = json_decode(file_get_contents($path), true, 512, JSON_THROW_ON_ERROR);
        $salt = hex2bin($blob['salt']);
        $nonce = hex2bin($blob['nonce']);
        $cipher = hex2bin($blob['cipher']);
        $key = sodium_crypto_pwhash(
            SODIUM_CRYPTO_SECRETBOX_KEYBYTES,
            $password,
            $salt,
            SODIUM_CRYPTO_PWHASH_OPSLIMIT_MODERATE,
            SODIUM_CRYPTO_PWHASH_MEMLIMIT_MODERATE
        );
        $seed = sodium_crypto_secretbox_open($cipher, $nonce, $key);
        sodium_memzero($key);
        if ($seed === false) {
            throw new \RuntimeException('Identity unlock failed (wrong password or corrupted)');
        }
        $this->identitySeed = $seed;
        return $blob['public'];
    }

    public function isUnlocked(): bool
    {
        return $this->identitySeed !== null;
    }

    public function publicKey(): string
    {
        if ($this->identitySeed === null) {
            throw new \LogicException('Vault not unlocked');
        }
        $kp = sodium_crypto_sign_seed_keypair($this->identitySeed);
        $pk = sodium_crypto_sign_publickey($kp);
        sodium_memzero($kp);
        return bin2hex($pk);
    }

    public function sign(string $message): string
    {
        if ($this->identitySeed === null) {
            throw new \LogicException('Vault not unlocked');
        }
        $kp = sodium_crypto_sign_seed_keypair($this->identitySeed);
        $sk = sodium_crypto_sign_secretkey($kp);
        $sig = sodium_crypto_sign_detached($message, $sk);
        sodium_memzero($kp);
        sodium_memzero($sk);
        return bin2hex($sig);
    }

    public static function verify(string $message, string $signatureHex, string $publicHex): bool
    {
        $sig = hex2bin($signatureHex);
        $pk = hex2bin($publicHex);
        if ($sig === false || $pk === false || strlen($sig) !== SODIUM_CRYPTO_SIGN_BYTES || strlen($pk) !== SODIUM_CRYPTO_SIGN_PUBLICKEYBYTES) {
            return false;
        }
        return sodium_crypto_sign_verify_detached($sig, $message, $pk);
    }

    /**
     * Encrypt arbitrary data under a password (for local sealed storage).
     */
    public function seal(string $plaintext, string $password): string
    {
        $salt = random_bytes(SODIUM_CRYPTO_PWHASH_SALTBYTES);
        $key = sodium_crypto_pwhash(
            SODIUM_CRYPTO_SECRETBOX_KEYBYTES,
            $password,
            $salt,
            SODIUM_CRYPTO_PWHASH_OPSLIMIT_INTERACTIVE,
            SODIUM_CRYPTO_PWHASH_MEMLIMIT_INTERACTIVE
        );
        $nonce = random_bytes(SODIUM_CRYPTO_SECRETBOX_NONCEBYTES);
        $cipher = sodium_crypto_secretbox($plaintext, $nonce, $key);
        sodium_memzero($key);
        return 'SNAPSEAL1' . $salt . $nonce . $cipher;
    }

    public function open(string $blob, string $password): string
    {
        if (!str_starts_with($blob, 'SNAPSEAL1') || strlen($blob) < 9 + SODIUM_CRYPTO_PWHASH_SALTBYTES + SODIUM_CRYPTO_SECRETBOX_NONCEBYTES + SODIUM_CRYPTO_SECRETBOX_MACBYTES) {
            throw new \UnexpectedValueException('Invalid sealed blob');
        }
        $salt = substr($blob, 9, SODIUM_CRYPTO_PWHASH_SALTBYTES);
        $nonce = substr($blob, 9 + SODIUM_CRYPTO_PWHASH_SALTBYTES, SODIUM_CRYPTO_SECRETBOX_NONCEBYTES);
        $cipher = substr($blob, 9 + SODIUM_CRYPTO_PWHASH_SALTBYTES + SODIUM_CRYPTO_SECRETBOX_NONCEBYTES);
        $key = sodium_crypto_pwhash(
            SODIUM_CRYPTO_SECRETBOX_KEYBYTES,
            $password,
            $salt,
            SODIUM_CRYPTO_PWHASH_OPSLIMIT_INTERACTIVE,
            SODIUM_CRYPTO_PWHASH_MEMLIMIT_INTERACTIVE
        );
        $plain = sodium_crypto_secretbox_open($cipher, $nonce, $key);
        sodium_memzero($key);
        if ($plain === false) {
            throw new \UnexpectedValueException('Decryption failed');
        }
        return $plain;
    }

    public function __destruct()
    {
        if ($this->identitySeed !== null) {
            sodium_memzero($this->identitySeed);
            $this->identitySeed = null;
        }
    }

    private function __clone() {}
}
