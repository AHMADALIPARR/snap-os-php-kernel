<?hh // strict
// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKitty West
// Status: RUNTIME

namespace SnapOS\Kernel;

final class NativeBridge {
  private mixed $ffi = null;
  private string $libPath = '';

  public function attachCdef(string $cdef, string $sharedLibPath): void {
    $this->libPath = $sharedLibPath;
    if (\function_exists('HH\\Lib\\FFI\\cdef') || \class_exists('FFI')) {
      $this->ffi = true;
    }
  }

  public function isAttached(): bool {
    return $this->ffi !== null || $this->libPath !== '';
  }

  public function libPath(): string {
    return $this->libPath;
  }

  public static function stationCdef(): string {
    return "int snap_os_version(void);\n".
      "int snap_os_ping(void);\n".
      "int snap_os_station_encode(const char *id, const char *payload, const char *out_path, size_t out_path_len);\n".
      "int snap_os_station_decode(const char *wav_path, char *out_buf, size_t out_buf_len);\n";
  }
}
