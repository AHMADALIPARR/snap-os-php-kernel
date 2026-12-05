<?php
// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKitty West
// Status: RUNTIME
declare(strict_types=1);

namespace SnapOs\PhpKernel\Mathematics\FiniteField;

use SnapOs\PhpKernel\Mathematics\Modular;

/**
 * Element of prime field F_p. Backend: GMP preferred.
 */
final class FieldElement
{
    private string $value;
    private string $modulus;

    public function __construct(string $value, string $modulus)
    {
        Modular::requireBackend();
        $this->modulus = $modulus;
        $this->value = Modular::add($value, '0', $modulus);
    }

    public function value(): string
    {
        return $this->value;
    }

    public function modulus(): string
    {
        return $this->modulus;
    }

    public function add(self $other): self
    {
        $this->sameField($other);
        return new self(Modular::add($this->value, $other->value, $this->modulus), $this->modulus);
    }

    public function mul(self $other): self
    {
        $this->sameField($other);
        return new self(Modular::mul($this->value, $other->value, $this->modulus), $this->modulus);
    }

    public function pow(string $exp): self
    {
        return new self(Modular::pow($this->value, $exp, $this->modulus), $this->modulus);
    }

    public function inv(): self
    {
        $i = Modular::inv($this->value, $this->modulus);
        if ($i === null) {
            throw new \RuntimeException('Not invertible');
        }
        return new self($i, $this->modulus);
    }

    public function sub(self $other): self
    {
        $this->sameField($other);
        return new self(Modular::sub($this->value, $other->value, $this->modulus), $this->modulus);
    }

    public function div(self $other): self
    {
        return $this->mul($other->inv());
    }

    public function neg(): self
    {
        return new self(Modular::sub('0', $this->value, $this->modulus), $this->modulus);
    }

    private function sameField(self $other): void
    {
        if ($this->modulus !== $other->modulus) {
            throw new \InvalidArgumentException('Field mismatch');
        }
    }
}
