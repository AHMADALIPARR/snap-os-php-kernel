<?php
// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKitty West
// Status: RUNTIME-UNVERIFIED
declare(strict_types=1);

namespace SnapOs\PhpKernel\Vault;

/**
 * Standardized post-quantum backend binding.
 *
 * Single boundary module over the native OpenSSL 3.5 provider
 * (native/pqc_backend.c): ML-KEM-768 (FIPS 203) session
 * establishment, ML-DSA-65 (FIPS 204) signatures,
 * SLH-DSA-SHAKE-256s (FIPS 205) root identity, KMAC256
 * (SP 800-185), AES-256-GCM (SP 800-38D), SHA3-512 (FIPS 202).
 *
 * Fail-closed: construction throws when the native library is
 * absent or any standardized algorithm is unavailable; every
 * operation throws on backend error. There is no fallback to
 * classical algorithms and no silent downgrade path. Ed25519
 * in Vault remains classical-compatibility only.
 */
final class PqcBackend
{
    public const ALG_ML_KEM_768 = 1;
    public const ALG_ML_DSA_65 = 2;
    public const ALG_SLH_DSA_SHAKE_256S = 3;

    public const PROTOCOL_VERSION = 1;

    private \FFI $ffi;

    public function __construct(string $libraryPath)
    {
        if (!extension_loaded('ffi')) {
            throw new \RuntimeException('PqcBackend: FFI extension missing');
        }
        if (!is_file($libraryPath)) {
            throw new \RuntimeException('PqcBackend: native library missing');
        }
        $this->ffi = \FFI::cdef(
            <<<'CDEF'
            int snap_pqc_available(void);
            int snap_keygen(int alg_id, unsigned char *pk_der, size_t *pk_len,
                            unsigned char *sk_der, size_t *sk_len);
            int snap_mlkem_encap(const unsigned char *pk_der, size_t pk_len,
                                 unsigned char *ct, size_t *ct_len,
                                 unsigned char *ss, size_t *ss_len);
            int snap_mlkem_decap(const unsigned char *sk_der, size_t sk_len,
                                 const unsigned char *ct, size_t ct_len,
                                 unsigned char *ss, size_t *ss_len);
            int snap_sign(int alg_id, const unsigned char *sk_der, size_t sk_len,
                          const unsigned char *msg, size_t msg_len,
                          unsigned char *sig, size_t *sig_len);
            int snap_verify(int alg_id, const unsigned char *pk_der, size_t pk_len,
                            const unsigned char *msg, size_t msg_len,
                            const unsigned char *sig, size_t sig_len);
            int snap_kmac256(const unsigned char *key, size_t key_len,
                             const unsigned char *data, size_t data_len,
                             unsigned char *out, size_t out_len);
            int snap_aes256gcm_encrypt(const unsigned char *key,
                                       const unsigned char *nonce,
                                       const unsigned char *aad, size_t aad_len,
                                       const unsigned char *pt, size_t pt_len,
                                       unsigned char *ct, unsigned char *tag);
            int snap_aes256gcm_decrypt(const unsigned char *key,
                                       const unsigned char *nonce,
                                       const unsigned char *aad, size_t aad_len,
                                       const unsigned char *ct, size_t ct_len,
                                       const unsigned char *tag,
                                       unsigned char *pt);
            int snap_sha3_512(const unsigned char *data, size_t data_len,
                              unsigned char *out);
            CDEF,
            $libraryPath
        );
        if ($this->ffi->snap_pqc_available() !== 1) {
            throw new \RuntimeException(
                'PqcBackend: standardized PQC algorithms unavailable'
            );
        }
    }

    /** @return array{pk: string, sk: string} DER keys */
    public function keygen(int $algId): array
    {
        $pk = $this->ffi->new('unsigned char[32768]');
        $sk = $this->ffi->new('unsigned char[32768]');
        $pkLen = $this->ffi->new('size_t');
        $skLen = $this->ffi->new('size_t');
        $pkLen->cdata = 32768;
        $skLen->cdata = 32768;
        $rc = $this->ffi->snap_keygen(
            $algId, $pk, \FFI::addr($pkLen), $sk, \FFI::addr($skLen)
        );
        if ($rc !== 0) {
            throw new \RuntimeException('PqcBackend: keygen failed');
        }
        return [
            'pk' => \FFI::string($pk, $pkLen->cdata),
            'sk' => \FFI::string($sk, $skLen->cdata),
        ];
    }

    /** @return array{ct: string, ss: string} */
    public function mlkemEncap(string $pkDer): array
    {
        $ct = $this->ffi->new('unsigned char[4096]');
        $ss = $this->ffi->new('unsigned char[64]');
        $ctLen = $this->ffi->new('size_t');
        $ssLen = $this->ffi->new('size_t');
        $ctLen->cdata = 4096;
        $ssLen->cdata = 64;
        $rc = $this->ffi->snap_mlkem_encap(
            $this->bytes($pkDer), strlen($pkDer),
            $ct, \FFI::addr($ctLen), $ss, \FFI::addr($ssLen)
        );
        if ($rc !== 0) {
            throw new \RuntimeException('PqcBackend: ML-KEM encap failed');
        }
        return [
            'ct' => \FFI::string($ct, $ctLen->cdata),
            'ss' => \FFI::string($ss, $ssLen->cdata),
        ];
    }

