/* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 */
/* Copyright (C) 2026 SnapKitty West */
/* Status: RUNTIME-VERIFIED */

#include "pqc_backend.h"

#include <string.h>

#include <openssl/core_names.h>
#include <openssl/evp.h>
#include <openssl/params.h>
#include <openssl/x509.h>

static const char *alg_name(int alg_id)
{
    switch (alg_id) {
    case SNAP_ALG_ML_KEM_768:
        return "ML-KEM-768";
    case SNAP_ALG_ML_DSA_65:
        return "ML-DSA-65";
    case SNAP_ALG_SLH_DSA_SHAKE_256S:
        return "SLH-DSA-SHAKE-256s";
    default:
        return NULL;
    }
}

int snap_pqc_available(void)
{
    static const int ids[] = {
        SNAP_ALG_ML_KEM_768,
        SNAP_ALG_ML_DSA_65,
        SNAP_ALG_SLH_DSA_SHAKE_256S,
    };
    size_t i;

    for (i = 0; i < sizeof(ids) / sizeof(ids[0]); i++) {
        EVP_PKEY_CTX *ctx =
            EVP_PKEY_CTX_new_from_name(NULL, alg_name(ids[i]), NULL);
        if (ctx == NULL)
            return 0;
        EVP_PKEY_CTX_free(ctx);
    }
    return 1;
}

static int export_der(EVP_PKEY *pkey, int is_private,
                      uint8_t *out, size_t *out_len)
{
    int len;
    uint8_t *p = out;

    if (out == NULL || out_len == NULL)
        return -1;
    len = is_private ? i2d_PrivateKey(pkey, NULL)
                     : i2d_PUBKEY(pkey, NULL);
    if (len <= 0 || (size_t)len > *out_len) {
        *out_len = 0;
        return -1;
    }
    if (is_private) {
        if (i2d_PrivateKey(pkey, &p) != len) {
            *out_len = 0;
            return -1;
        }
    } else {
        if (i2d_PUBKEY(pkey, &p) != len) {
            *out_len = 0;
            return -1;
        }
    }
    *out_len = (size_t)len;
    return 0;
}

static EVP_PKEY *import_der(int alg_id, int is_private,
                            const uint8_t *der, size_t der_len)
{
    const uint8_t *p = der;
    EVP_PKEY *pkey = NULL;
    const char *name = alg_name(alg_id);

    if (name == NULL || der == NULL || der_len == 0)
        return NULL;
    if (is_private) {
        pkey = d2i_PrivateKey_ex(EVP_PKEY_NONE, NULL, &p,
                                 (long)der_len, NULL, NULL);
    } else {
        pkey = d2i_PUBKEY_ex(NULL, &p, (long)der_len, NULL, NULL);
    }
    if (pkey == NULL)
        return NULL;
    /* Algorithm binding: the imported key must be the exact
     * standardized algorithm the caller named. */
    if (!EVP_PKEY_is_a(pkey, name)) {
        EVP_PKEY_free(pkey);
        return NULL;
    }
    return pkey;
}

int snap_keygen(int alg_id,
                uint8_t *pk_der, size_t *pk_len,
                uint8_t *sk_der, size_t *sk_len)
{
    EVP_PKEY_CTX *ctx = NULL;
    EVP_PKEY *pkey = NULL;
    const char *name = alg_name(alg_id);
    int rc = -1;

    if (name == NULL || pk_len == NULL || sk_len == NULL)
        return -1;
    ctx = EVP_PKEY_CTX_new_from_name(NULL, name, NULL);
    if (ctx == NULL)
        goto done;
    if (EVP_PKEY_keygen_init(ctx) <= 0)
        goto done;
    if (EVP_PKEY_keygen(ctx, &pkey) <= 0)
        goto done;
    if (export_der(pkey, 0, pk_der, pk_len) != 0)
        goto done;
    if (export_der(pkey, 1, sk_der, sk_len) != 0) {
        *pk_len = 0;
        goto done;
    }
    rc = 0;
done:
    EVP_PKEY_free(pkey);
    EVP_PKEY_CTX_free(ctx);
    return rc;
}

int snap_mlkem_encap(const uint8_t *pk_der, size_t pk_len,
                     uint8_t *ct, size_t *ct_len,
                     uint8_t *ss, size_t *ss_len)
{
    EVP_PKEY *pkey = NULL;
    EVP_PKEY_CTX *ctx = NULL;
    int rc = -1;

    if (ct_len == NULL || ss_len == NULL)
        return -1;
    pkey = import_der(SNAP_ALG_ML_KEM_768, 0, pk_der, pk_len);
    if (pkey == NULL)
        goto done;
    ctx = EVP_PKEY_CTX_new_from_pkey(NULL, pkey, NULL);
    if (ctx == NULL)
        goto done;
    if (EVP_PKEY_encapsulate_init(ctx, NULL) <= 0)
        goto done;
    if (EVP_PKEY_encapsulate(ctx, ct, ct_len, ss, ss_len) <= 0) {
        *ct_len = 0;
        *ss_len = 0;
        goto done;
    }
    rc = 0;
done:
    EVP_PKEY_CTX_free(ctx);
    EVP_PKEY_free(pkey);
    return rc;
}

