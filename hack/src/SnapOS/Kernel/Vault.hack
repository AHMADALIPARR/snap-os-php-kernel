// strict
// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKitty West
// Status: RUNTIME

namespace SnapOS\Kernel;

/** AES-256-CTR + HMAC-SHA256 encrypt-then-MAC vault. */
final class Vault {
  private dict<string, shape('iv' => string, 'cipher' => string, 'tag' => string)> $entries = dict[];

  public function store(string $keyId, string $secret, string $masterKey): void {
    $encKey = \hash('sha256', 'enc:'.$masterKey, true);
    $macKey = \hash('sha256', 'mac:'.$masterKey, true);
    $iv = \random_bytes(16);
    $cipher = \openssl_encrypt($secret, 'aes-256-ctr', $encKey, \OPENSSL_RAW_DATA, $iv);
    if ($cipher === false) {
      throw new \RuntimeException('Vault encryption failed');
    }
    $tag = \hash_hmac('sha256', $keyId.'|'.$iv.$cipher, $macKey, true);
    $this->entries[$keyId] = shape('iv' => $iv, 'cipher' => $cipher, 'tag' => $tag);
  }

  public function load(string $keyId, string $masterKey): ?string {
    if (!\array_key_exists($keyId, $this->entries)) {
      return null;
    }
    $encKey = \hash('sha256', 'enc:'.$masterKey, true);
    $macKey = \hash('sha256', 'mac:'.$masterKey, true);
    $rec = $this->entries[$keyId];
    $expected = \hash_hmac('sha256', $keyId.'|'.$rec['iv'].$rec['cipher'], $macKey, true);
    if (!\hash_equals($expected, $rec['tag'])) {
      return null;
    }
    $plain = \openssl_decrypt($rec['cipher'], 'aes-256-ctr', $encKey, \OPENSSL_RAW_DATA, $rec['iv']);
    return $plain === false ? null : $plain;
  }

  public function has(string $keyId): bool {
    return \array_key_exists($keyId, $this->entries);
  }

  public function keys(): vec<string> {
    return vec(\array_keys($this->entries));
  }
}
