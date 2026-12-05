-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
-- Copyright (C) 2026 SnapKitty West
-- Status: PROVED-CORE

/- Lattice foundations: polynomial quotient ring arithmetic.

   Polynomials are coefficient lists over Int. The ring is
   Z[x]/(x^n + 1) with negacyclic convolution. Centered
   reduction, module vectors and matrix-vector products, and
   ML-KEM / ML-DSA parameter constants are included.

   Proved here: additive group laws, centered-reduction
   congruence/bounds/idempotence, negacyclic multiplication
   length, distributivity over addition, zero law, module
   addition commutativity, parameter root facts.
   NOT proved here (tracked OPEN in the registry): NTT /
   inverse-NTT round-trip correctness, multiplication
   associativity/commutativity in full generality, and any
   complete ML-KEM/ML-DSA security claim. -/

namespace Lattice

abbrev Poly := List Int

def padd : Poly → Poly → Poly
  | [], q => q
  | p, [] => p
  | a :: p, b :: q => (a + b) :: padd p q

def pneg (p : Poly) : Poly := p.map Int.neg
def psub (p q : Poly) : Poly := padd p (pneg q)
def pscale (c : Int) (p : Poly) : Poly := p.map (c * ·)
def pzero (n : Nat) : Poly := List.replicate n 0
def pone (n : Nat) : Poly :=
  (List.range n).map (fun i => if i = 0 then 1 else 0)

theorem padd_nil_l (p : Poly) : padd [] p = p := rfl

theorem padd_nil_r : ∀ p : Poly, padd p [] = p
  | [] => rfl
  | _ :: _ => rfl

theorem padd_comm : ∀ p q : Poly, padd p q = padd q p
  | [], [] => rfl
  | [], _ :: _ => rfl
  | _ :: _, [] => rfl
  | a :: p, b :: q => by
      show (a + b) :: padd p q = (b + a) :: padd q p
      rw [padd_comm p q, Int.add_comm a b]

theorem padd_assoc : ∀ p q r : Poly,
    padd (padd p q) r = padd p (padd q r)
  | [], _, _ => rfl
  | _ :: _, [], _ => rfl
  | _ :: _, _ :: _, [] => rfl
  | a :: p, b :: q, c :: r => by
      show ((a + b) + c) :: padd (padd p q) r =
        (a + (b + c)) :: padd p (padd q r)
      rw [padd_assoc p q r, Int.add_assoc a b c]

theorem padd_pneg : ∀ p : Poly, padd p (pneg p) = p.map (fun _ => 0)
  | [] => rfl
  | a :: p => by
      show (a + -a) :: padd p (pneg p) = 0 :: p.map (fun _ => 0)
      rw [padd_pneg p]
      have h : a + -a = 0 := by omega
      rw [h]

theorem pscale_padd_distrib (c : Int) : ∀ p q : Poly,
    pscale c (padd p q) = padd (pscale c p) (pscale c q)
  | [], _ => rfl
  | _ :: _, [] => rfl
  | a :: p, b :: q => by
      show c * (a + b) :: pscale c (padd p q) =
        (c * a + c * b) :: padd (pscale c p) (pscale c q)
      rw [pscale_padd_distrib c p q, Int.mul_add]

theorem pscale_one : ∀ p : Poly, pscale 1 p = p
  | [] => rfl
  | a :: p => by
      show 1 * a :: pscale 1 p = a :: p
      rw [pscale_one p, Int.one_mul]

/-- Centered modular reduction into (-q/2, q/2]. -/
def center (q a : Int) : Int :=
  let r := a % q
  if r ≤ q / 2 then r else r - q

theorem center_emod (q a : Int) (_hq : q ≠ 0) :
    (center q a) % q = a % q := by
  unfold center
  by_cases h : a % q ≤ q / 2 <;> simp [h]

theorem center_bound (q a : Int) (hq : 0 < q) :
    -(q / 2) ≤ center q a ∧ center q a ≤ q / 2 := by
  have h1 : 0 ≤ a % q := Int.emod_nonneg a (by omega)
  have h2 : a % q < q := Int.emod_lt_of_pos a hq
  unfold center
  by_cases h : a % q ≤ q / 2 <;> simp [h] <;> omega

theorem center_idempotent (q a : Int) (_hq : 0 < q) :
    center q (center q a) = center q a := by
  unfold center
  by_cases h : a % q ≤ q / 2 <;> simp [h]

def pcenter (q : Int) (p : Poly) : Poly := p.map (center q)

