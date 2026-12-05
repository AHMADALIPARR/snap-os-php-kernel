<?hh // strict
// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKitty West
// Status: RUNTIME

namespace SnapOS\Kernel;

final class Registry {
  private dict<string, shape('target' => string, 'meta' => dict<string, string>)> $services = dict[];

  public function register(string $name, string $target, dict<string, string> $meta = dict[]): void {
    $this->services[$name] = shape('target' => $target, 'meta' => $meta);
  }

  public function resolve(string $name): ?shape('target' => string, 'meta' => dict<string, string>) {
    return $this->services[$name] ?? null;
  }

  public function all(): dict<string, shape('target' => string, 'meta' => dict<string, string>)> {
    return $this->services;
  }

  public function has(string $name): bool {
    return \array_key_exists($name, $this->services);
  }
}
