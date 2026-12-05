<?php
// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKitty West
// Status: RUNTIME
declare(strict_types=1);

namespace SnapOs\PhpKernel\NativeBridge;

/**
 * FFI-backed bridge into a SNAP-OS native shared library (C ABI).
 *
 * Loads libsnap_os.so (or path supplied) via PHP FFI.
 * No shell, no exec family, no arbitrary command invocation.
 * Fail-closed when FFI or the library is unavailable.
 *
 * Expected C ABI (minimal surface for station / synthesizer / kernel hooks):
 *
 *   int  snap_os_version(void);
 *   int  snap_os_ping(void);
 *   int  snap_os_station_encode(const char *id, const char *payload,
 *                               const char *out_path, size_t out_path_len);
 *   int  snap_os_station_decode(const char *wav_path,
 *                               char *out_buf, size_t out_buf_len);
 *
 * Real symbols must match this header. Until the native .so is present
 * the bridge remains in BLOCKED state and refuses calls.
 */
final class FfiBridge
{
    private ?\FFI $ffi = null;
    private string $libPath;
    private bool $loaded = false;

    /** Canonical C declarations for the SNAP-OS native surface. */
    public const CDEF = <<<'C'
        int snap_os_version(void);
        int snap_os_ping(void);
        int snap_os_station_encode(const char *id, const char *payload,
                                   const char *out_path, size_t out_path_len);
        int snap_os_station_decode(const char *wav_path,
                                   char *out_buf, size_t out_buf_len);
    C;

    public function __construct(?string $libPath = null)
    {
        if (!extension_loaded('ffi')) {
            throw new \RuntimeException('BLOCKED: FFI extension required for FfiBridge');
        }
        $this->libPath = $libPath ?? self::defaultLibPath();
    }

    public static function defaultLibPath(): string
    {
        $candidates = [
            getenv('SNAP_OS_LIB') ?: '',
            dirname(__DIR__, 2) . '/native/libsnap_os.so',
            dirname(__DIR__) . '/libsnap_os.so',
            '/usr/local/lib/libsnap_os.so',
            '/usr/lib/libsnap_os.so',
        ];
        foreach ($candidates as $p) {
            if ($p !== '' && is_file($p)) {
                return $p;
            }
        }
        return 'libsnap_os.so';
    }

    public function load(): void
    {
        if ($this->loaded) {
            return;
        }
        if (!is_file($this->libPath) && $this->libPath !== 'libsnap_os.so') {
            throw new \RuntimeException(
                'BLOCKED: native library not found at ' . $this->libPath .
                ' (set SNAP_OS_LIB or place libsnap_os.so)'
            );
        }
        try {
            $this->ffi = \FFI::cdef(self::CDEF, $this->libPath);
            $this->loaded = true;
        } catch (\FFI\Exception $e) {
            throw new \RuntimeException(
                'BLOCKED: FFI failed to load ' . $this->libPath . ': ' . $e->getMessage(),
                0,
                $e
            );
        }
    }

    public function isLoaded(): bool
    {
        return $this->loaded && $this->ffi !== null;
    }

    public function version(): int
    {
        $this->ensureLoaded();
        return (int) $this->ffi->snap_os_version();
    }

    public function ping(): int
    {
        $this->ensureLoaded();
        return (int) $this->ffi->snap_os_ping();
    }

    public function stationEncode(string $id, string $payload, string $outPath): int
    {
        $this->ensureLoaded();
        return (int) $this->ffi->snap_os_station_encode(
            $id,
            $payload,
            $outPath,
            strlen($outPath) + 1
        );
    }

    public function stationDecode(string $wavPath, int $bufLen = 4096): string
    {
        $this->ensureLoaded();
        $buf = \FFI::new("char[$bufLen]");
        $rc = (int) $this->ffi->snap_os_station_decode($wavPath, $buf, $bufLen);
        if ($rc !== 0) {
            throw new \RuntimeException("station_decode failed with code $rc");
        }
        return \FFI::string($buf);
    }

    public function libPath(): string
    {
        return $this->libPath;
    }

    private function ensureLoaded(): void
    {
        if (!$this->loaded) {
            $this->load();
        }
        if ($this->ffi === null) {
            throw new \RuntimeException('BLOCKED: FfiBridge not loaded');
        }
    }
}