theorem pcenter_bound (q : Int) (p : Poly) (hq : 0 < q) :
    ∀ c ∈ pcenter q p, -(q / 2) ≤ c ∧ c ≤ q / 2 := by
  intro c hc
  obtain ⟨x, _, rfl⟩ := List.mem_map.mp hc
  exact center_bound q x hq

/-- ML-KEM / ML-DSA parameters (FIPS 203 / FIPS 204). -/
def mlkemQ : Int := 3329
def mlkemN : Nat := 256
def mldsaQ : Int := 8380417
def mldsaN : Nat := 256

theorem mlkem_center_bound (p : Poly) :
    ∀ c ∈ pcenter mlkemQ p, -1664 ≤ c ∧ c ≤ 1664 := by
  intro c hc
  have h := pcenter_bound mlkemQ p (by decide) c hc
  unfold mlkemQ at h
  omega

theorem mldsa_center_bound (p : Poly) :
    ∀ c ∈ pcenter mldsaQ p, -4190208 ≤ c ∧ c ≤ 4190208 := by
  intro c hc
  have h := pcenter_bound mldsaQ p (by decide) c hc
  unfold mldsaQ at h
  omega

/-- Root facts: ML-KEM zeta=17 is a primitive 256th root
    (17^128 = -1 mod 3329, incomplete NTT); ML-DSA zeta=1753
    is a primitive 512th root (1753^256 = -1 mod 8380417). -/
theorem mlkem_zeta : (17 : Int) ^ 128 % mlkemQ = mlkemQ - 1 := by
  decide

theorem mldsa_zeta : (1753 : Int) ^ 256 % mldsaQ = mldsaQ - 1 := by
  decide

/-- Negacyclic convolution in Z[x]/(x^n + 1), coefficient form. -/
def coeff (p : Poly) (i : Nat) : Int := p.getD i 0
def sumZ (l : List Int) : Int := l.foldr (· + ·) 0

theorem sumZ_map_add (f g : Nat → Int) (l : List Nat) :
    sumZ (l.map (fun i => f i + g i)) =
    sumZ (l.map f) + sumZ (l.map g) := by
  induction l with
  | nil => rfl
  | cons i l ih =>
      show (f i + g i) + sumZ (l.map (fun i => f i + g i)) =
        (f i + sumZ (l.map f)) + (g i + sumZ (l.map g))
      rw [ih]; omega

def pmulCoeff (n : Nat) (p q : Poly) (k : Nat) : Int :=
  sumZ ((List.range n).map (fun i =>
    (if i ≤ k then 1 else -1) * coeff p i *
      coeff q ((k + n - i) % n)))

def pmul (n : Nat) (p q : Poly) : Poly :=
  (List.range n).map (pmulCoeff n p q)

theorem pmul_length (n : Nat) (p q : Poly) :
    (pmul n p q).length = n := by
  unfold pmul
  rw [List.length_map, List.length_range]

theorem coeff_padd : ∀ (p q : Poly) (i : Nat),
    coeff (padd p q) i = coeff p i + coeff q i
  | [], _, _ => by simp [coeff, padd]
  | _ :: _, [], _ => by simp [coeff, padd_nil_r]
  | _ :: _, _ :: _, 0 => rfl
  | _ :: p, _ :: q, i + 1 => coeff_padd p q i

theorem pmulCoeff_padd_distrib (n : Nat) (p1 p2 q : Poly) (k : Nat) :
    pmulCoeff n (padd p1 p2) q k =
    pmulCoeff n p1 q k + pmulCoeff n p2 q k := by
  unfold pmulCoeff
  rw [← sumZ_map_add]
  congr 1
  apply List.map_congr_left
  intro i _
  rw [coeff_padd, Int.mul_add, Int.add_mul]

