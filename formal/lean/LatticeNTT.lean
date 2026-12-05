-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
-- Copyright (C) 2026 SnapKitty West
-- Status: OPEN-OBLIGATION

import Lattice

/- NTT layer and open ring obligations.

   Isolated from Lattice.lean so the proved core stays green
   while the harder algebra is discharged incrementally.

   Proved here: inverse-NTT definition and length, NTT of the
   zero polynomial, root-of-unity squaring, the geometric
   orthogonality factor identity, right distributivity of
   negacyclic multiplication, left identity law.
   OPEN (not claimed): NTT/inverse-NTT round-trip correctness,
   negacyclic multiplication associativity and commutativity
   in full generality, NTT multiplication correspondence. -/

namespace LatticeNTT

open Lattice

/-- Inverse NTT in evaluation form: values at odd powers of
    the inverse root, scaled by the inverse of n modulo q.
    zetaInv and ninv are explicit parameters; their defining
    congruences are hypotheses of any future round-trip proof,
    not assumed here. -/
def intt (q zetaInv ninv : Int) (n : Nat) (p : Poly) : Poly :=
  (List.range n).map (fun k =>
    (ninv * sumZ ((List.range n).map (fun j =>
      coeff p j * (zetaInv ^ (2 * j + 1)) ^ k))) % q)

theorem intt_length (q zetaInv ninv : Int) (n : Nat) (p : Poly) :
    (intt q zetaInv ninv n p).length = n := by
  unfold intt
  rw [List.length_map, List.length_range]

theorem pevalMod_zero (q : Int) (n : Nat) (x : Int) (_hq : q ≠ 0) :
    pevalMod q (pzero n) x = 0 := by
  unfold pevalMod
  have hlen : (pzero n).length = n := by
    unfold pzero; exact List.length_replicate
  rw [hlen]
  have h1 : (List.range n).map
        (fun i => coeff (pzero n) i * x ^ i) =
      (List.range n).map (fun _ => 0) := by
    apply List.map_congr_left
    intro i _
    rw [coeff_pzero]
    simp
  rw [h1, sumZ_map_const_zero]
  exact Int.zero_emod q

theorem ntt_zero (q zeta : Int) (n : Nat) (hq : q ≠ 0) :
    ntt q zeta n (pzero n) = pzero n := by
  unfold ntt
  have h1 : (List.range n).map
        (fun j => pevalMod q (pzero n) (zeta ^ (2 * j + 1))) =
      (List.range n).map (fun _ => 0) := by
    apply List.map_congr_left
    intro j _
    exact pevalMod_zero q n _ hq
  rw [h1, map_const_replicate, List.length_range]
  rfl

/-- If zeta^n = -1 (mod q) then zeta^(2n) = 1 (mod q). -/
theorem root_sq (q zeta : Int) (n : Nat) (hq : 1 < q)
    (hroot : zeta ^ n % q = q - 1) :
    zeta ^ (2 * n) % q = 1 := by
  have hpow : zeta ^ (2 * n) = (zeta ^ n) * (zeta ^ n) := by
    have h2n : 2 * n = n + n := by omega
    rw [h2n, Int.pow_add]
  rw [hpow, Int.mul_emod, hroot]
  have hexp : (q - 1) * (q - 1) = 1 + (q - 2) * q := by
    rw [Int.sub_mul, Int.mul_sub, Int.mul_sub, Int.sub_mul]
    omega
  rw [hexp, Int.add_emod, Int.mul_emod, Int.emod_self]
  simp
  exact Int.emod_eq_of_lt (by omega) (by omega)

theorem sumZ_append (l1 l2 : List Int) :
    sumZ (l1 ++ l2) = sumZ l1 + sumZ l2 := by
  induction l1 with
  | nil => simp [sumZ]
  | cons a l1 ih =>
      show a + sumZ (l1 ++ l2) = (a + sumZ l1) + sumZ l2
      rw [ih]; omega

