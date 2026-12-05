(* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 *)
(* Copyright (C) 2026 SnapKitty West *)
(* Status: PROVED-CORE *)

From Coq Require Import List Bool Arith Lia.
Import ListNotations.

(** * Merkle trees and inclusion proofs (hash-based, post-quantum)

    Inductive tree over abstract leaf/pair hash functions.
    Inclusion-proof correctness holds for any [HashLeaf]/[Hash2].
    Binding (a proof cannot open to a different leaf) additionally
    requires collision resistance; that assumption is not baked in
    here and must be stated explicitly wherever used. *)

Section Merkle.

  Variable HashLeaf : nat -> nat.
  Variable Hash2 : nat -> nat -> nat.

  Inductive mtree : Type :=
  | Leaf (data : nat)
  | Node (l r : mtree).

  Fixpoint root (t : mtree) : nat :=
    match t with
    | Leaf d => HashLeaf d
    | Node l r => Hash2 (root l) (root r)
    end.

  (** Inclusion proof: sibling hashes from leaf to root.
      The boolean says whether the sibling sits on the right. *)
  Definition proof := list (nat * bool).

  Fixpoint leaf_at (t : mtree) (path : list bool) : option nat :=
    match t, path with
    | Leaf d, [] => Some d
    | Node l _, false :: p => leaf_at l p
    | Node _ r, true :: p => leaf_at r p
    | _, _ => None
    end.

  Fixpoint prove (t : mtree) (path : list bool) : proof :=
    match t, path with
    | Node l r, false :: p => prove l p ++ [(root r, true)]
    | Node l r, true :: p => prove r p ++ [(root l, false)]
    | _, _ => []
    end.

  Fixpoint verify (h : nat) (pr : proof) : nat :=
    match pr with
    | [] => h
    | (sib, true) :: pr' => verify (Hash2 h sib) pr'
    | (sib, false) :: pr' => verify (Hash2 sib h) pr'
    end.

  Lemma verify_app :
    forall (h : nat) (p1 p2 : proof),
      verify h (p1 ++ p2) = verify (verify h p1) p2.
  Proof.
    intros h p1. revert h.
    induction p1 as [| [sib side] p1 IH]; intro h; simpl.
    - reflexivity.
    - destruct side; simpl; apply IH.
  Qed.

  (** Every leaf's inclusion proof folds back to the tree root. *)
  Theorem inclusion_correct :
    forall (t : mtree) (path : list bool) (d : nat),
      leaf_at t path = Some d ->
      verify (HashLeaf d) (prove t path) = root t.
  Proof.
    induction t as [d0 | l IHl r IHr]; intros [| b path] d H;
      simpl in *; try discriminate.
    - injection H as H. subst d. reflexivity.
    - destruct b; simpl in *.
      + rewrite verify_app. rewrite (IHr path d H). reflexivity.
      + rewrite verify_app. rewrite (IHl path d H). reflexivity.
  Qed.

  (** Proof length equals path length: one sibling per level. *)
  Theorem prove_length :
    forall (t : mtree) (path : list bool) (d : nat),
      leaf_at t path = Some d ->
      length (prove t path) = length path.
  Proof.
    induction t as [d0 | l IHl r IHr]; intros [| b path] d H;
      simpl in *; try discriminate.
    - reflexivity.
    - destruct b; simpl in *;
        rewrite app_length; simpl;
        rewrite (IHr path d H) || rewrite (IHl path d H); lia.
  Qed.

End Merkle.

(** * Merkle extension: canonical construction, depth consistency,
      conditional soundness, fail-closed path verification

    Leaf and internal-node hashing are domain-separated by
    construction: [HashLeaf] and [Hash2] are distinct functions,
    and [domain_separated] below states the separation assumption
    explicitly for production instantiations (e.g. tagged hashing
    H(0x00||leaf) vs H(0x01||left||right)). Correctness theorems
    hold for any hash functions; soundness is conditional on the
    explicitly stated injectivity assumptions, which model
    computational collision resistance. *)

Section MerkleExtended.

  Variable HashLeaf : nat -> nat.
  Variable Hash2 : nat -> nat -> nat.

  Fixpoint leaves (t : mtree) : list nat :=
    match t with
    | Leaf d => [d]
    | Node l r => leaves l ++ leaves r
    end.

  Fixpoint depth (t : mtree) : nat :=
    match t with
    | Leaf _ => 0
    | Node l r => S (Nat.max (depth l) (depth r))
    end.

  (** Canonical balanced construction: repeatedly pair adjacent
      trees, promoting an odd last tree, until one tree remains. *)
  Fixpoint build_level (ts : list mtree) : list mtree :=
    match ts with
    | [] => []
    | [t] => [t]
    | t1 :: t2 :: rest => Node t1 t2 :: build_level rest
    end.

  Fixpoint build_fuel (fuel : nat) (ts : list mtree) : mtree :=
    match ts with
    | [] => Leaf 0
    | [t] => t
    | _ :: _ :: _ =>
        match fuel with
        | O => Leaf 0
        | S f => build_fuel f (build_level ts)
        end
    end.

  Definition build (ds : list nat) : mtree :=
    build_fuel (length ds) (map Leaf ds).

  Lemma leaves_build_level_aux :
    forall n ts, length ts = n ->
      flat_map leaves (build_level ts) = flat_map leaves ts.
  Proof.
    induction n as [n IH] using lt_wf_ind. intros ts Hlen.
    destruct ts as [|t1 [|t2 rest]]; simpl in *; try reflexivity.
    rewrite app_assoc. f_equal.
    apply (IH (length rest)); [lia | reflexivity].
  Qed.

  Lemma leaves_build_level :
    forall ts, flat_map leaves (build_level ts) = flat_map leaves ts.
  Proof.
    intro ts. apply (leaves_build_level_aux (length ts) ts eq_refl).
  Qed.

  Lemma length_build_level_le_aux :
    forall n ts, length ts = n -> length (build_level ts) <= length ts.
  Proof.
    induction n as [n IH] using lt_wf_ind. intros ts Hlen.
    destruct ts as [|t1 [|t2 rest]]; simpl in *; try lia.
    assert (length (build_level rest) <= length rest)
      by exact (IH (length rest) ltac:(lia) rest eq_refl).
    lia.
  Qed.

  Lemma length_build_level_le :
    forall ts, length (build_level ts) <= length ts.
  Proof.
    intro ts.
    apply (length_build_level_le_aux (length ts) ts eq_refl).
  Qed.

  Lemma build_level_nonempty :
    forall ts, ts <> [] -> build_level ts <> [].
  Proof.
    intros [|t1 [|t2 rest]] Hne; simpl; congruence.
  Qed.

  Lemma leaves_build_fuel :
    forall f ts, ts <> [] -> length ts <= S f ->
      leaves (build_fuel f ts) = flat_map leaves ts.
  Proof.
    induction f as [|f IH]; intros ts Hne Hlen;
      destruct ts as [|t1 [|t2 rest]]; simpl in *;
      try congruence; try lia.
    - rewrite app_nil_r. reflexivity.
    - rewrite app_nil_r. reflexivity.
    - cbn [build_fuel].
      rewrite IH.
      + simpl. rewrite app_assoc. f_equal. apply leaves_build_level.
      + simpl. congruence.
      + simpl. pose proof (length_build_level_le rest). lia.
  Qed.

  Theorem leaves_build :
    forall ds, ds <> [] -> leaves (build ds) = ds.
  Proof.
    intros ds Hne. unfold build.
    assert (Hflat : forall ds, flat_map leaves (map Leaf ds) = ds).
    { intro ds'. induction ds' as [|d ds' IH]; simpl;
        [reflexivity | rewrite IH; reflexivity]. }
    rewrite leaves_build_fuel.
    - apply Hflat.
    - destruct ds; simpl; congruence.
    - rewrite map_length. lia.
  Qed.

  Theorem build_singleton_root :
    forall d, root HashLeaf Hash2 (build [d]) = HashLeaf d.
  Proof. reflexivity. Qed.

  Theorem build_pair_root :
    forall d1 d2,
      root HashLeaf Hash2 (build [d1; d2]) =
      Hash2 (HashLeaf d1) (HashLeaf d2).
  Proof. reflexivity. Qed.

  (** Path-length / tree-depth consistency. *)
  Theorem path_length_le_depth :
    forall t path d,
      leaf_at t path = Some d -> length path <= depth t.
  Proof.
    induction t as [d0 | l IHl r IHr]; intros [|b path] d H;
      simpl in *; try discriminate; try lia.
    destruct b; simpl in *;
      [pose proof (IHr path d H) | pose proof (IHl path d H)]; lia.
  Qed.

  (** Explicit computational assumptions (collision resistance
      model). Inventoried, never derived from correctness. *)
  Definition leaf_injective : Prop :=
    forall x y : nat, HashLeaf x = HashLeaf y -> x = y.
  Definition node_injective : Prop :=
    forall a b c d : nat, Hash2 a b = Hash2 c d -> a = c /\ b = d.
  Definition domain_separated : Prop :=
    forall (x a b : nat), HashLeaf x <> Hash2 a b.

  (** Conditional authentication soundness: under leaf/node
      injectivity, any leaf value whose inclusion proof folds to
      the root at a given path is the leaf actually at that path.
      This binds leaf index (path) and value together. *)
  Theorem opening_binds_leaf :
    leaf_injective -> node_injective ->
    forall t path d d',
      leaf_at t path = Some d ->
      verify Hash2 (HashLeaf d') (prove HashLeaf Hash2 t path) =
        root HashLeaf Hash2 t ->
      d' = d.
  Proof.
    intros Hleaf Hnode t. induction t as [d0 | l IHl r IHr];
      intros [|b path] d d' Hleaf_at Hverify;
      simpl in *; try discriminate.
    - injection Hleaf_at as Hleaf_at. subst d.
      apply Hleaf. exact Hverify.
    - destruct b; simpl in *.
      + rewrite verify_app in Hverify. simpl in Hverify.
        apply Hnode in Hverify. destruct Hverify as [_ Hverify].
        apply (IHr path d d' Hleaf_at Hverify).
      + rewrite verify_app in Hverify. simpl in Hverify.
        apply Hnode in Hverify. destruct Hverify as [Hverify _].
        apply (IHl path d d' Hleaf_at Hverify).
  Qed.

  (** Fail-closed path verification API: malformed paths and
      inconsistent indices are rejected, never defaulted. *)
  Definition verify_path (t : mtree) (path : list bool) (d : nat)
    : bool :=
    match leaf_at t path with
    | Some d' =>
        Nat.eqb d d' &&
        Nat.eqb (verify Hash2 (HashLeaf d)
                   (prove HashLeaf Hash2 t path))
                (root HashLeaf Hash2 t)
    | None => false
    end.

  Theorem verify_path_correct :
    forall t path d,
      leaf_at t path = Some d -> verify_path t path d = true.
  Proof.
    intros t path d H. unfold verify_path. rewrite H.
    rewrite Nat.eqb_refl. simpl.
    rewrite (inclusion_correct HashLeaf Hash2 t path d H).
    apply Nat.eqb_refl.
  Qed.

  Theorem verify_path_rejects_malformed :
    forall t path d,
      leaf_at t path = None -> verify_path t path d = false.
  Proof.
    intros t path d H. unfold verify_path. rewrite H. reflexivity.
  Qed.

  Theorem verify_path_sound :
    forall t path d,
      verify_path t path d = true -> leaf_at t path = Some d.
  Proof.
    intros t path d H. unfold verify_path in H.
    destruct (leaf_at t path) as [d'|] eqn:E; [| discriminate].
    apply andb_true_iff in H. destruct H as [H _].
    apply Nat.eqb_eq in H. subst d'. reflexivity.
  Qed.

End MerkleExtended.
