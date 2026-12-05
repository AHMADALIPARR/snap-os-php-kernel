(* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 *)
(* Copyright (C) 2026 SnapKitty West *)
(* Status: PROVED-CORE *)

From Coq Require Import ZArith Znumtheory Lia.
Require Import Euclid FieldElement.
Import FieldElementSpec.
Open Scope Z_scope.

(** * Modular arithmetic completion for FieldElementSpec

    Inverse and negation correctness, division cancellation, and
    the prime-modulus field property: every nonzero element of a
    prime-modulus field element has an inverse. *)

Lemma nat_gcd_one_of_z_gcd_one :
  forall x y : Z, 0 <= x -> 0 <= y -> Z.gcd x y = 1 ->
    Nat.gcd (Z.to_nat x) (Z.to_nat y) = 1%nat.
Proof.
  intros x y Hx Hy Hg.
  assert (Hdx : (Z.of_nat (Nat.gcd (Z.to_nat x) (Z.to_nat y)) | x)).
  { destruct (Nat.gcd_divide_l (Z.to_nat x) (Z.to_nat y)) as [k Hk].
    exists (Z.of_nat k). rewrite <- (Z2Nat.id x Hx) at 1.
    rewrite Hk at 1. rewrite Nat2Z.inj_mul. ring. }
  assert (Hdy : (Z.of_nat (Nat.gcd (Z.to_nat x) (Z.to_nat y)) | y)).
  { destruct (Nat.gcd_divide_r (Z.to_nat x) (Z.to_nat y)) as [k Hk].
    exists (Z.of_nat k). rewrite <- (Z2Nat.id y Hy) at 1.
    rewrite Hk at 1. rewrite Nat2Z.inj_mul. ring. }
  pose proof (Z.gcd_greatest x y _ Hdx Hdy) as Hd.
  rewrite Hg in Hd. destruct Hd as [k Hk].
  assert (0 <= Z.of_nat (Nat.gcd (Z.to_nat x) (Z.to_nat y)))
    by apply Nat2Z.is_nonneg.
  apply Nat2Z.inj. cbn.
  destruct (Z.eq_dec (Z.of_nat (Nat.gcd (Z.to_nat x) (Z.to_nat y))) 0)
    as [Hg0 | Hg0].
  - rewrite Hg0 in Hk. lia.
  - assert (1 <= k) by nia. nia.
Qed.

Lemma fe_neg_correct : forall a : FieldElement,
  fe_val (fe_add a (fe_neg a) eq_refl) = 0.
Proof.
  intro a. cbn [fe_add fe_neg normalize fe_val].
  rewrite Zplus_mod_idemp_r.
  replace (fe_val a + - fe_val a) with 0 by ring.
  apply Z.mod_0_l. pose proof (fe_mod_pos a). lia.
Qed.

Lemma fe_inv_correct : forall (a : FieldElement) (Ha : has_inv a),
  fe_val (fe_mul a (fe_inv a Ha) eq_refl) = 1 mod fe_mod a.
Proof.
  intros a Ha. cbn [fe_mul fe_inv normalize fe_val].
  rewrite Zmult_mod_idemp_r.
  assert (Hm : (Z.to_nat (fe_mod a) <> 0)%nat).
  { pose proof (fe_mod_pos a). lia. }
  assert (Hgcd : Nat.gcd (Z.to_nat (fe_val a)) (Z.to_nat (fe_mod a)) = 1%nat).
  { apply nat_gcd_one_of_z_gcd_one.
    - pose proof (fe_norm a). lia.
    - pose proof (fe_mod_pos a). lia.
    - exact Ha. }
  pose proof (mod_inv_correct _ _ Hm Hgcd) as Hinv.
  rewrite Z2Nat.id in Hinv by (pose proof (fe_norm a); lia).
  rewrite Z2Nat.id in Hinv by (pose proof (fe_mod_pos a); lia).
  exact Hinv.
Qed.

(** Division then multiplication by the divisor recovers the
    dividend, when the divisor is invertible. *)
Lemma fe_div_mul_cancel :
  forall (a b : FieldElement) (Hsame : fe_mod a = fe_mod b) (Hb : has_inv b),
    fe_val (fe_mul (fe_div a b Hsame Hb) b Hsame) = fe_val a.