int snap_mlkem_decap(const uint8_t *sk_der, size_t sk_len,
                     const uint8_t *ct, size_t ct_len,
                     uint8_t *ss, size_t *ss_len)
{
    EVP_PKEY *pkey = NULL;
    EVP_PKEY_CTX *ctx = NULL;
    int rc = -1;

    if (ss_len == NULL || ct == NULL)
        return -1;
    pkey = import_der(SNAP_ALG_ML_KEM_768, 1, sk_der, sk_len);
    if (pkey == NULL)
        goto done;
    ctx = EVP_PKEY_CTX_new_from_pkey(NULL, pkey, NULL);
    if (ctx == NULL)
        goto done;
    if (EVP_PKEY_decapsulate_init(ctx, NULL) <= 0)
        goto done;
    if (EVP_PKEY_decapsulate(ctx, ss, ss_len, ct, ct_len) <= 0) {
        *ss_len = 0;
        goto done;
    }
    rc = 0;
done:
    EVP_PKEY_CTX_free(ctx);
    EVP_PKEY_free(pkey);
    return rc;
}

int snap_sign(int alg_id,
              const uint8_t *sk_der, size_t sk_len,
              const uint8_t *msg, size_t msg_len,
              uint8_t *sig, size_t *sig_len)
{
    EVP_PKEY *pkey = NULL;
    EVP_MD_CTX *ctx = NULL;
    int rc = -1;

    if (sig_len == NULL || msg == NULL)
        return -1;
    if (alg_id != SNAP_ALG_ML_DSA_65 &&
        alg_id != SNAP_ALG_SLH_DSA_SHAKE_256S)
        return -1;
    pkey = import_der(alg_id, 1, sk_der, sk_len);
    if (pkey == NULL)
        goto done;
    ctx = EVP_MD_CTX_new();
    if (ctx == NULL)
        goto done;
    if (EVP_DigestSignInit_ex(ctx, NULL, NULL, NULL, NULL,
                              pkey, NULL) <= 0)
        goto done;
    if (EVP_DigestSign(ctx, sig, sig_len, msg, msg_len) <= 0) {
        *sig_len = 0;
        goto done;
    }
    rc = 0;
done:
    EVP_MD_CTX_free(ctx);
    EVP_PKEY_free(pkey);
    return rc;
}

int snap_verify(int alg_id,
                const uint8_t *pk_der, size_t pk_len,
                const uint8_t *msg, size_t msg_len,
                const uint8_t *sig, size_t sig_len)
{
    EVP_PKEY *pkey = NULL;
    EVP_MD_CTX *ctx = NULL;
    int rc = -1;
    int v;

    if (msg == NULL || sig == NULL)
        return -1;
    if (alg_id != SNAP_ALG_ML_DSA_65 &&
        alg_id != SNAP_ALG_SLH_DSA_SHAKE_256S)
        return -1;
    pkey = import_der(alg_id, 0, pk_der, pk_len);
    if (pkey == NULL)
        goto done;
    ctx = EVP_MD_CTX_new();
    if (ctx == NULL)
        goto done;
    if (EVP_DigestVerifyInit_ex(ctx, NULL, NULL, NULL, NULL,
                                pkey, NULL) <= 0)
        goto done;
    v = EVP_DigestVerify(ctx, sig, sig_len, msg, msg_len);
    if (v == 1)
        rc = 1;
    else if (v == 0)
        rc = 0;
done:
    EVP_MD_CTX_free(ctx);
    EVP_PKEY_free(pkey);
    return rc;
}

