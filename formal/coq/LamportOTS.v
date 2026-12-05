(* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 *)
(* Copyright (C) 2026 SnapKitty West *)
(* Status: PROVED-CORE *)

From Coq Require Import List Bool Arith Lia.
Import ListNotations.

(** * Lamport one-time signatures (hash-based, post-quantum)

    Inductive specification over an abstract hash function.
    Correctness holds for any [Hash]. Unforgeability additionally
    requires preimage resistance of [Hash]; that assumption is not
    baked in here and must be stated explicitly wherever used. *)

Section LamportOTS.

  Variable Hash : nat -> nat.

  (** One pair of secret preimages per message bit. *)
  Definition secret_key := list (nat * nat).
  (** Their hashes, in the same order. *)
  Definition public_key := list (nat * nat).
  (** One revealed preimage per message bit. *)
  Definition signature := list nat.
  Definition message := list bool.

  Definition pub_of (sk : secret_key) : public_key :=
    map (fun p => (Hash (fst p), Hash (snd p))) sk.

  Fixpoint sign (sk : secret_key) (m : message) : signature :=
    match sk, m with
    | (x0, x1) :: sk', b :: m' => (if b then x1 else x0) :: sign sk' m'
    | _, _ => []
    end.

  Fixpoint verify (pk : public_key) (m : message) (sig : signature) : bool :=
    match pk, m, sig with
    | (h0, h1) :: pk', b :: m', s :: sig' =>
        Nat.eqb (Hash s) (if b then h1 else h0) && verify pk' m' sig'
    | [], [], [] => true
    | _, _, _ => false
    end.

  (** Signing with the secret key always verifies against the
      corresponding public key. *)
  Theorem sign_verify_correct :
    forall (sk : secret_key) (m : message),
      length sk = length m ->
      verify (pub_of sk) m (sign sk m) = true.
  Proof.
    induction sk as [| [x0 x1] sk IH]; intros [| b m] Hlen;
      simpl in *; try discriminate; try reflexivity.
    destruct b; simpl; rewrite Nat.eqb_refl; simpl;
      apply IH; lia.
  Qed.

  (** A signature produced by [sign] has one element per message bit. *)
  Theorem sign_length :
    forall (sk : secret_key) (m : message),
      length sk = length m ->
      length (sign sk m) = length m.
  Proof.
    induction sk as [| [x0 x1] sk IH]; intros [| b m] Hlen;
      simpl in *; try discriminate; try reflexivity.
    destruct b; simpl; rewrite IH by lia; reflexivity.
  Qed.

  (** Verification only accepts when key, message and signature
      lengths agree; malformed shapes are rejected. *)
  Theorem verify_lengths :
    forall (pk : public_key) (m : message) (sig : signature),
      verify pk m sig = true ->
      length pk = length m /\ length sig = length m.
  Proof.
    induction pk as [| [h0 h1] pk IH]; intros [| b m] [| s sig] H;
      simpl in *; try discriminate.
    - split; reflexivity.
    - apply andb_true_iff in H. destruct H as [_ Hrest].
      destruct (IH m sig Hrest) as [H1 H2].
      split; simpl; lia.
  Qed.

  (** The public key has one pair per secret pair. *)
  Theorem pub_of_length :
    forall sk : secret_key, length (pub_of sk) = length sk.
  Proof.
    intro sk. unfold pub_of. rewrite map_length. reflexivity.
  Qed.

End LamportOTS.

(** * Lamport lifecycle: key generation and one-time consumption

    Functional correctness (this file) is separate from
    computational unforgeability, which requires preimage /
    collision resistance of [Hash] and is stated as an explicit
    assumption, never derived from correctness. Production
    enforcement additionally requires the [Consumed] state to be
    persisted durably across restarts and concurrency; the state
    machine here is the functional specification of that rule. *)

