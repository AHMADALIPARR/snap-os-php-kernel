(* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 *)
(* Copyright (C) 2026 SnapKitty West *)
(* Status: PROVED-CORE *)

From Coq Require Import ZArith Arith Lia.
Open Scope Z_scope.

(** * Extended Euclidean algorithm

    [egcd fuel a b] returns [(g, u, v)] with [u*a + v*b = g] and
    [g = Nat.gcd a b], provided [fuel >= b] (each step replaces
    [b] by [a mod b < b]). This supplies the Bezout coefficients
    that [Z.ggcd] does not: [Z.ggcd] returns reduced divisors,
    not an inverse. *)

Fixpoint egcd (fuel a b : nat) : nat * Z * Z :=
  match fuel with
  | O => (a, 1, 0)
  | S f =>
      if Nat.eqb b 0 then (a, 1, 0)
      else let '(g, u, v) := egcd f b (a mod b)%nat in
           (g, v, u - Z.of_nat (a / b)%nat * v)
  end.

Lemma egcd_correct :
  forall fuel a b, (b <= fuel)%nat ->
    let '(g, u, v) := egcd fuel a b in
    u * Z.of_nat a + v * Z.of_nat b = Z.of_nat g /\ g = Nat.gcd a b.
Proof.
  induction fuel as [| f IH]; intros a b Hfuel; cbn [egcd].
  - assert (b = 0%nat) by lia. subst b. cbv beta iota.
    rewrite Nat.gcd_0_r. split; [ring | reflexivity].
  - destruct (Nat.eqb b 0) eqn:Hb.
    + apply Nat.eqb_eq in Hb. subst b. cbv beta iota.
      rewrite Nat.gcd_0_r. split; [ring | reflexivity].
    + apply Nat.eqb_neq in Hb.
      destruct (egcd f b (a mod b)%nat) as [[g u] v] eqn:He.
      cbv beta iota.
      assert (Hmod : (a mod b <= f)%nat).
      { assert (a mod b < b)%nat.
        { apply Nat.mod_upper_bound. lia. }
        lia. }
      specialize (IH b (a mod b)%nat Hmod).
      rewrite He in IH. destruct IH as [IHbez IHG].
      split.
      * assert (Hdiv : Z.of_nat a =
                  Z.of_nat b * Z.of_nat (a / b)%nat + Z.of_nat (a mod b)%nat).
        { rewrite <- Nat2Z.inj_mul, <- Nat2Z.inj_add. f_equal.
          apply Nat.div_mod_eq. }
        rewrite Hdiv.
        replace (v * (Z.of_nat b * Z.of_nat (a / b)%nat + Z.of_nat (a mod b)%nat) +
                 (u - Z.of_nat (a / b)%nat * v) * Z.of_nat b)
          with (u * Z.of_nat b + v * Z.of_nat (a mod b)%nat) by ring.
        exact IHbez.
      * rewrite IHG. rewrite Nat.gcd_comm, Nat.Lcm0.gcd_mod, Nat.gcd_comm.
        reflexivity.
Qed.

(** Modular inverse coefficient: for [Nat.gcd a m = 1],
    [a * mod_inv a m] is congruent to [1] modulo [m]. *)
Definition mod_inv (a m : nat) : Z :=
  let '(g, u, v) := egcd m a m in u.

Lemma mod_inv_correct :
  forall a m : nat, (m <> 0)%nat -> Nat.gcd a m = 1%nat ->
    (Z.of_nat a * mod_inv a m) mod Z.of_nat m = 1 mod Z.of_nat m.
Proof.
  intros a m Hm Hgcd. unfold mod_inv.
  destruct (egcd m a m) as [[g u] v] eqn:He.
  pose proof (egcd_correct m a m (le_n m)) as Hc.
  rewrite He in Hc. cbv beta iota in Hc.
  destruct Hc as [Hbez Hg].
  rewrite Hgcd in Hg. subst g.
  assert (Hau : Z.of_nat a * u = 1 + (- v) * Z.of_nat m) by lia.
  rewrite Hau, Z_mod_plus_full. reflexivity.
Qed.
