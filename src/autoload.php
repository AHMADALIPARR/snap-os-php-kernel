<?php
// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKitty West
// Status: RUNTIME
declare(strict_types=1);

spl_autoload_register(static function (string $class): void {
    $prefix = 'SnapOS\\';
    if (!str_starts_with($class, $prefix)) {
        return;
    }
    $rel = str_replace('\\', '/', $class);
    $path = dirname(__DIR__) . '/src/' . $rel . '.php';
    if (is_file($path)) {
        require_once $path;
        return;
    }
    $path2 = __DIR__ . '/' . substr($rel, strlen('SnapOS/')) . '.php';
    if (is_file($path2)) {
        require_once $path2;
    }
});