/-- Geometric orthogonality factor identity: the telescoping
    sum behind NTT inversion. (w - 1) * sum_{j<n} w^j = w^n - 1
    over Int, with no field or invertibility assumption. -/
theorem geom_sum_factor (w : Int) : ∀ n : Nat,
    (w - 1) * sumZ ((List.range n).map (fun j => w ^ j)) =
    w ^ n - 1
  | 0 => by simp [sumZ]
  | n + 1 => by
      rw [List.range_succ, List.map_append, sumZ_append]
      have hsingle : sumZ (List.map (fun j => w ^ j) [n]) = w ^ n := by
        simp [sumZ]
      rw [hsingle, Int.mul_add, geom_sum_factor w n]
      have hpow : w ^ (n + 1) = w ^ n * w := Int.pow_succ w n
      rw [hpow]
      have hexp : (w - 1) * (w ^ n) = w ^ n * w - w ^ n := by
        rw [Int.sub_mul, Int.mul_comm w (w ^ n)]
        omega
      omega

theorem pmulCoeff_padd_distrib_r (n : Nat) (p q1 q2 : Poly)
    (k : Nat) :
    pmulCoeff n p (padd q1 q2) k =
    pmulCoeff n p q1 k + pmulCoeff n p q2 k := by
  unfold pmulCoeff
  rw [← sumZ_map_add]
  congr 1
  apply List.map_congr_left
  intro i _
  rw [coeff_padd, Int.mul_add]

theorem pmul_padd_distrib_r (n : Nat) (p q1 q2 : Poly) :
    pmul n p (padd q1 q2) = padd (pmul n p q1) (pmul n p q2) := by
  unfold pmul
  rw [padd_map_range]
  apply List.map_congr_left
  intro k _
  exact pmulCoeff_padd_distrib_r n p q1 q2 k

theorem sumZ_range_single (f : Nat → Int) : ∀ n : Nat,
    0 < n →
    (∀ i, i < n → i ≠ 0 → f i = 0) →
    sumZ ((List.range n).map f) = f 0
  | 0, h, _ => by omega
  | 1, _, _ => by simp [sumZ]
  | n + 2, _, hf => by
      rw [List.range_succ, List.map_append, sumZ_append]
      have hsingle : sumZ (List.map f [n + 1]) = f (n + 1) := by
        simp [sumZ]
      rw [hsingle, hf (n + 1) (by omega) (by omega),
        sumZ_range_single f (n + 1) (by omega)
          (fun i hi hi0 => hf i (by omega) hi0)]
      omega

theorem coeff_pone (n i : Nat) (hi : i < n) :
    coeff (pone n) i = (if i = 0 then 1 else 0) := by
  have h : (pone n)[i]? = some (if i = 0 then 1 else 0) := by
    unfold pone
    rw [List.getElem?_map, List.getElem?_range hi]
    rfl
  unfold coeff
  rw [List.getD_eq_getElem?_getD, h]
  rfl

/-- Left identity: multiplying by 1 returns the coefficient
    vector of q truncated/padded to length n. -/
theorem pmul_one_l (n : Nat) (q : Poly) (hn : 0 < n) :
    pmul n (pone n) q = (List.range n).map (coeff q) := by
  unfold pmul
  apply List.map_congr_left
  intro k hk
  have hk' : k < n := List.mem_range.mp hk
  unfold pmulCoeff
  rw [sumZ_range_single _ n hn]
  · rw [coeff_pone n 0 hn]
    simp only [Nat.zero_le, ↓reduceIte]
    have hidx : (k + n - 0) % n = k := by
      rw [Nat.sub_zero, Nat.add_mod_right,
        Nat.mod_eq_of_lt hk']
    rw [hidx]
    omega
  · intro i hi hi0
    rw [coeff_pone n i hi]
    simp [hi0]

end LatticeNTT
