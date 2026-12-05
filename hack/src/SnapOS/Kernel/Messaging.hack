<?hh // strict
// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKitty West
// Status: RUNTIME

namespace SnapOS\Kernel;

final class Messaging {
  private dict<string, vec<shape('id' => string, 'sender' => string, 'body' => string, 'tag' => string)>> $queues = dict[];

  public function publish(string $channel, string $sender, string $body): string {
    $msgId = \bin2hex(\random_bytes(8));
    $tag = ParrHash::digest('msg:'.$channel, $msgId.':'.$sender.':'.$body);
    $list = $this->queues[$channel] ?? vec[];
    $list[] = shape('id' => $msgId, 'sender' => $sender, 'body' => $body, 'tag' => $tag);
    $this->queues[$channel] = $list;
    return $msgId;
  }

  public function drain(string $channel): vec<shape('id' => string, 'sender' => string, 'body' => string, 'tag' => string)> {
    $items = $this->queues[$channel] ?? vec[];
    unset($this->queues[$channel]);
    return $items;
  }

  public function peek(string $channel): vec<shape('id' => string, 'sender' => string, 'body' => string, 'tag' => string)> {
    return $this->queues[$channel] ?? vec[];
  }

  public function channels(): vec<string> {
    return vec(\array_keys($this->queues));
  }
}
