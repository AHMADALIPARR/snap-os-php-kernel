<?php
// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKitty West
// Status: RUNTIME
declare(strict_types=1);

/**
 * SNAP-OS PHP Kernel regression suite.
 * Run: php tests/run_all.php
 */

require_once dirname(__DIR__) . '/bootstrap.php';

use SnapOs\PhpKernel\ParrHash\ParrHash;
use SnapOs\PhpKernel\Sessions\PacketSession;
use SnapOs\PhpKernel\Vault\Vault;
use SnapOs\PhpKernel\Ledger\Ledger;
use SnapOs\PhpKernel\Registry\ContentAddressedStore;
use SnapOs\PhpKernel\Mathematics\Modular;
use SnapOs\PhpKernel\Messaging\MessagingEngine;
use SnapOs\PhpKernel\NativeBridge\Bridge;

$passed = 0;
$failed = 0;

function check(bool $cond, string $name): void
{
    global $passed, $failed;
    if ($cond) {
        echo "PASS  $name\n";
        ++$passed;
    } else {
        echo "FAIL  $name\n";
        ++$failed;
    }
}

function expectReject(callable $fn, string $name): void
{
    try {
        $fn();
        check(false, $name . ' (should have rejected)');
    } catch (Throwable $e) {
        check(true, $name);
    }
}

echo "=== PARRHASH ===\n";
$vectors = [
    ['', '67b9400c94745fd29a920129123cb7cd1d0bf4deebb8a83fb24c088f30e27aea'],
    ['abc', 'ae102e1527d8f5017e358296f3277a4e69987e63a2114815284ee217243ef86e'],
];
foreach ($vectors as [$in, $exp]) {
    check(ParrHash::digest($in) === $exp, "vector len=" . strlen($in));
}
$a = str_repeat('a', 4096);
$b = str_repeat('b', 4096);
check(ParrHash::digest($a . $b) !== ParrHash::digest($b . $a), 'order sensitivity');
check(ParrHash::digest($a) !== ParrHash::digest($a . "\0"), 'length sensitivity');

echo "\n=== SESSION ===\n";
$key = sodium_crypto_secretstream_xchacha20poly1305_keygen();
[$s, $h] = PacketSession::sender($key);
$r = PacketSession::receiver($key, $h);
$p0 = $s->seal("hello\0world");
check($r->open($p0) === ["hello\0world", false], 'round-trip binary');
expectReject(fn() => $r->open($p0), 'replay rejection');
$p1 = $s->seal('second', true);
check($r->open($p1) === ['second', true] && $r->isClosed(), 'final frame');
sodium_memzero($key);

echo "\n=== VAULT ===\n";
$tmp = sys_get_temp_dir() . '/snap-vault-' . bin2hex(random_bytes(4));
$vault = new Vault($tmp);
$id = $vault->createIdentity('test-pass-phrase-32chars!!', 'test');
check(isset($id['public']) && strlen($id['public']) === 64, 'identity created');
$pk = $vault->unlock('test-pass-phrase-32chars!!', 'test');
check($pk === $id['public'], 'unlock returns public');
$sig = $vault->sign('audit-message');
check(Vault::verify('audit-message', $sig, $pk), 'sign/verify');
check(!Vault::verify('tampered', $sig, $pk), 'tamper detect');
$sealed = $vault->seal('secret-data', 'pw');
check($vault->open($sealed, 'pw') === 'secret-data', 'seal/open');
expectReject(fn() => $vault->open($sealed, 'wrong'), 'wrong password');
// cleanup
array_map('unlink', glob($tmp . '/*') ?: []);
@rmdir($tmp);

echo "\n=== LEDGER ===\n";
$ledPath = sys_get_temp_dir() . '/snap-ledger-' . bin2hex(random_bytes(4)) . '.jsonl';
$ledger = new Ledger($ledPath);
$r1 = $ledger->append('event', ['action' => 'test']);
check($r1['index'] === 1, 'first append');
$v = $ledger->verify();
check($v['ok'] === true, 'chain verifies');
$ledger->checkpoint('test-cp');
$v2 = $ledger->verify();
check($v2['ok'] === true, 'after checkpoint');
unlink($ledPath);

echo "\n=== REGISTRY ===\n";
$regRoot = sys_get_temp_dir() . '/snap-reg-' . bin2hex(random_bytes(4));
$store = new ContentAddressedStore($regRoot);
$d = $store->put("hello registry");
check($store->has($d), 'put/has');
check($store->get($d) === "hello registry", 'get');
check($store->verify($d), 'verify');
// cleanup
$it = new RecursiveIteratorIterator(new RecursiveDirectoryIterator($regRoot, FilesystemIterator::SKIP_DOTS), RecursiveIteratorIterator::CHILD_FIRST);
foreach ($it as $f) {
    $f->isDir() ? rmdir($f->getPathname()) : unlink($f->getPathname());
}
@rmdir($regRoot);

echo "\n=== MATH ===\n";
$backend = Modular::available();
echo "backend: $backend\n";
if ($backend !== 'none') {
    check(Modular::add('10', '20', '25') === '5', 'mod add');
    check(Modular::mul('7', '8', '10') === '6', 'mod mul');
    check(Modular::pow('2', '10', '1000') === '24', 'mod pow');
    $inv = Modular::inv('3', '11');
    check($inv === '4', 'mod inv'); // 3*4=12≡1 mod 11
} else {
    echo "BLOCKED: gmp/bcmath missing — MATH tests skipped\n";
}

echo "\n=== MESSAGING ===\n";
$msgRoot = sys_get_temp_dir() . '/snap-msg-' . bin2hex(random_bytes(4));
$eng = new MessagingEngine($msgRoot);
[$sid, $khex, $hhex] = $eng->createSession();
$sent = $eng->send($sid, $khex, 'ping payload');
check(isset($sent['message_id']), 'send');
// cleanup recursive
$it = new RecursiveIteratorIterator(new RecursiveDirectoryIterator($msgRoot, FilesystemIterator::SKIP_DOTS), RecursiveIteratorIterator::CHILD_FIRST);
foreach ($it as $f) {
    $f->isDir() ? rmdir($f->getPathname()) : unlink($f->getPathname());
}
@rmdir($msgRoot);

echo "\n=== NATIVE BRIDGE ===\n";
$bridge = new Bridge();
$bridge->register('echo', fn($x) => $x);
check($bridge->call('echo', ['hi']) === 'hi', 'bridge call');
$info = Bridge::runtimeInfo();
check(isset($info['php_version']), 'runtime info');

echo "\n=== SUMMARY ===\n";
echo "Passed: $passed  Failed: $failed\n";
exit($failed > 0 ? 1 : 0);
