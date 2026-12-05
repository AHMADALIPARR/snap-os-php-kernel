<?php
// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKitty West
// Status: RUNTIME
declare(strict_types=1);

require_once dirname(__DIR__) . '/src/autoload.php';

use SnapOS\Kernel\KernelRuntime;
use SnapOS\Kernel\ParrHash;
use SnapOS\Kernel\Math;

$n = 0;
function ok(bool $c, string $name): void {
    global $n;
    if (!$c) {
        throw new RuntimeException("FAIL $name");
    }
    echo "PASS $name\n";
    ++$n;
}

$rt = KernelRuntime::boot('7319');
ok($rt->stationId() === '7319', 'boot station');
ok($rt->registry->has('PARRHASH'), 'registry PARRHASH');
ok($rt->registry->has('Vault'), 'registry Vault');
ok($rt->registry->has('NativeBridge'), 'registry NativeBridge');
ok($rt->ledger->verifyChain(), 'ledger verifies after boot');
ok($rt->ledger->length() === 1, 'one boot record');

$d = ParrHash::digest('test', 'payload');
ok(strlen($d) === 64, 'parrhash length');
ok(ParrHash::verify('test', 'payload', $d), 'parrhash verify');

$rt->vault->store('k1', 'secret-value', 'master-key-32-bytes-long!!!!!!');
ok($rt->vault->load('k1', 'master-key-32-bytes-long!!!!!!') === 'secret-value', 'vault roundtrip');
ok($rt->vault->load('k1', 'wrong') === null, 'vault wrong key');

$id = $rt->messaging->publish('ch1', 'alice', 'hello');
ok(strlen($id) === 16, 'msg id');
$msgs = $rt->messaging->drain('ch1');
ok(count($msgs) === 1 && $msgs[0]['body'] === 'hello', 'messaging drain');
ok(ParrHash::verify('msg:ch1', $msgs[0]['id'].':alice:hello', $msgs[0]['tag']), 'msg tag');

$rt->ledger->append(['event' => 'test', 'n' => 42]);
ok($rt->ledger->verifyChain(), 'ledger after append');
ok($rt->ledger->length() === 2, 'two records');

ok(Math::dot([1, 2, 3], [4, 5, 6]) === 32.0, 'math dot');
ok(abs(Math::l2Norm([3, 4]) - 5.0) < 1e-9, 'math l2');
ok(Math::clamp(5.0, 0.0, 1.0) === 1.0, 'math clamp');
ok(Math::modAdd(10, 7, 12) === 5, 'math modAdd');

ok(!$rt->bridge->isAttached(), 'bridge not attached yet');
ok(str_contains(SnapOS\Kernel\NativeBridge::stationCdef(), 'snap_os_ping'), 'station cdef');

echo "TOTAL $n PASS\n";