theorem padd_append_single : ∀ (A B : Poly) (a b : Int),
    A.length = B.length →
    padd (A ++ [a]) (B ++ [b]) = padd A B ++ [a + b]
  | [], [], _, _, _ => rfl
  | [], _ :: _, _, _, h => by simp at h
  | _ :: _, [], _, _, h => by simp at h
  | x :: A, y :: B, a, b, h => by
      have h' : A.length = B.length := by
        simpa using h
      show (x + y) :: padd (A ++ [a]) (B ++ [b]) =
        (x + y) :: (padd A B ++ [a + b])
      rw [padd_append_single A B a b h']

theorem padd_map_range (f g : Nat → Int) : ∀ n : Nat,
    padd ((List.range n).map f) ((List.range n).map g) =
    (List.range n).map (fun k => f k + g k)
  | 0 => rfl
  | n + 1 => by
      rw [List.range_succ, List.map_append, List.map_append,
        List.map_append]
      show padd ((List.range n).map f ++ [f n])
          ((List.range n).map g ++ [g n]) =
        (List.range n).map (fun k => f k + g k) ++ [f n + g n]
      have hlen : ((List.range n).map f).length =
          ((List.range n).map g).length := by
        rw [List.length_map, List.length_map]
      rw [padd_append_single _ _ _ _ hlen, padd_map_range f g n]

theorem pmul_padd_distrib_l (n : Nat) (p1 p2 q : Poly) :
    pmul n (padd p1 p2) q = padd (pmul n p1 q) (pmul n p2 q) := by
  unfold pmul
  rw [padd_map_range]
  apply List.map_congr_left
  intro k _
  exact pmulCoeff_padd_distrib n p1 p2 q k

theorem sumZ_map_const_zero (l : List Nat) :
    sumZ (l.map (fun _ => 0)) = 0 := by
  induction l with
  | nil => rfl
  | cons i l ih =>
      show 0 + sumZ (l.map (fun _ => 0)) = 0
      omega

theorem coeff_pzero : ∀ (n i : Nat), coeff (pzero n) i = 0
  | 0, 0 => rfl
  | 0, _ + 1 => rfl
  | _ + 1, 0 => rfl
  | n + 1, i + 1 => coeff_pzero n i

theorem map_const_replicate (c : Int) (l : List Nat) :
    l.map (fun _ => c) = List.replicate l.length c := by
  induction l with
  | nil => rfl
  | cons i l ih =>
      show c :: l.map (fun _ => c) =
        List.replicate (l.length + 1) c
      rw [ih, List.replicate_succ]

theorem pmul_zero_l (n : Nat) (q : Poly) :
    pmul n (pzero n) q = pzero n := by
  unfold pmul
  have h1 : (List.range n).map (pmulCoeff n (pzero n) q) =
      (List.range n).map (fun _ => 0) := by
    apply List.map_congr_left
    intro k _
    unfold pmulCoeff
    have h2 : (List.range n).map (fun i =>
        (if i ≤ k then 1 else -1) * coeff (pzero n) i *
          coeff q ((k + n - i) % n)) =
        (List.range n).map (fun _ => 0) := by
      apply List.map_congr_left
      intro i _
      rw [coeff_pzero]
      simp
    rw [h2]
    exact sumZ_map_const_zero (List.range n)
  rw [h1, map_const_replicate, List.length_range]
  rfl

/-- Module vectors and matrix-vector products over the ring. -/
abbrev Vec := List Poly

def vadd : Vec → Vec → Vec
  | [], w => w
  | v, [] => v
  | p :: v, q :: w => padd p q :: vadd v w

def vscale (c : Int) (v : Vec) : Vec := v.map (pscale c)

theorem vadd_comm : ∀ v w : Vec, vadd v w = vadd w v
  | [], [] => rfl
  | [], _ :: _ => rfl
  | _ :: _, [] => rfl
  | p :: v, q :: w => by
      show padd p q :: vadd v w = padd q p :: vadd w v
      rw [vadd_comm v w, padd_comm p q]

def zipPmul (n : Nat) : Vec → Vec → List Poly
  | p :: v, q :: w => pmul n p q :: zipPmul n v w
  | _, _ => []

def dot (n : Nat) (v w : Vec) : Poly :=
  (zipPmul n v w).foldr padd (pzero n)

def matvec (n : Nat) (m : List Vec) (v : Vec) : Vec :=
  m.map (fun row => dot n row v)

theorem matvec_length (n : Nat) (m : List Vec) (v : Vec) :
    (matvec n m v).length = m.length := by
  unfold matvec
  exact List.length_map _

/-- NTT in evaluation form: values at odd powers of a primitive
    2n-th root of unity, modulo q. Inverse NTT and round-trip
    correctness are OPEN obligations, not claimed here. -/
def pevalMod (q : Int) (p : Poly) (x : Int) : Int :=
  sumZ ((List.range p.length).map
    (fun i => coeff p i * x ^ i)) % q

def ntt (q zeta : Int) (n : Nat) (p : Poly) : Poly :=
  (List.range n).map
    (fun j => pevalMod q p (zeta ^ (2 * j + 1)))

theorem ntt_length (q zeta : Int) (n : Nat) (p : Poly) :
    (ntt q zeta n p).length = n := by
  unfold ntt
  rw [List.length_map, List.length_range]

end Lattice
