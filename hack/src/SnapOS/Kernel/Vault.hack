// strict
// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKitty West
// Status: RUNTIME

namespace SnapOS\Kernel;

/** AES-256-GCM vault. HHVM uses openssl when available. */
final class Vault {
  private dict<string, shape('iv' => string, 'cipher' => string, 'tag' => string)> $entries = dict[];

  public function store(string $keyId, string $secret, string $masterKey): void {
    $rawKey = \hash('sha256', $masterKey, true);
    $iv = \random_bytes(12);
    $tag = '';
    $cipher = \openssl_encrypt_with_tag($secret, 'aes-256-gcm', $rawKey, \OPENSSL_RAW_DATA, $iv, inout $tag, $keyId);
    if ($cipher === false) {
      throw new \RuntimeException('Vault encryption failed');
    }
    $this->entries[$keyId] = shape('iv' => $iv, 'cipher' => $cipher, 'tag' => $tag);
  }

  public function load(string $keyId, string $masterKey): ?string {
    if (!\array_key_exists($keyId, $this->entries)) {
      return null;
    }
    $rawKey = \hash('sha256', $masterKey, true);
    $rec = $this->entries[$keyId];
    $plain = \openssl_decrypt_with_tag(
      $rec['cipher'],
      'aes-256-gcm',
      $rawKey,
      \OPENSSL_RAW_DATA,
      $rec['iv'],
      $rec['tag'],
      $keyId,
    );
    return $plain === false ? null : $plain;
  }

  public function has(string $keyId): bool {
    return \array_key_exists($keyId, $this->entries);
  }

  public function keys(): vec<string> {
    return vec(\array_keys($this->entries));
  }
}
