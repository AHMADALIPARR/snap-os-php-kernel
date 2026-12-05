(* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 *)
(* Copyright (C) 2026 SnapKitty West *)
(* Status: PROVED-CORE *)

From Coq Require Import ZArith List Lia Arith.
Import ListNotations.
Open Scope Z_scope.

(** * Lattice foundations: polynomial quotient ring arithmetic

    Polynomials are coefficient lists over Z. The ring is
    Z[x]/(x^n + 1) with negacyclic convolution. Centered
    reduction, module vectors and matrix-vector products, and
    ML-KEM / ML-DSA parameter constants are included.

    Proved here: additive group laws, centered-reduction
    congruence/bounds/idempotence, negacyclic multiplication
    length, distributivity over addition, zero and identity
    laws, module addition commutativity, parameter root facts.
    NOT proved here (tracked OPEN in the registry): NTT /
    inverse-NTT round-trip correctness, multiplication
    associativity/commutativity in full generality, and any
    complete ML-KEM/ML-DSA security claim. *)

Section Lattice.

  Definition poly := list Z.

  Fixpoint padd (p q : poly) : poly :=
    match p, q with
    | [], _ => q
    | _, [] => p
    | a :: p', b :: q' => (a + b) :: padd p' q'
    end.

  Definition pneg (p : poly) : poly := map Z.opp p.
  Definition psub (p q : poly) : poly := padd p (pneg q).
  Definition pscale (c : Z) (p : poly) : poly := map (Z.mul c) p.
  Definition pzero (n : nat) : poly := repeat 0 n.
  Definition pone (n : nat) : poly :=
    map (fun i => if Nat.eqb i 0 then 1 else 0) (seq 0 n).

  Lemma padd_nil_l : forall p, padd [] p = p.
  Proof. reflexivity. Qed.

  Lemma padd_nil_r : forall p, padd p [] = p.
  Proof. destruct p; reflexivity. Qed.

  Lemma padd_comm : forall p q, padd p q = padd q p.
  Proof.
    induction p as [|a p IH]; intros [|b q]; simpl;
      try reflexivity.
    rewrite IH. f_equal. ring.
  Qed.

  Lemma padd_assoc : forall p q r,
    padd (padd p q) r = padd p (padd q r).
  Proof.
    induction p as [|a p IH]; intros [|b q] [|c r]; simpl;
      try reflexivity.
    rewrite IH. f_equal. ring.
  Qed.

  Lemma padd_pneg : forall p,
    padd p (pneg p) = map (fun _ => 0) p.
  Proof.
    induction p as [|a p IH]; [reflexivity |].
    unfold pneg in IH. cbn [padd pneg map].
    rewrite IH. f_equal. ring.
  Qed.

  Lemma pscale_padd_distrib : forall c p q,
    pscale c (padd p q) = padd (pscale c p) (pscale c q).
  Proof.
    intros c p. induction p as [|a p IH]; intros [|b q];
      unfold pscale in *; simpl; try reflexivity.
    rewrite IH. f_equal. ring.
  Qed.

  Lemma pscale_1 : forall p, pscale 1 p = p.
  Proof.
    intro p. unfold pscale.
    induction p as [|a p IH]; simpl; [reflexivity |].
    rewrite IH. destruct a; reflexivity.
  Qed.

  (** Centered modular reduction into (-q/2, q/2]. *)
  Definition center (q a : Z) : Z :=
    let r := a mod q in
    if Z.leb r (q / 2) then r else r - q.

  Lemma center_mod : forall q a, q <> 0 ->
    (center q a) mod q = a mod q.
  Proof.
    intros q a Hq. unfold center.
    destruct (Z.leb (a mod q) (q / 2)).
    - apply Z.mod_mod. exact Hq.
    - replace (a mod q - q) with (a mod q + (-1) * q) by ring.
      rewrite Z_mod_plus_full. apply Z.mod_mod. exact Hq.
  Qed.

  Lemma center_bound : forall q a, 0 < q ->
    - (q / 2) <= center q a <= q / 2.
  Proof.
    intros q a Hq. unfold center.
    pose proof (Z.mod_pos_bound a q Hq).
    assert (0 <= q / 2) by (apply Z.div_pos; lia).
    pose proof (Z.div_mod q 2 ltac:(lia)).
    pose proof (Z.mod_pos_bound q 2 ltac:(lia)).
    destruct (Z.leb (a mod q) (q / 2)) eqn:E.
    - apply Z.leb_le in E. lia.
    - apply Z.leb_gt in E.
      assert (q / 2 <= q - q / 2) by lia.
      lia.
  Qed.

  Lemma center_idempotent : forall q a, 0 < q ->
    center q (center q a) = center q a.
  Proof.
    intros q a Hq. unfold center. cbv zeta.
    pose proof (Z.mod_pos_bound a q Hq).
    destruct (Z.leb (a mod q) (q / 2)) eqn:E.
    - rewrite Z.mod_small by lia. rewrite E. reflexivity.
    - replace ((a mod q - q) mod q) with (a mod q).
      + rewrite E. reflexivity.
      + replace (a mod q - q) with (a mod q + (-1) * q) by ring.
        rewrite Z_mod_plus_full. symmetry. apply Z.mod_mod. lia.
  Qed.

  Definition pcenter (q : Z) (p : poly) : poly := map (center q) p.

  Lemma pcenter_bound : forall q p, 0 < q ->
    Forall (fun c => - (q / 2) <= c <= q / 2) (pcenter q p).
  Proof.
    intros q p Hq. unfold pcenter.
    apply Forall_map. apply Forall_forall. intros x _.
    apply center_bound. exact Hq.
  Qed.

  (** ML-KEM / ML-DSA parameters (FIPS 203 / FIPS 204). *)
  Definition mlkem_q : Z := 3329.
  Definition mlkem_n : nat := 256.
  Definition mldsa_q : Z := 8380417.
  Definition mldsa_n : nat := 256.

  Lemma mlkem_center_bound : forall p,
    Forall (fun c => -1664 <= c <= 1664) (pcenter mlkem_q p).
  Proof.
    intro p.
    pose proof (pcenter_bound mlkem_q p ltac:(unfold mlkem_q; lia)).
    unfold mlkem_q in *. exact H.
  Qed.

  Lemma mldsa_center_bound : forall p,
    Forall (fun c => -4190208 <= c <= 4190208) (pcenter mldsa_q p).
  Proof.
    intro p.
    pose proof (pcenter_bound mldsa_q p ltac:(unfold mldsa_q; lia)).
    unfold mldsa_q in *. exact H.
  Qed.

  (** Root facts: ML-KEM zeta=17 is a primitive 256th root
      (17^128 = -1 mod 3329, incomplete NTT); ML-DSA zeta=1753
      is a primitive 512th root (1753^256 = -1 mod 8380417). *)
  Lemma mlkem_zeta : (17 ^ 128) mod mlkem_q = mlkem_q - 1.
  Proof. reflexivity. Qed.

  Lemma mldsa_zeta : (1753 ^ 256) mod mldsa_q = mldsa_q - 1.
  Proof. reflexivity. Qed.

  (** Negacyclic convolution in Z[x]/(x^n + 1), coefficient form. *)
  Definition coeff (p : poly) (i : nat) : Z := nth i p 0.
  Definition sumZ (l : list Z) : Z := fold_right Z.add 0 l.

  Lemma sumZ_app : forall l1 l2,
    sumZ (l1 ++ l2) = sumZ l1 + sumZ l2.
  Proof.
    induction l1 as [|a l1 IH]; intro l2; unfold sumZ in *;
      simpl; [ring | rewrite IH; ring].
  Qed.

  Lemma sumZ_map_add : forall (f g : nat -> Z) (l : list nat),
    sumZ (map (fun i => f i + g i) l) =
    sumZ (map f l) + sumZ (map g l).
  Proof.
    intros f g l. induction l as [|i l IH]; unfold sumZ in *;
      simpl; [ring | rewrite IH; ring].
  Qed.

  Definition pmul_coeff (n : nat) (p q : poly) (k : nat) : Z :=
    sumZ (map (fun i =>
      (if Nat.leb i k then 1 else -1) *
      coeff p i * coeff q ((k + n - i) mod n)) (seq 0 n)).

  Definition pmul (n : nat) (p q : poly) : poly :=
    map (pmul_coeff n p q) (seq 0 n).

  Lemma pmul_length : forall n p q, length (pmul n p q) = n.
  Proof.
    intros. unfold pmul. rewrite map_length, seq_length.
    reflexivity.
  Qed.

  Lemma coeff_padd : forall p q i,
    coeff (padd p q) i = coeff p i + coeff q i.
  Proof.
    induction p as [|a p IH]; intros [|b q] [|i];
      unfold coeff in *; simpl; try ring.
    apply IH.
  Qed.

  Lemma nth_map_seq : forall (f : nat -> Z) (n i : nat),
    (i < n)%nat -> nth i (map f (seq 0 n)) 0 = f i.
  Proof.
    intros f n i Hi. rewrite nth_indep with (d' := f 0%nat).
    - rewrite map_nth. f_equal. symmetry. rewrite seq_nth by exact Hi. reflexivity.
    - rewrite map_length, seq_length. exact Hi.
  Qed.

  Lemma pmul_coeff_padd_distrib : forall n p1 p2 q k,
    pmul_coeff n (padd p1 p2) q k =
    pmul_coeff n p1 q k + pmul_coeff n p2 q k.
  Proof.
    intros. unfold pmul_coeff.
    rewrite <- sumZ_map_add. f_equal.
    apply map_ext_in. intros i _.
    rewrite coeff_padd. ring.
  Qed.

  Lemma padd_length_max : forall p q,
    length (padd p q) = Nat.max (length p) (length q).
  Proof.
    induction p as [|a p IH]; intros [|b q]; simpl;
      try reflexivity.
    rewrite IH. lia.
  Qed.

  Lemma pmul_padd_distrib_l : forall n p1 p2 q,
    pmul n (padd p1 p2) q = padd (pmul n p1 q) (pmul n p2 q).
  Proof.
    intros n p1 p2 q.
    apply nth_ext with (d := 0) (d' := 0).
    - rewrite pmul_length, padd_length_max, !pmul_length. lia.
    - intros i Hi. rewrite pmul_length in Hi.
      change (nth i (padd (pmul n p1 q) (pmul n p2 q)) 0)
        with (coeff (padd (pmul n p1 q) (pmul n p2 q)) i).
      rewrite coeff_padd. unfold coeff, pmul.
      rewrite !nth_map_seq by exact Hi.
      apply pmul_coeff_padd_distrib.
  Qed.

  Lemma sumZ_map_const_zero : forall (l : list nat),
    sumZ (map (fun _ : nat => 0) l) = 0.
  Proof.
    induction l as [|i l IH]; unfold sumZ in *; simpl;
      [reflexivity | rewrite IH; ring].
  Qed.

  Lemma sumZ_map_zero : forall n,
    sumZ (map (fun _ : nat => 0) (seq 0 n)) = 0.
  Proof. intro n. apply sumZ_map_const_zero. Qed.

  Lemma map_const_seq_repeat : forall (c : Z) n,
    map (fun _ : nat => c) (seq 0 n) = repeat c n.
  Proof.
    intros c n. apply nth_ext with (d := 0) (d' := 0).
    - rewrite map_length, seq_length, repeat_length. reflexivity.
    - intros i Hi. rewrite map_length, seq_length in Hi.
      rewrite nth_map_seq by exact Hi. symmetry.
      rewrite nth_indep with (d' := c)
        by (rewrite repeat_length; exact Hi).
      apply nth_repeat.
  Qed.

  Lemma coeff_pzero : forall (n i : nat), (i < n)%nat -> coeff (pzero n) i = 0.
  Proof.
    intros n i Hi. unfold coeff, pzero. apply nth_repeat.
  Qed.

  Lemma pmul_zero_l : forall n q, pmul n (pzero n) q = pzero n.
  Proof.
    intros n q. unfold pmul.
    transitivity (map (fun _ : nat => 0) (seq 0 n)).
    - apply map_ext_in. intros k Hk. apply in_seq in Hk.
      unfold pmul_coeff.
      transitivity (sumZ (map (fun _ : nat => 0) (seq 0 n))).
      + f_equal. apply map_ext_in. intros i Hi. apply in_seq in Hi.
        cbv beta. rewrite coeff_pzero by lia. ring.
      + apply sumZ_map_zero.
    - rewrite map_const_seq_repeat. reflexivity.
  Qed.

  (** Module vectors and matrix-vector products over the ring. *)
  Definition vec := list poly.

  Fixpoint vadd (v w : vec) : vec :=
    match v, w with
    | [], _ => w
    | _, [] => v
    | p :: v', q :: w' => padd p q :: vadd v' w'
    end.

  Definition vscale (c : Z) (v : vec) : vec := map (pscale c) v.

  Lemma vadd_comm : forall v w, vadd v w = vadd w v.
  Proof.
    induction v as [|p v IH]; intros [|q w]; simpl;
      try reflexivity.
    rewrite padd_comm, IH. reflexivity.
  Qed.

  Fixpoint zip_pmul (n : nat) (v w : vec) : list poly :=
    match v, w with
    | p :: v', q :: w' => pmul n p q :: zip_pmul n v' w'
    | _, _ => []
    end.

  Definition dot (n : nat) (v w : vec) : poly :=
    fold_right padd (pzero n) (zip_pmul n v w).

  Definition matvec (n : nat) (m : list vec) (v : vec) : vec :=
    map (fun row => dot n row v) m.

  Lemma matvec_length : forall n m v,
    length (matvec n m v) = length m.
  Proof.
    intros. unfold matvec. apply map_length.
  Qed.

  (** NTT in evaluation form: values at odd powers of a primitive
      2n-th root of unity, modulo q. Inverse NTT and round-trip
      correctness are OPEN obligations, not claimed here. *)
  Definition peval_mod (q : Z) (p : poly) (x : Z) : Z :=
    sumZ (map (fun i => coeff p i * x ^ Z.of_nat i)
           (seq 0 (length p))) mod q.

  Definition ntt (q zeta : Z) (n : nat) (p : poly) : poly :=
    map (fun j => peval_mod q p (zeta ^ Z.of_nat (2 * j + 1)))
        (seq 0 n).

  Lemma ntt_length : forall q zeta n p, length (ntt q zeta n p) = n.
  Proof.
    intros. unfold ntt. rewrite map_length, seq_length.
    reflexivity.
  Qed.

End Lattice.
