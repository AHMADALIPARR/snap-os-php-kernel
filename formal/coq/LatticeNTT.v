(* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 *)
(* Copyright (C) 2026 SnapKitty West *)
(* Status: OPEN-OBLIGATION *)

Require Import Lattice.
From Coq Require Import ZArith List Lia Arith.
Import ListNotations.
Open Scope Z_scope.

(** * NTT layer and open ring obligations

    Isolated from Lattice.v so the proved core stays green while
    the harder algebra is discharged incrementally.

    Proved here: inverse-NTT definition and length, NTT/INTT of
    the zero polynomial, root-of-unity squaring, the geometric
    orthogonality factor identity, right distributivity of
    negacyclic multiplication, left identity law.
    OPEN (not claimed): NTT/inverse-NTT round-trip correctness,
    negacyclic multiplication associativity and commutativity
    in full generality, NTT multiplication correspondence. *)

Section LatticeNTT.

  (** Inverse NTT in evaluation form: values at odd powers of
      the inverse root, scaled by the inverse of n modulo q.
      zeta_inv and ninv are explicit parameters; their defining
      congruences are hypotheses of any future round-trip proof,
      not assumed here. *)
  Definition intt (q zeta_inv ninv : Z) (n : nat) (p : poly)
    : poly :=
    map (fun k =>
      (ninv * sumZ (map (fun j =>
        coeff p j * (zeta_inv ^ Z.of_nat (2 * j + 1)) ^ Z.of_nat k)
        (seq 0 n))) mod q) (seq 0 n).

  Lemma intt_length : forall q zi ninv n p,
    length (intt q zi ninv n p) = n.
  Proof.
    intros. unfold intt. rewrite map_length, seq_length.
    reflexivity.
  Qed.

  Lemma peval_mod_zero : forall q n x, q <> 0 ->
    peval_mod q (pzero n) x = 0.
  Proof.
    intros q n x Hq. unfold peval_mod, pzero.
    rewrite repeat_length.
    transitivity (sumZ (map (fun _ : nat => 0) (seq 0 n)) mod q).
    - f_equal. f_equal. apply map_ext_in. intros i Hi.
      apply in_seq in Hi. cbv beta.
      rewrite coeff_pzero by lia. ring.
    - rewrite sumZ_map_zero. apply Z.mod_0_l. exact Hq.
  Qed.

  Lemma ntt_zero : forall q zeta n, q <> 0 ->
    ntt q zeta n (pzero n) = pzero n.
  Proof.
    intros q zeta n Hq. unfold ntt.
    transitivity (map (fun _ : nat => 0) (seq 0 n)).
    - apply map_ext_in. intros j _. cbv beta.
      apply peval_mod_zero. exact Hq.
    - rewrite map_const_seq_repeat. reflexivity.
  Qed.

  (** If zeta^n = -1 (mod q) then zeta^(2n) = 1 (mod q). *)
  Lemma root_sq : forall q zeta n, 1 < q ->
    (zeta ^ Z.of_nat n) mod q = q - 1 ->
    (zeta ^ (2 * Z.of_nat n)) mod q = 1.
  Proof.
    intros q zeta n Hq Hroot.
    replace (2 * Z.of_nat n) with (Z.of_nat n + Z.of_nat n) by ring.
    rewrite Z.pow_add_r by lia.
    rewrite Z.mul_mod by lia.
    rewrite Hroot.
    replace ((q - 1) * (q - 1)) with (1 + (q - 2) * q) by ring.
    rewrite Z_mod_plus_full.
    apply Z.mod_small. lia.
  Qed.

  (** Geometric orthogonality factor identity: the telescoping
      sum behind NTT inversion. (w - 1) * sum_{j<n} w^j = w^n - 1
      over Z, with no field or invertibility assumption. *)
  Lemma geom_sum_factor : forall (w : Z) (n : nat),
    (w - 1) * sumZ (map (fun j => w ^ Z.of_nat j) (seq 0 n)) =
    w ^ Z.of_nat n - 1.
  Proof.
    intros w n. induction n as [|n IH].
    - simpl. unfold sumZ. simpl. ring.
    - rewrite seq_S, map_app, sumZ_app.
      assert (Hsingle :
        sumZ (map (fun j => w ^ Z.of_nat j) [(0 + n)%nat]) =
        w ^ Z.of_nat n)
        by (replace (0 + n)%nat with n by lia;
            unfold sumZ; simpl; ring).
      rewrite Hsingle.
      replace (Z.of_nat (S n)) with (Z.of_nat n + 1)
        by (rewrite Nat2Z.inj_succ; ring).
      rewrite Z.pow_add_r by lia. rewrite Z.pow_1_r.
      assert (Hmul : (w - 1) *
        (sumZ (map (fun j => w ^ Z.of_nat j) (seq 0 n)) +
         w ^ Z.of_nat n) =
        (w - 1) * sumZ (map (fun j => w ^ Z.of_nat j) (seq 0 n)) +
        (w - 1) * w ^ Z.of_nat n) by ring.
      rewrite Hmul, IH. ring.
  Qed.

  Lemma pmul_coeff_padd_distrib_r : forall n p q1 q2 k,
    pmul_coeff n p (padd q1 q2) k =
    pmul_coeff n p q1 k + pmul_coeff n p q2 k.
  Proof.
    intros. unfold pmul_coeff.
    rewrite <- sumZ_map_add. f_equal.
    apply map_ext_in. intros i _.
    rewrite coeff_padd. ring.
  Qed.

  Lemma pmul_padd_distrib_r : forall n p q1 q2,
    pmul n p (padd q1 q2) = padd (pmul n p q1) (pmul n p q2).
  Proof.
    intros n p q1 q2.
    apply nth_ext with (d := 0) (d' := 0).
    - rewrite pmul_length, padd_length_max, !pmul_length. lia.
    - intros i Hi. rewrite pmul_length in Hi.
      change (nth i (padd (pmul n p q1) (pmul n p q2)) 0)
        with (coeff (padd (pmul n p q1) (pmul n p q2)) i).
      rewrite coeff_padd. unfold coeff, pmul.
      rewrite !nth_map_seq by exact Hi.
      apply pmul_coeff_padd_distrib_r.
  Qed.

  Lemma sumZ_seq_single : forall (n : nat) (f : nat -> Z),
    (0 < n)%nat ->
    (forall i, (i < n)%nat -> i <> 0%nat -> f i = 0) ->
    sumZ (map f (seq 0 n)) = f 0%nat.
  Proof.
    induction n as [|n IH]; intros f Hn Hf; [lia |].
    destruct n as [|n].
    - simpl. unfold sumZ. simpl. ring.
    - rewrite seq_S, map_app, sumZ_app.
      assert (Hsingle : sumZ (map f [(0 + S n)%nat]) = f (S n))
        by (replace (0 + S n)%nat with (S n) by lia;
            unfold sumZ; simpl; ring).
      rewrite Hsingle, Hf by lia.
      rewrite IH by (try lia; intros; apply Hf; lia).
      ring.
  Qed.

  Lemma coeff_pone : forall n i, (i < n)%nat ->
    coeff (pone n) i = (if Nat.eqb i 0 then 1 else 0).
  Proof.
    intros n i Hi. unfold coeff, pone.
    rewrite nth_map_seq by exact Hi. reflexivity.
  Qed.

  (** Left identity: multiplying by 1 returns the coefficient
      vector of q truncated/padded to length n. *)
  Lemma pmul_one_l : forall n q, (0 < n)%nat ->
    pmul n (pone n) q = map (coeff q) (seq 0 n).
  Proof.
    intros n q Hn. unfold pmul.
    apply map_ext_in. intros k Hk. apply in_seq in Hk.
    unfold pmul_coeff.
    rewrite sumZ_seq_single.
    - cbv beta. rewrite coeff_pone by lia. simpl.
      replace ((k + n - 0) mod n)%nat with k.
      + destruct (coeff q k); reflexivity.
      + rewrite Nat.sub_0_r.
        replace (k + n)%nat with (k + 1 * n)%nat by lia.
        rewrite Nat.Div0.mod_add by lia.
        symmetry. apply Nat.mod_small. lia.
    - exact Hn.
    - intros i Hi Hi0. cbv beta.
      rewrite coeff_pone by lia.
      destruct (Nat.eqb i 0) eqn:E.
      + apply Nat.eqb_eq in E. congruence.
      + ring.
  Qed.

End LatticeNTT.