int snap_kmac256(const uint8_t *key, size_t key_len,
                 const uint8_t *data, size_t data_len,
                 uint8_t *out, size_t out_len)
{
    EVP_MAC *mac = NULL;
    EVP_MAC_CTX *ctx = NULL;
    OSSL_PARAM params[2];
    size_t written = 0;
    int rc = -1;

    if (key == NULL || data == NULL || out == NULL || out_len == 0)
        return -1;
    mac = EVP_MAC_fetch(NULL, "KMAC256", NULL);
    if (mac == NULL)
        goto done;
    ctx = EVP_MAC_CTX_new(mac);
    if (ctx == NULL)
        goto done;
    params[0] = OSSL_PARAM_construct_size_t(OSSL_MAC_PARAM_SIZE,
                                            &out_len);
    params[1] = OSSL_PARAM_construct_end();
    if (EVP_MAC_init(ctx, key, key_len, params) != 1)
        goto done;
    if (EVP_MAC_update(ctx, data, data_len) != 1)
        goto done;
    if (EVP_MAC_final(ctx, out, &written, out_len) != 1)
        goto done;
    if (written != out_len)
        goto done;
    rc = 0;
done:
    EVP_MAC_CTX_free(ctx);
    EVP_MAC_free(mac);
    return rc;
}

static int aes256gcm(int encrypt,
                     const uint8_t key[32],
                     const uint8_t nonce[12],
                     const uint8_t *aad, size_t aad_len,
                     const uint8_t *in, size_t in_len,
                     uint8_t *out, uint8_t tag[16])
{
    EVP_CIPHER_CTX *ctx = NULL;
    int len = 0;
    int rc = -1;

    if (key == NULL || nonce == NULL || in == NULL ||
        out == NULL || tag == NULL)
        return -1;
    ctx = EVP_CIPHER_CTX_new();
    if (ctx == NULL)
        goto done;
    if (encrypt) {
        if (EVP_EncryptInit_ex(ctx, EVP_aes_256_gcm(),
                               NULL, NULL, NULL) != 1)
            goto done;
        if (EVP_CIPHER_CTX_ctrl(ctx, EVP_CTRL_GCM_SET_IVLEN,
                                12, NULL) != 1)
            goto done;
        if (EVP_EncryptInit_ex(ctx, NULL, NULL, key, nonce) != 1)
            goto done;
        if (aad_len > 0 &&
            EVP_EncryptUpdate(ctx, NULL, &len, aad,
                              (int)aad_len) != 1)
            goto done;
        if (EVP_EncryptUpdate(ctx, out, &len, in,
                              (int)in_len) != 1)
            goto done;
        if (EVP_EncryptFinal_ex(ctx, out + len, &len) != 1)
            goto done;
        if (EVP_CIPHER_CTX_ctrl(ctx, EVP_CTRL_GCM_GET_TAG,
                                16, tag) != 1)
            goto done;
    } else {
        if (EVP_DecryptInit_ex(ctx, EVP_aes_256_gcm(),
                               NULL, NULL, NULL) != 1)
            goto done;
        if (EVP_CIPHER_CTX_ctrl(ctx, EVP_CTRL_GCM_SET_IVLEN,
                                12, NULL) != 1)
            goto done;
        if (EVP_DecryptInit_ex(ctx, NULL, NULL, key, nonce) != 1)
            goto done;
        if (aad_len > 0 &&
            EVP_DecryptUpdate(ctx, NULL, &len, aad,
                              (int)aad_len) != 1)
            goto done;
        if (EVP_DecryptUpdate(ctx, out, &len, in,
                              (int)in_len) != 1)
            goto done;
        if (EVP_CIPHER_CTX_ctrl(ctx, EVP_CTRL_GCM_SET_TAG,
                                16, tag) != 1)
            goto done;
        if (EVP_DecryptFinal_ex(ctx, out + len, &len) != 1)
            goto done;
    }
    rc = 0;
done:
    EVP_CIPHER_CTX_free(ctx);
    return rc;
}

int snap_aes256gcm_encrypt(const uint8_t key[32],
                           const uint8_t nonce[12],
                           const uint8_t *aad, size_t aad_len,
                           const uint8_t *pt, size_t pt_len,
                           uint8_t *ct, uint8_t tag[16])
{
    return aes256gcm(1, key, nonce, aad, aad_len,
                     pt, pt_len, ct, tag);
}

int snap_aes256gcm_decrypt(const uint8_t key[32],
                           const uint8_t nonce[12],
                           const uint8_t *aad, size_t aad_len,
                           const uint8_t *ct, size_t ct_len,
                           const uint8_t tag[16],
                           uint8_t *pt)
{
    uint8_t tag_copy[16];
    if (tag == NULL)
        return -1;
    memcpy(tag_copy, tag, 16);
    return aes256gcm(0, key, nonce, aad, aad_len,
                     ct, ct_len, pt, tag_copy);
}

int snap_sha3_512(const uint8_t *data, size_t data_len,
                  uint8_t out[64])
{
    size_t written = 0;

    if (data == NULL || out == NULL)
        return -1;
    if (EVP_Q_digest(NULL, "SHA3-512", NULL, data, data_len,
                     out, &written) != 1)
        return -1;
    return written == 64 ? 0 : -1;
}
