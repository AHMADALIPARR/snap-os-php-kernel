/* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 */
/* Copyright (C) 2026 SnapKitty West */
/* Status: RUNTIME-VERIFIED */

#ifndef SNAP_PQC_BACKEND_H
#define SNAP_PQC_BACKEND_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/* Algorithm identifiers. Values are part of the PARR transcript
 * binding; never reuse a retired value. */
#define SNAP_ALG_ML_KEM_768        1
#define SNAP_ALG_ML_DSA_65         2
#define SNAP_ALG_SLH_DSA_SHAKE_256S 3

/* All functions fail closed: return -1 on any error and leave
 * output lengths at 0. snap_verify returns 1 for a valid
 * signature, 0 for an invalid signature, -1 on error.
 * Keys are DER (SubjectPublicKeyInfo / PKCS#8). Caller buffers
 * of 16384 bytes cover every key and signature in this API
 * (SLH-DSA-SHAKE-256s signature is 29792 bytes: use 32768). */

/* 1 if every standardized algorithm is available in the
 * default provider, 0 otherwise. */
int snap_pqc_available(void);

int snap_keygen(int alg_id,
                uint8_t *pk_der, size_t *pk_len,
                uint8_t *sk_der, size_t *sk_len);

int snap_mlkem_encap(const uint8_t *pk_der, size_t pk_len,
                     uint8_t *ct, size_t *ct_len,
                     uint8_t *ss, size_t *ss_len);

int snap_mlkem_decap(const uint8_t *sk_der, size_t sk_len,
                     const uint8_t *ct, size_t ct_len,
                     uint8_t *ss, size_t *ss_len);

int snap_sign(int alg_id,
              const uint8_t *sk_der, size_t sk_len,
              const uint8_t *msg, size_t msg_len,
              uint8_t *sig, size_t *sig_len);

int snap_verify(int alg_id,
                const uint8_t *pk_der, size_t pk_len,
                const uint8_t *msg, size_t msg_len,
                const uint8_t *sig, size_t sig_len);

int snap_kmac256(const uint8_t *key, size_t key_len,
                 const uint8_t *data, size_t data_len,
                 uint8_t *out, size_t out_len);

int snap_aes256gcm_encrypt(const uint8_t key[32],
                           const uint8_t nonce[12],
                           const uint8_t *aad, size_t aad_len,
                           const uint8_t *pt, size_t pt_len,
                           uint8_t *ct, uint8_t tag[16]);

int snap_aes256gcm_decrypt(const uint8_t key[32],
                           const uint8_t nonce[12],
                           const uint8_t *aad, size_t aad_len,
                           const uint8_t *ct, size_t ct_len,
                           const uint8_t tag[16],
                           uint8_t *pt);

int snap_sha3_512(const uint8_t *data, size_t data_len,
                  uint8_t out[64]);

#ifdef __cplusplus
}
#endif

#endif
