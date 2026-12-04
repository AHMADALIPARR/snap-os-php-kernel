<?hh // strict

/**
 * OPEN: Hack port of PARRHASH-V1.
 * Not runtime-tested. Does not claim parity with the PHP implementation.
 * Domain string and chunk size match the PHP wire format for future comparison.
 */
namespace SnapOs\Hack\ParrHash;

final class ParrHash {
  const string DOMAIN = "LAB-7319/PARRHASH/V1\0";
  const int CHUNK = 4096;

  /**
   * Placeholder. Real implementation would re-implement the forest construction
   * under HHVM and must be verified against the independent Python reference
   * and the PHP vectors before any ADMIT status.
   */
  public static function digest(string $bytes): string {
    throw new \Exception('OPEN: Hack ParrHash not implemented — BLOCKED until HHVM evidence');
  }
}
