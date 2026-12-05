<?php
// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKitty West
// Status: RUNTIME
declare(strict_types=1);

namespace SnapOS\Kernel;

final class NativeBridge
{
    private ?\FFI $ffi = null;
    private string $libPath = '';

    public function attachHeader(string $headerPath, string $sharedLibPath): void
    {
        if (!extension_loaded('ffi')) {
            throw new \RuntimeException('PHP FFI extension not loaded');
        }
        $cdef = file_get_contents($headerPath);
        if ($cdef === false) {
            throw new \RuntimeException("Unable to read C header: {$headerPath}");
        }
        $this->ffi = \FFI::cdef($cdef, $sharedLibPath);
        $this->libPath = $sharedLibPath;
    }

    public function attachCdef(string $cdef, string $sharedLibPath): void
    {
        if (!extension_loaded('ffi')) {
            throw new \RuntimeException('PHP FFI extension not loaded');
        }
        $this->ffi = \FFI::cdef($cdef, $sharedLibPath);
        $this->libPath = $sharedLibPath;
    }

    public function ffi(): ?\FFI
    {
        return $this->ffi;
    }

    public function isAttached(): bool
    {
        return $this->ffi !== null;
    }

    public function libPath(): string
    {
        return $this->libPath;
    }

    public static function stationCdef(): string
    {
        return <<<'C'
            int snap_os_version(void);
            int snap_os_ping(void);
            int snap_os_station_encode(const char *id, const char *payload,
                                       const char *out_path, size_t out_path_len);
            int snap_os_station_decode(const char *wav_path,
                                       char *out_buf, size_t out_buf_len);
        C;
    }
}
