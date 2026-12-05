(* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 *)
(* Copyright (C) 2026 SnapKitty West *)
(* Status: PROVED-CORE *)

From Coq Require Import ZArith Lia.
Require Import Euclid.
Open Scope Z_scope.

Module FieldElementSpec.

  Record FieldElement := mkFE {
    fe_val : Z;
    fe_mod : Z;
    fe_mod_pos : 0 < fe_mod;
    fe_norm : 0 <= fe_val < fe_mod
  }.

  Definition normalize (v m : Z) (Hm : 0 < m) : FieldElement.
    refine (mkFE (v mod m) m Hm _).
    apply Z.mod_pos_bound. exact Hm.
  Defined.

  Definition fe_add (a b : FieldElement) (Hsame : fe_mod a = fe_mod b) : FieldElement.
    refine (mkFE ((fe_val a + fe_val b) mod fe_mod a) (fe_mod a) (fe_mod_pos a) _).
    apply Z.mod_pos_bound. exact (fe_mod_pos a).
  Defined.

  Definition fe_mul (a b : FieldElement) (Hsame : fe_mod a = fe_mod b) : FieldElement.
    refine (mkFE ((fe_val a * fe_val b) mod fe_mod a) (fe_mod a) (fe_mod_pos a) _).
    apply Z.mod_pos_bound. exact (fe_mod_pos a).
  Defined.

  Definition fe_sub (a b : FieldElement) (Hsame : fe_mod a = fe_mod b) : FieldElement.
    refine (mkFE ((fe_val a - fe_val b) mod fe_mod a) (fe_mod a) (fe_mod_pos a) _).
    apply Z.mod_pos_bound. exact (fe_mod_pos a).
  Defined.

  (** Exponentiation by a natural exponent, normalized once.
      (Repair: the previous recursive definition passed [eq_refl]
      where [fe_mod a = fe_mod (fe_pow_nat a k)] was required,
      so the file did not compile. Interface and value preserved.) *)
  Definition fe_pow_nat (a : FieldElement) (exp : nat) : FieldElement :=
    normalize (fe_val a ^ Z.of_nat exp) (fe_mod a) (fe_mod_pos a).

  (** Modular inverse exists when gcd(fe_val a, fe_mod a) = 1. *)
  Definition has_inv (a : FieldElement) : Prop :=
    Z.gcd (fe_val a) (fe_mod a) = 1.

  Definition fe_neg (a : FieldElement) : FieldElement :=
    normalize (- fe_val a) (fe_mod a) (fe_mod_pos a).

  (** Inverse via the extended Euclidean algorithm (Euclid.v);
      requires has_inv. (Repair: the previous definition took a
      component of [Z.ggcd], which returns reduced divisors, not
      Bezout coefficients, so it did not compute an inverse.
      Interface preserved.) *)
  Definition fe_inv (a : FieldElement) (Ha : has_inv a) : FieldElement :=
    normalize (mod_inv (Z.to_nat (fe_val a)) (Z.to_nat (fe_mod a)))
      (fe_mod a) (fe_mod_pos a).

  Definition fe_div (a b : FieldElement) (Hsame : fe_mod a = fe_mod b)
    (Hb : has_inv b) : FieldElement :=
    fe_mul a (fe_inv b Hb) Hsame.

  Lemma fe_add_comm : forall (a b : FieldElement) (Hsame : fe_mod a = fe_mod b),
    fe_val (fe_add a b Hsame) = fe_val (fe_add b a (eq_sym Hsame)).
  Proof.
    intros a b Hsame.
    simpl.
    rewrite Hsame, Z.add_comm.
    reflexivity.
  Qed.

  Lemma fe_mul_comm : forall (a b : FieldElement) (Hsame : fe_mod a = fe_mod b),
    fe_val (fe_mul a b Hsame) = fe_val (fe_mul b a (eq_sym Hsame)).
  Proof.
    intros a b Hsame.
    simpl.
    rewrite Hsame, Z.mul_comm.
    reflexivity.
  Qed.

  Lemma fe_add_assoc : forall (a b c : FieldElement)
    (Hab : fe_mod a = fe_mod b) (Hbc : fe_mod b = fe_mod c),
    fe_val (fe_add (fe_add a b Hab) c (eq_trans Hab Hbc)) =
    fe_val (fe_add a (fe_add b c Hbc) Hab).
  Proof.
    intros a b c Hab Hbc.
    simpl.
    rewrite <- Hab.
    rewrite Zplus_mod_idemp_l, Zplus_mod_idemp_r.
    f_equal. ring.
  Qed.

  Lemma fe_mul_assoc : forall (a b c : FieldElement)
    (Hab : fe_mod a = fe_mod b) (Hbc : fe_mod b = fe_mod c),
    fe_val (fe_mul (fe_mul a b Hab) c (eq_trans Hab Hbc)) =
    fe_val (fe_mul a (fe_mul b c Hbc) Hab).
  Proof.
    intros a b c Hab Hbc.
    simpl.
    rewrite <- Hab.
    rewrite Zmult_mod_idemp_l, Zmult_mod_idemp_r.
    f_equal. ring.
  Qed.

  Lemma fe_mul_add_left : forall (a b c : FieldElement)
    (Hab : fe_mod a = fe_mod b) (Hbc : fe_mod b = fe_mod c),
    fe_val (fe_mul a (fe_add b c Hbc) Hab) =
    fe_val (fe_add (fe_mul a b Hab) (fe_mul a c (eq_trans Hab Hbc)) eq_refl).
  Proof.
    intros a b c Hab Hbc.
    simpl.
    rewrite <- Hab.
    rewrite Zmult_mod_idemp_r.
    rewrite Z.mul_add_distr_l.
    rewrite Zplus_mod_idemp_l, Zplus_mod_idemp_r.
    reflexivity.
  Qed.

  Lemma normalize_in_range : forall v m (Hm : 0 < m),
    0 <= fe_val (normalize v m Hm) < m.
  Proof.
    intros v m Hm.
    apply (fe_norm (normalize v m Hm)).
  Qed.

  Lemma fe_pow_0 : forall (a : FieldElement),
    fe_val (fe_pow_nat a 0%nat) = 1 mod fe_mod a.
  Proof.
    intros a. simpl. reflexivity.
  Qed.

End FieldElementSpec.
