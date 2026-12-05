<?php
// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKitty West
// Status: RUNTIME
declare(strict_types=1);

namespace SnapOs\PhpKernel\NativeBridge;

/**
 * Integrate PHP services into the existing SNAP-OS process architecture
 * without shell interpolation or arbitrary command invocation.
 *
 * Two surfaces:
 *  1. Pure-PHP service registry (always available).
 *  2. Optional FFI bridge into libsnap_os.so (C ABI) when present.
 *
 * No exec(), system(), passthru(), shell_exec, proc_open, or backticks.
 */
final class Bridge
{
    /** @var array<string,callable> */
    private array $services = [];
    private ?FfiBridge $ffi = null;

    public function register(string $name, callable $handler): void
    {
        if (!preg_match('/^[a-z][a-z0-9_.-]*$/i', $name)) {
            throw new \InvalidArgumentException('Invalid service name');
        }
        $this->services[$name] = $handler;
    }

    public function call(string $name, array $args = []): mixed
    {
        if (!isset($this->services[$name])) {
            throw new \RuntimeException("Unknown service: $name");
        }
        return ($this->services[$name])(...$args);
    }

    public function listServices(): array
    {
        return array_keys($this->services);
    }

    /**
     * Attach the FFI native bridge. Fail-closed if FFI or library missing.
     */
    public function attachFfi(?string $libPath = null): FfiBridge
    {
        $this->ffi = new FfiBridge($libPath);
        return $this->ffi;
    }

    public function ffi(): ?FfiBridge
    {
        return $this->ffi;
    }

    /**
     * Safe environment probe — no command execution.
     */
    public static function runtimeInfo(): array
    {
        $ffiOk = extension_loaded('ffi');
        $libPath = FfiBridge::defaultLibPath();
        $libPresent = is_file($libPath);

        return [
            'php_version' => PHP_VERSION,
            'sapi' => PHP_SAPI,
            'extensions' => get_loaded_extensions(),
            'int_size' => PHP_INT_SIZE,
            'ffi' => $ffiOk,
            'native_lib_path' => $libPath,
            'native_lib_present' => $libPresent,
            'native_bridge_status' => $ffiOk && $libPresent ? 'READY' : 'BLOCKED',
            'disabled_functions' => array_filter(
                ['exec', 'system', 'passthru', 'shell_exec', 'proc_open', 'popen'],
                fn($f) => function_exists($f)
            ),
            'hack_backend' => 'OPEN — separate runtime; see hack/ and PROOF_DEBT.md',
        ];
    }
}
