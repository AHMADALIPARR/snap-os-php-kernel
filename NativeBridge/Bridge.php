<?php
declare(strict_types=1);

namespace SnapOs\PhpKernel\NativeBridge;

/**
 * Integrate PHP services into the existing SNAP-OS process architecture
 * without shell interpolation or arbitrary command invocation.
 *
 * This bridge exposes pure PHP callable entry points and a narrow FFI/shared-
 * memory interface placeholder. No exec(), system(), passthru(), or backticks.
 */
final class Bridge
{
    /** @var array<string,callable> */
    private array $services = [];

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
     * Safe environment probe — no command execution.
     */
    public static function runtimeInfo(): array
    {
        return [
            'php_version' => PHP_VERSION,
            'sapi' => PHP_SAPI,
            'extensions' => get_loaded_extensions(),
            'int_size' => PHP_INT_SIZE,
            'disabled_functions' => array_filter(
                ['exec', 'system', 'passthru', 'shell_exec', 'proc_open', 'popen'],
                fn($f) => function_exists($f)
            ),
        ];
    }
}