Section LamportLifecycle.

  Variable Hash : nat -> nat.

  (** Key generation from explicitly supplied entropy: one pair of
      secret preimages per message bit, supplied by the caller
      (CSPRNG output in production). No randomness is invented
      inside the specification. *)
  Definition keygen (entropy : list (nat * nat))
    : secret_key * public_key :=
    (entropy, pub_of Hash entropy).

  Theorem keygen_correct :
    forall (entropy : list (nat * nat)) (m : message),
      length entropy = length m ->
      verify Hash (snd (keygen entropy)) m
        (sign (fst (keygen entropy)) m) = true.
  Proof.
    intros entropy m Hlen. unfold keygen. simpl.
    apply sign_verify_correct. exact Hlen.
  Qed.

  Inductive key_state : Type :=
  | Unused (sk : secret_key)
  | Consumed.

  (** Atomic sign-and-consume. Succeeds only from [Unused] with
      exact length match; the resulting state is [Consumed].
      Failure returns [None] with no successor state, so the
      caller retains the previous state. *)
  Definition sign_once (st : key_state) (m : message)
    : option (signature * key_state) :=
    match st with
    | Unused sk =>
        if Nat.eqb (length sk) (length m)
        then Some (sign sk m, Consumed)
        else None
    | Consumed => None
    end.

  Theorem consumed_rejected :
    forall m : message, sign_once Consumed m = None.
  Proof. reflexivity. Qed.

  Theorem sign_once_atomic :
    forall (sk : secret_key) (m : message) (sig : signature)
      (st : key_state),
      sign_once (Unused sk) m = Some (sig, st) -> st = Consumed.
  Proof.
    intros sk m sig st H. unfold sign_once in H.
    destruct (Nat.eqb (length sk) (length m)); [congruence | discriminate].
  Qed.

  Theorem sign_once_correct :
    forall (sk : secret_key) (m : message) (sig : signature)
      (st : key_state),
      sign_once (Unused sk) m = Some (sig, st) ->
      verify Hash (pub_of Hash sk) m sig = true.
  Proof.
    intros sk m sig st H. unfold sign_once in H.
    destruct (Nat.eqb (length sk) (length m)) eqn:Hlen; [| discriminate].
    apply Nat.eqb_eq in Hlen.
    assert (verify Hash (pub_of Hash sk) m (sign sk m) = true)
      by (apply sign_verify_correct; exact Hlen).
    congruence.
  Qed.

  Theorem sign_once_length :
    forall (sk : secret_key) (m : message) (sig : signature)
      (st : key_state),
      sign_once (Unused sk) m = Some (sig, st) ->
      length sig = length m.
  Proof.
    intros sk m sig st H. unfold sign_once in H.
    destruct (Nat.eqb (length sk) (length m)) eqn:Hlen; [| discriminate].
    apply Nat.eqb_eq in Hlen.
    assert (length (sign sk m) = length m)
      by (apply sign_length; exact Hlen).
    congruence.
  Qed.

  (** One-time property: after any successful sign, no second
      sign is admitted from the resulting state. *)
  Theorem one_time :
    forall (sk : secret_key) (m : message) (sig : signature)
      (st : key_state) (m2 : message),
      sign_once (Unused sk) m = Some (sig, st) ->
      sign_once st m2 = None.
  Proof.
    intros sk m sig st m2 H.
    rewrite (sign_once_atomic sk m sig st H). reflexivity.
  Qed.

  (** State preservation under failure: a rejected sign does not
      consume the key; it remains usable for a correctly-sized
      message. *)
  Theorem failed_sign_preserves :
    forall (sk : secret_key) (m : message),
      sign_once (Unused sk) m = None ->
      forall m2 : message, length sk = length m2 ->
        exists sig, sign_once (Unused sk) m2 = Some (sig, Consumed).
  Proof.
    intros sk m _ m2 Hlen. unfold sign_once.
    destruct (Nat.eqb (length sk) (length m2)) eqn:E.
    - exists (sign sk m2). reflexivity.
    - apply Nat.eqb_neq in E. congruence.
  Qed.

  (** Explicit computational assumption for binding lemmas. A
      production hash is not injective; its security is
      computational collision resistance. This predicate is the
      formal-model assumption and must be inventoried as such. *)
  Definition hash_injective : Prop :=
    forall x y : nat, Hash x = Hash y -> x = y.

  (** Under [hash_injective], an accepted signature for a given
      key and message is unique. *)
  Theorem verify_unique_signature :
    hash_injective ->
    forall (pk : public_key) (m : message)
      (sig sig' : signature),
      verify Hash pk m sig = true ->
      verify Hash pk m sig' = true ->
      sig = sig'.
  Proof.
    intros Hinj pk. induction pk as [| [h0 h1] pk IH];
      intros [| b m] [| s sig] [| s' sig'] H H';
      simpl in *; try discriminate; try reflexivity.
    apply andb_true_iff in H. destruct H as [Hs Hrest].
    apply andb_true_iff in H'. destruct H' as [Hs' Hrest'].
    apply Nat.eqb_eq in Hs. apply Nat.eqb_eq in Hs'.
    assert (s = s') by (apply Hinj; congruence).
    subst s'. f_equal. apply (IH m sig sig' Hrest Hrest').
  Qed.

End LamportLifecycle.
