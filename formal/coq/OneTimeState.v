(* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 *)
(* Copyright (C) 2026 SnapKitty West *)
(* Status: PROVED-CORE *)

From Coq Require Import List Lia.
Import ListNotations.

(** * Durable one-time signing state machine

    Monotonic single-use state for one-time signing material.
    Commit (durable persistence) must precede Emit; a crash
    after Commit recovers as Used, never as Unused; Corrupt
    state fails closed on every event. This is the formal
    specification the production Vault binding must implement;
    it makes no claim about any particular storage backend. *)

Inductive ots_state : Type :=
  | Unused
  | Committed
  | Used
  | Corrupt.

Inductive ots_event : Type :=
  | Commit
  | Emit
  | Crash
  | Recover.

(** None = fail-closed rejection. *)
Definition ots_step (s : ots_state) (e : ots_event)
  : option ots_state :=
  match s, e with
  | Unused, Commit => Some Committed
  | Unused, Crash => Some Unused
  | Unused, Recover => Some Unused
  | Committed, Emit => Some Used
  | Committed, Crash => Some Used
  | Committed, Recover => Some Used
  | Used, Crash => Some Used
  | Used, Recover => Some Used
  | _, _ => None
  end.

Definition ots_rank (s : ots_state) : nat :=
  match s with
  | Unused => 0
  | Committed => 1
  | Used => 2
  | Corrupt => 3
  end.

(** Emit succeeds only from Committed, and lands in Used:
    no signature is emitted before durable commit. *)
Lemma emit_only_from_committed : forall s s',
  ots_step s Emit = Some s' -> s = Committed /\ s' = Used.
Proof.
  intros [] s' H; simpl in H; try discriminate.
  injection H as H. auto.
Qed.

(** Corrupt state fails closed on every event. *)
Lemma corrupt_fail_closed : forall e,
  ots_step Corrupt e = None.
Proof. intros []; reflexivity. Qed.

(** Used is absorbing: no event returns to Unused or Committed,
    and Emit from Used is rejected. *)
Lemma used_absorbing : forall e s',
  ots_step Used e = Some s' -> s' = Used.
Proof.
  intros [] s' H; simpl in H; try discriminate.
  - injection H as H. symmetry. exact H.
  - injection H as H. symmetry. exact H.
Qed.

Lemma used_emit_rejected : ots_step Used Emit = None.
Proof. reflexivity. Qed.

(** Crash after commit recovers as consumed, never reusable. *)
Lemma crash_after_commit_consumed :
  ots_step Committed Crash = Some Used.
Proof. reflexivity. Qed.

(** Rank never decreases on a successful transition. *)
Lemma rank_monotonic : forall s e s',
  ots_step s e = Some s' ->
  (ots_rank s <= ots_rank s')%nat.
Proof.
  intros [] [] s' H; simpl in H; try discriminate;
    injection H as H; subst; simpl; lia.
Qed.

Fixpoint ots_run (s : ots_state) (es : list ots_event)
  : option ots_state :=
  match es with
  | [] => Some s
  | e :: es' =>
      match ots_step s e with
      | Some s' => ots_run s' es'
      | None => None
      end
  end.

(** Once a run reaches Used, every continuation either stays
    in Used or is rejected; it can never sign again. *)
Lemma run_used_no_reuse : forall es s',
  ots_run Used es = Some s' -> s' = Used.
Proof.
  induction es as [|e es IH]; intros s' H; simpl in H.
  - injection H as H. symmetry. exact H.
  - destruct e; simpl in H; try discriminate.
    + apply IH. exact H.
    + apply IH. exact H.
Qed.

(** A full lifecycle trace emits at most once: after Commit
    then Emit, any further Emit in the trace is rejected. *)
Lemma emit_at_most_once : forall es,
  ots_run Unused (Commit :: Emit :: es) = ots_run Used es.
Proof. intro es. reflexivity. Qed.
