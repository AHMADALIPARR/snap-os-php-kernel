/* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 */
/* Copyright (C) 2026 SnapKitty West */
/* Status: RUNTIME-VERIFIED */

#include "pqc_backend.h"

#include <stdio.h>
#include <string.h>
#include <time.h>

static int failures = 0;

#define CHECK(cond, name)                                       \
    do {                                                        \
        if (cond) {                                             \
            printf("PASS %s\n", name);                          \
        } else {                                                \
            printf("FAIL %s\n", name);                          \
            failures++;                                         \
        }                                                       \
    } while (0)

static double now_ns(void)
{
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (double)ts.tv_sec * 1e9 + (double)ts.tv_nsec;
}

static uint8_t pk[32768], sk[32768], sig[32768];
static uint8_t ct[4096], ss1[64], ss2[64];

int main(void)
{
    size_t pk_len, sk_len, sig_len, ct_len, ss_len;
    const uint8_t msg[] = "snap-os station 7319 transcript";
    size_t msg_len = sizeof(msg) - 1;
    double t0, t1;
    int i;

    CHECK(snap_pqc_available() == 1, "pqc_available");

    /* SHA3-512 known answer: empty string. */
    {
        static const uint8_t expect[64] = {
            0xa6, 0x9f, 0x73, 0xcc, 0xa2, 0x3a, 0x9a, 0xc5,
            0xc8, 0xb5, 0x67, 0xdc, 0x18, 0x5a, 0x75, 0x6e,
            0x97, 0xc9, 0x82, 0x16, 0x4f, 0xe2, 0x58, 0x59,
            0xe0, 0xd1, 0xdc, 0xc1, 0x47, 0x5c, 0x80, 0xa6,
            0x15, 0xb2, 0x12, 0x3a, 0xf1, 0xf5, 0xf9, 0x4c,
            0x11, 0xe3, 0xe9, 0x40, 0x2c, 0x3a, 0xc5, 0x58,
            0xf5, 0x00, 0x19, 0x9d, 0x95, 0xb6, 0xd3, 0xe3,
            0x01, 0x75, 0x85, 0x86, 0x28, 0x1d, 0xcd, 0x26
        };
        uint8_t out[64];
        
        CHECK(snap_sha3_512((const uint8_t *)"", 0, out) == 0 &&
              memcmp(out, expect, 64) == 0, "sha3_512_empty_kat");
    }

    /* ML-KEM-768 round trip + tampered ciphertext. */
    pk_len = sizeof(pk); sk_len = sizeof(sk);
    t0 = now_ns();
    CHECK(snap_keygen(SNAP_ALG_ML_KEM_768, pk, &pk_len,
                      sk, &sk_len) == 0, "mlkem768_keygen");
    t1 = now_ns();
    printf("BENCH mlkem768_keygen_ns %.0f\n", t1 - t0);
    printf("SIZE mlkem768_pk_der %zu sk_der %zu\n", pk_len, sk_len);
    ct_len = sizeof(ct); ss_len = sizeof(ss1);
    t0 = now_ns();
    CHECK(snap_mlkem_encap(pk, pk_len, ct, &ct_len,
                           ss1, &ss_len) == 0, "mlkem768_encap");
    t1 = now_ns();
    printf("BENCH mlkem768_encap_ns %.0f\n", t1 - t0);
    printf("SIZE mlkem768_ct %zu ss %zu\n", ct_len, ss_len);
    {
        size_t ss2_len = sizeof(ss2);
        t0 = now_ns();
        CHECK(snap_mlkem_decap(sk, sk_len, ct, ct_len,
                               ss2, &ss2_len) == 0,
              "mlkem768_decap");
        t1 = now_ns();
        printf("BENCH mlkem768_decap_ns %.0f\n", t1 - t0);
        CHECK(ss2_len == ss_len &&
              memcmp(ss1, ss2, ss_len) == 0, "mlkem768_ss_match");
        ct[0] ^= 1;
        ss2_len = sizeof(ss2);
        CHECK(snap_mlkem_decap(sk, sk_len, ct, ct_len,
                               ss2, &ss2_len) == 0 &&
              memcmp(ss1, ss2, ss_len) != 0,
              "mlkem768_tampered_ct_differs");
        ct[0] ^= 1;
    }

    /* ML-DSA-65 sign/verify + tamper rejection. */
    pk_len = sizeof(pk); sk_len = sizeof(sk);
    t0 = now_ns();
    CHECK(snap_keygen(SNAP_ALG_ML_DSA_65, pk, &pk_len,
                      sk, &sk_len) == 0, "mldsa65_keygen");
    t1 = now_ns();
    printf("BENCH mldsa65_keygen_ns %.0f\n", t1 - t0);
    sig_len = sizeof(sig);
    t0 = now_ns();
    CHECK(snap_sign(SNAP_ALG_ML_DSA_65, sk, sk_len,
                    msg, msg_len, sig, &sig_len) == 0,
          "mldsa65_sign");
    t1 = now_ns();
    printf("BENCH mldsa65_sign_ns %.0f\n", t1 - t0);
    printf("SIZE mldsa65_pk_der %zu sk_der %zu sig %zu\n",
           pk_len, sk_len, sig_len);
    t0 = now_ns();
    CHECK(snap_verify(SNAP_ALG_ML_DSA_65, pk, pk_len,
                      msg, msg_len, sig, sig_len) == 1,
          "mldsa65_verify");
    t1 = now_ns();
    printf("BENCH mldsa65_verify_ns %.0f\n", t1 - t0);
    sig[0] ^= 1;
    CHECK(snap_verify(SNAP_ALG_ML_DSA_65, pk, pk_len,
                      msg, msg_len, sig, sig_len) == 0,
          "mldsa65_tampered_sig_rejected");
    sig[0] ^= 1;
    /* Algorithm binding: ML-DSA key under SLH-DSA id rejected. */
    CHECK(snap_verify(SNAP_ALG_SLH_DSA_SHAKE_256S, pk, pk_len,
                      msg, msg_len, sig, sig_len) == -1,
          "alg_binding_rejects_wrong_id");

    /* SLH-DSA-SHAKE-256s sign/verify + tamper rejection. */
    pk_len = sizeof(pk); sk_len = sizeof(sk);
    t0 = now_ns();
    CHECK(snap_keygen(SNAP_ALG_SLH_DSA_SHAKE_256S, pk, &pk_len,
                      sk, &sk_len) == 0, "slhdsa256s_keygen");
    t1 = now_ns();
    printf("BENCH slhdsa256s_keygen_ns %.0f\n", t1 - t0);
    sig_len = sizeof(sig);
    t0 = now_ns();
    CHECK(snap_sign(SNAP_ALG_SLH_DSA_SHAKE_256S, sk, sk_len,
                    msg, msg_len, sig, &sig_len) == 0,
          "slhdsa256s_sign");
    t1 = now_ns();
    printf("BENCH slhdsa256s_sign_ns %.0f\n", t1 - t0);
    printf("SIZE slhdsa256s_pk_der %zu sk_der %zu sig %zu\n",
           pk_len, sk_len, sig_len);
    t0 = now_ns();
    CHECK(snap_verify(SNAP_ALG_SLH_DSA_SHAKE_256S, pk, pk_len,
                      msg, msg_len, sig, sig_len) == 1,
          "slhdsa256s_verify");
    t1 = now_ns();
    printf("BENCH slhdsa256s_verify_ns %.0f\n", t1 - t0);
    sig[10] ^= 1;
    CHECK(snap_verify(SNAP_ALG_SLH_DSA_SHAKE_256S, pk, pk_len,
                      msg, msg_len, sig, sig_len) == 0,
          "slhdsa256s_tampered_sig_rejected");
    sig[10] ^= 1;

    /* KMAC256 determinism + key separation. */
    {
        uint8_t key[32], out1[64], out2[64], out3[64];
        memset(key, 0x4b, sizeof(key));
        t0 = now_ns();
        for (i = 0; i < 1000; i++)
            snap_kmac256(key, sizeof(key), msg, msg_len,
                          out1, sizeof(out1));
        t1 = now_ns();
        printf("BENCH kmac256_ns_per_op %.0f\n", (t1 - t0) / 1000);
        CHECK(snap_kmac256(key, sizeof(key), msg, msg_len,
                           out2, sizeof(out2)) == 0 &&
              memcmp(out1, out2, 64) == 0, "kmac256_deterministic");
        key[0] ^= 1;
        CHECK(snap_kmac256(key, sizeof(key), msg, msg_len,
                           out3, sizeof(out3)) == 0 &&
              memcmp(out1, out3, 64) != 0, "kmac256_key_separation");
    }

    /* AES-256-GCM round trip + tamper rejection. */
    {
        uint8_t key[32], nonce[12], tag[16];
        uint8_t enc[64], dec[64];
        memset(key, 0x2a, sizeof(key));
        memset(nonce, 0x07, sizeof(nonce));
        CHECK(snap_aes256gcm_encrypt(key, nonce, msg, msg_len,
                                     msg, msg_len, enc, tag) == 0,
              "aes256gcm_encrypt");
        CHECK(snap_aes256gcm_decrypt(key, nonce, msg, msg_len,
                                     enc, msg_len, tag, dec) == 0 &&
              memcmp(dec, msg, msg_len) == 0,
              "aes256gcm_roundtrip");
        enc[0] ^= 1;
        CHECK(snap_aes256gcm_decrypt(key, nonce, msg, msg_len,
                                     enc, msg_len, tag, dec) == -1,
              "aes256gcm_tampered_rejected");
        enc[0] ^= 1;
        tag[0] ^= 1;
        CHECK(snap_aes256gcm_decrypt(key, nonce, msg, msg_len,
                                     enc, msg_len, tag, dec) == -1,
              "aes256gcm_bad_tag_rejected");
    }

    /* Fail-closed inputs. */
    {
        size_t l = sizeof(pk);
        CHECK(snap_keygen(999, pk, &l, sk, &l) == -1,
              "unknown_alg_rejected");
        CHECK(snap_sign(SNAP_ALG_ML_KEM_768, sk, sk_len,
                        msg, msg_len, sig, &l) == -1,
              "kem_id_sign_rejected");
    }

    printf("RESULT %s failures=%d\n",
           failures == 0 ? "ALL_PASS" : "FAILURES", failures);
    return failures == 0 ? 0 : 1;
}