    public function mlkemDecap(string $skDer, string $ct): string
    {
        $ss = $this->ffi->new('unsigned char[64]');
        $ssLen = $this->ffi->new('size_t');
        $ssLen->cdata = 64;
        $rc = $this->ffi->snap_mlkem_decap(
            $this->bytes($skDer), strlen($skDer),
            $this->bytes($ct), strlen($ct),
            $ss, \FFI::addr($ssLen)
        );
        if ($rc !== 0) {
            throw new \RuntimeException('PqcBackend: ML-KEM decap failed');
        }
        return \FFI::string($ss, $ssLen->cdata);
    }

    public function sign(int $algId, string $skDer, string $msg): string
    {
        $sig = $this->ffi->new('unsigned char[32768]');
        $sigLen = $this->ffi->new('size_t');
        $sigLen->cdata = 32768;
        $rc = $this->ffi->snap_sign(
            $algId, $this->bytes($skDer), strlen($skDer),
            $this->bytes($msg), strlen($msg),
            $sig, \FFI::addr($sigLen)
        );
        if ($rc !== 0) {
            throw new \RuntimeException('PqcBackend: sign failed');
        }
        return \FFI::string($sig, $sigLen->cdata);
    }

    public function verify(
        int $algId,
        string $pkDer,
        string $msg,
        string $sig
    ): bool {
        $rc = $this->ffi->snap_verify(
            $algId, $this->bytes($pkDer), strlen($pkDer),
            $this->bytes($msg), strlen($msg),
            $this->bytes($sig), strlen($sig)
        );
        if ($rc === 1) {
            return true;
        }
        if ($rc === 0) {
            return false;
        }
        throw new \RuntimeException('PqcBackend: verify error');
    }

    public function kmac256(string $key, string $data, int $outLen): string
    {
        $out = $this->ffi->new("unsigned char[$outLen]");
        $rc = $this->ffi->snap_kmac256(
            $this->bytes($key), strlen($key),
            $this->bytes($data), strlen($data),
            $out, $outLen
        );
        if ($rc !== 0) {
            throw new \RuntimeException('PqcBackend: KMAC256 failed');
        }
        return \FFI::string($out, $outLen);
    }

    /** @return array{ct: string, tag: string} */
    public function aes256gcmEncrypt(
        string $key,
        string $nonce,
        string $aad,
        string $pt
    ): array {
        if (strlen($key) !== 32 || strlen($nonce) !== 12) {
            throw new \InvalidArgumentException(
                'PqcBackend: AES-256-GCM key/nonce length'
            );
        }
        $ct = $this->ffi->new('unsigned char[' . max(1, strlen($pt)) . ']');
        $tag = $this->ffi->new('unsigned char[16]');
        $rc = $this->ffi->snap_aes256gcm_encrypt(
            $this->bytes($key), $this->bytes($nonce),
            $this->bytes($aad), strlen($aad),
            $this->bytes($pt), strlen($pt),
            $ct, $tag
        );
        if ($rc !== 0) {
            throw new \RuntimeException('PqcBackend: AES-GCM encrypt failed');
        }
        return [
            'ct' => \FFI::string($ct, strlen($pt)),
            'tag' => \FFI::string($tag, 16),
        ];
    }

    public function aes256gcmDecrypt(
        string $key,
        string $nonce,
        string $aad,
        string $ct,
        string $tag
    ): string {
        if (strlen($key) !== 32 || strlen($nonce) !== 12
            || strlen($tag) !== 16) {
            throw new \InvalidArgumentException(
                'PqcBackend: AES-256-GCM key/nonce/tag length'
            );
        }
        $pt = $this->ffi->new('unsigned char[' . max(1, strlen($ct)) . ']');
        $rc = $this->ffi->snap_aes256gcm_decrypt(
            $this->bytes($key), $this->bytes($nonce),
            $this->bytes($aad), strlen($aad),
            $this->bytes($ct), strlen($ct),
            $this->bytes($tag), $pt
        );
        if ($rc !== 0) {
            throw new \RuntimeException(
                'PqcBackend: AES-GCM authentication failed'
            );
        }
        return \FFI::string($pt, strlen($ct));
    }

    public function sha3_512(string $data): string
    {
        $out = $this->ffi->new('unsigned char[64]');
        $rc = $this->ffi->snap_sha3_512(
            $this->bytes($data), strlen($data), $out
        );
        if ($rc !== 0) {
            throw new \RuntimeException('PqcBackend: SHA3-512 failed');
        }
        return \FFI::string($out, 64);
    }

    /**
     * Authenticated transcript binding: algorithm identifier,
     * protocol version, identity and session context are bound
     * into every signed payload. Length-prefixed fields make
     * the encoding injective; domain separation keeps PARR
     * transcripts distinct from every other hash use.
     */
    public function transcript(
        int $algId,
        string $identity,
        string $sessionContext,
        string $payload
    ): string {
        $field = static fn (string $s): string =>
            pack('N', strlen($s)) . $s;
        return $this->sha3_512(
            'PARR-PQC-TRANSCRIPT-v1'
            . chr($algId)
            . chr(self::PROTOCOL_VERSION)
            . $field($identity)
            . $field($sessionContext)
            . $field($payload)
        );
    }

    private function bytes(string $s): \FFI\CData
    {
        $buf = $this->ffi->new('unsigned char[' . max(1, strlen($s)) . ']');
        if ($s !== '') {
            \FFI::memcpy($buf, $s, strlen($s));
        }
        return $buf;
    }
}