Proof.
  intros a b Hsame Hb.
  cbn [fe_div fe_mul fe_inv normalize fe_val].
  assert (Hmoddiv : fe_mod (fe_div a b Hsame Hb) = fe_mod a) by reflexivity.
  rewrite Hmoddiv, Hsame.
  rewrite Zmult_mod_idemp_l.
  replace (fe_val a *
           (mod_inv (Z.to_nat (fe_val b)) (Z.to_nat (fe_mod b)) mod fe_mod b) *
           fe_val b)
    with (fe_val a * fe_val b *
          (mod_inv (Z.to_nat (fe_val b)) (Z.to_nat (fe_mod b)) mod fe_mod b))
    by ring.
  rewrite Zmult_mod_idemp_r.
  replace (fe_val a * fe_val b *
           mod_inv (Z.to_nat (fe_val b)) (Z.to_nat (fe_mod b)))
    with (fe_val a * (fe_val b *
           mod_inv (Z.to_nat (fe_val b)) (Z.to_nat (fe_mod b)))) by ring.
  rewrite <- Zmult_mod_idemp_r.
  assert (Hm : (Z.to_nat (fe_mod b) <> 0)%nat).
  { pose proof (fe_mod_pos b). lia. }
  assert (Hgcd : Nat.gcd (Z.to_nat (fe_val b)) (Z.to_nat (fe_mod b)) = 1%nat).
  { apply nat_gcd_one_of_z_gcd_one.
    - pose proof (fe_norm b). lia.
    - pose proof (fe_mod_pos b). lia.
    - exact Hb. }
  pose proof (mod_inv_correct _ _ Hm Hgcd) as Hinv.
  rewrite Z2Nat.id in Hinv by (pose proof (fe_norm b); lia).
  rewrite Z2Nat.id in Hinv by (pose proof (fe_mod_pos b); lia).
  rewrite Hinv, Zmult_mod_idemp_r.
  replace (fe_val a * 1) with (fe_val a) by ring.
  apply Z.mod_small. pose proof (fe_norm a). lia.
Qed.

(** Prime modulus: every nonzero element is invertible. *)
Lemma has_inv_of_prime :
  forall a : FieldElement,
    prime (fe_mod a) -> fe_val a <> 0 -> has_inv a.
Proof.
  intros a Hprime Hnz. unfold has_inv.
  destruct Hprime as [Hp1 Hpdiv].
  set (g := Z.gcd (fe_val a) (fe_mod a)).
  assert (Hgdvd_m : (g | fe_mod a)) by apply Z.gcd_divide_r.
  assert (Hgdvd_v : (g | fe_val a)) by apply Z.gcd_divide_l.
  assert (Hgpos : 0 < g).
  { pose proof (Z.gcd_nonneg (fe_val a) (fe_mod a)).
    destruct (Z.eq_dec g 0) as [Hg0 | Hg0]; [| lia].
    rewrite Hg0 in Hgdvd_m. destruct Hgdvd_m as [k Hk].
    pose proof (fe_mod_pos a). lia. }
  assert (Hgle : g <= fe_mod a).
  { destruct Hgdvd_m as [k Hk]. rewrite Hk.
    assert (0 < k) by nia. nia. }
  destruct (Z.eq_dec g 1) as [Hg1 | Hg1]; [exact Hg1 |].
  destruct (Z.eq_dec g (fe_mod a)) as [Hg2 | Hg2].
  - rewrite Hg2 in Hgdvd_v. destruct Hgdvd_v as [k Hk].
    pose proof (fe_norm a).
    destruct (Z.le_gt_cases k 0) as [Hk0 | Hk0].
    + nia.
    + assert (fe_mod a <= k * fe_mod a) by nia. lia.
  - assert (Hrp : rel_prime g (fe_mod a)) by (apply Hpdiv; lia).
    destruct Hrp as [_ _ Hgreatest].
    destruct (Hgreatest g (Z.divide_refl g) Hgdvd_m) as [k Hk].
    assert (1 <= k) by nia. nia.
Qed.
