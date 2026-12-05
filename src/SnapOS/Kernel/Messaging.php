<?php
// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKitty West
// Status: RUNTIME
declare(strict_types=1);

namespace SnapOS\Kernel;

final class Messaging
{
    /** @var array<string, list<array{id: string, sender: string, body: string, tag: string}>> */
    private array $queues = [];

    public function publish(string $channel, string $sender, string $body): string
    {
        $msgId = bin2hex(random_bytes(8));
        $tag = ParrHash::digest('msg:' . $channel, $msgId . ':' . $sender . ':' . $body);
        $this->queues[$channel][] = [
            'id' => $msgId,
            'sender' => $sender,
            'body' => $body,
            'tag' => $tag,
        ];
        return $msgId;
    }

    /** @return list<array{id: string, sender: string, body: string, tag: string}> */
    public function drain(string $channel): array
    {
        $items = $this->queues[$channel] ?? [];
        unset($this->queues[$channel]);
        return $items;
    }

    public function peek(string $channel): array
    {
        return $this->queues[$channel] ?? [];
    }

    public function channels(): array
    {
        return array_keys($this->queues);
    }
}
