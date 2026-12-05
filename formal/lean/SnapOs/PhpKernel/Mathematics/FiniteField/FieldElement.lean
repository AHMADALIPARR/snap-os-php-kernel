-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
-- Copyright (C) 2026 SnapKitty West
-- Status: PROVED-CORE

import Mathlib.Data.ZMod.Basic
import Mathlib.FieldTheory.Finite.Basic

namespace SnapOs.PhpKernel.Mathematics.FiniteField

/-- Canonical finite field element over modulus `p` (`ZMod p`). -/
structure FieldElement (p : ℕ) where
  val : ZMod p
  deriving DecidableEq, Repr

namespace FieldElement

variable {p : ℕ}

/-- Normalize a natural integer into `FieldElement p`. -/
def ofNat (p : ℕ) (n : ℕ) : FieldElement p :=
  ⟨(n : ZMod p)⟩

def add (a b : FieldElement p) : FieldElement p :=
  ⟨a.val + b.val⟩

def mul (a b : FieldElement p) : FieldElement p :=
  ⟨a.val * b.val⟩

def pow (a : FieldElement p) (exp : ℕ) : FieldElement p :=
  ⟨a.val ^ exp⟩

/-- Multiplicative inverse in `ZMod p` (returns `0` if non-invertible, matching
    total/checked preconditions before division/inversion). -/
def inv (a : FieldElement p) : FieldElement p :=
  ⟨a.val⁻¹⟩

theorem add_comm (a b : FieldElement p) :
    add a b = add b a := by
  ext
  exact _root_.add_comm a.val b.val

theorem mul_comm (a b : FieldElement p) :
    mul a b = mul b a := by
  ext
  exact _root_.mul_comm a.val b.val

theorem mul_add_left (a b c : FieldElement p) :
    mul a (add b c) = add (mul a b) (mul a c) := by
  ext
  exact left_distrib a.val b.val c.val

theorem inv_mul_cancel [Fact p.Prime] (a : FieldElement p) (ha : a.val ≠ 0) :
    mul a (inv a) = ⟨1⟩ := by
  ext
  exact mul_inv_cancel₀ ha

theorem fermat_pow [Fact p.Prime] (a : FieldElement p) (ha : a.val ≠ 0) :
    pow a (p - 1) = ⟨1⟩ := by
  ext
  exact ZMod.pow_card_sub_one_eq_one ha

def zero : FieldElement p := ⟨0⟩
def one : FieldElement p := ⟨1⟩

theorem add_zero (a : FieldElement p) : add a zero = a := by
  ext
  simp [add, zero]

theorem mul_one (a : FieldElement p) : mul a one = a := by
  ext
  simp [mul, one]

theorem mul_zero (a : FieldElement p) : mul a zero = zero := by
  ext
  simp [mul, zero]

def sub (a b : FieldElement p) : FieldElement p :=
  ⟨a.val - b.val⟩

theorem sub_eq_add_neg (a b : FieldElement p) :
    sub a b = add a ⟨-b.val⟩ := by
  ext
  simp [sub, add]
  ring

def div (a b : FieldElement p) : FieldElement p :=
  mul a (inv b)

theorem div_mul_cancel [Fact p.Prime] (a b : FieldElement p) (hb : b.val ≠ 0) :
    mul (div a b) b = a := by
  unfold div
  ext
  simp [mul, inv]
  exact div_mul_cancel₀ a.val hb

end FieldElement
end SnapOs.PhpKernel.Mathematics.FiniteField
