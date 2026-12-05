-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
-- Copyright (C) 2026 SnapKitty West
-- Status: PROVED-CORE

/-!
# Lamport one-time signatures (hash-based, post-quantum)

Lean 4 mirror of `formal/coq/LamportOTS.v`, proving equivalent
propositions. Correctness holds for any `Hash`. Computational
unforgeability requires preimage/collision resistance and is
stated as an explicit assumption (`hashInjective`), never derived
from correctness. Production enforcement additionally requires the
`consumed` state to be persisted durably; the state machine here
is the functional specification of that rule.
-/

namespace SnapOS.Lamport

variable (Hash : Nat → Nat)

abbrev SecretKey := List (Nat × Nat)
abbrev PublicKey := List (Nat × Nat)
abbrev Signature := List Nat
abbrev Message := List Bool

def pubOf (sk : SecretKey) : PublicKey :=
  sk.map fun p => (Hash p.1, Hash p.2)

def sign : SecretKey → Message → Signature
  | (x0, x1) :: sk, b :: m => (if b then x1 else x0) :: sign sk m
  | _, _ => []

def verify : PublicKey → Message → Signature → Bool
  | (h0, h1) :: pk, b :: m, s :: sig =>
      (Hash s == (if b then h1 else h0)) && verify pk m sig
  | [], [], [] => true
  | _, _, _ => false

theorem sign_verify_correct (sk : SecretKey) (m : Message)
    (h : sk.length = m.length) :
    verify Hash (pubOf Hash sk) m (sign sk m) = true := by
  induction sk generalizing m with
  | nil =>
    cases m with
    | nil => rfl
    | cons b m => simp at h
  | cons p sk ih =>
    obtain ⟨x0, x1⟩ := p
    cases m with
    | nil => simp at h
    | cons b m =>
      have hlen : sk.length = m.length := by
        simpa using h
      cases b <;> simp [pubOf, sign, verify] <;> exact ih m hlen

theorem sign_length (sk : SecretKey) (m : Message)
    (h : sk.length = m.length) :
    (sign sk m).length = m.length := by
  induction sk generalizing m with
  | nil =>
    cases m with
    | nil => rfl
    | cons b m => simp at h
  | cons p sk ih =>
    obtain ⟨x0, x1⟩ := p
    cases m with
    | nil => simp at h
    | cons b m =>
      have hlen : sk.length = m.length := by simpa using h
      cases b <;> simp [sign, ih m hlen]

theorem verify_lengths (pk : PublicKey) (m : Message) (sig : Signature)
    (h : verify Hash pk m sig = true) :
    pk.length = m.length ∧ sig.length = m.length := by
  induction pk generalizing m sig with
  | nil =>
    cases m with
    | nil =>
      cases sig with
      | nil => exact ⟨rfl, rfl⟩
      | cons s sig => simp [verify] at h
    | cons b m =>
      cases sig with
      | nil => simp [verify] at h
      | cons s sig => simp [verify] at h
  | cons p pk ih =>
    obtain ⟨h0, h1⟩ := p
    cases m with
    | nil =>
      cases sig with
      | nil => simp [verify] at h
      | cons s sig => simp [verify] at h
    | cons b m =>
      cases sig with
      | nil => simp [verify] at h
      | cons s sig =>
        simp only [verify, Bool.and_eq_true] at h
        obtain ⟨-, hrest⟩ := h
        obtain ⟨h1, h2⟩ := ih m sig hrest
        simp [h1, h2]

theorem pubOf_length (sk : SecretKey) :
    (pubOf Hash sk).length = sk.length := by
  simp [pubOf]

/-- Key generation from explicitly supplied entropy: one pair of
secret preimages per message bit, supplied by the caller (CSPRNG
output in production). -/
def keygen (entropy : List (Nat × Nat)) : SecretKey × PublicKey :=
  (entropy, pubOf Hash entropy)

theorem keygen_correct (entropy : List (Nat × Nat)) (m : Message)
    (h : entropy.length = m.length) :
    verify Hash (keygen Hash entropy).2 m
      (sign (keygen Hash entropy).1 m) = true :=
  sign_verify_correct Hash entropy m h

inductive KeyState where
  | unused (sk : SecretKey)
  | consumed

/-- Atomic sign-and-consume. Succeeds only from `unused` with
exact length match; the resulting state is `consumed`. Failure
returns `none` with no successor state. -/
def signOnce (st : KeyState) (m : Message) :
    Option (Signature × KeyState) :=
  match st with
  | .unused sk =>
      if sk.length = m.length then some (sign sk m, .consumed)
      else none
  | .consumed => none

theorem consumed_rejected (m : Message) :
    signOnce .consumed m = none :=
  rfl

theorem signOnce_atomic (sk : SecretKey) (m : Message)
    (sig : Signature) (st : KeyState)
    (h : signOnce (.unused sk) m = some (sig, st)) :
    st = .consumed := by
  have h' : (if sk.length = m.length then
      some (sign sk m, KeyState.consumed) else none) =
      some (sig, st) := h
  by_cases hlen : sk.length = m.length
  · simp [hlen] at h'
    exact h'.2.symm
  · simp [hlen] at h'

theorem signOnce_correct (sk : SecretKey) (m : Message)
    (sig : Signature) (st : KeyState)
    (h : signOnce (.unused sk) m = some (sig, st)) :
    verify Hash (pubOf Hash sk) m sig = true := by
  have h' : (if sk.length = m.length then
      some (sign sk m, KeyState.consumed) else none) =
      some (sig, st) := h
  by_cases hlen : sk.length = m.length
  · simp [hlen] at h'
    rw [← h'.1]
    exact sign_verify_correct Hash sk m hlen
  · simp [hlen] at h'

theorem signOnce_length (sk : SecretKey) (m : Message)
    (sig : Signature) (st : KeyState)
    (h : signOnce (.unused sk) m = some (sig, st)) :
    sig.length = m.length := by
  have h' : (if sk.length = m.length then
      some (sign sk m, KeyState.consumed) else none) =
      some (sig, st) := h
  by_cases hlen : sk.length = m.length
  · simp [hlen] at h'
    rw [← h'.1]
    exact sign_length sk m hlen
  · simp [hlen] at h'

/-- One-time property: after any successful sign, no second sign
is admitted from the resulting state. -/
theorem one_time (sk : SecretKey) (m : Message) (sig : Signature)
    (st : KeyState) (m2 : Message)
    (h : signOnce (.unused sk) m = some (sig, st)) :
    signOnce st m2 = none := by
  rw [signOnce_atomic sk m sig st h]
  rfl

/-- State preservation under failure: a rejected sign does not
consume the key. -/
theorem failed_sign_preserves (sk : SecretKey) (m : Message)
    (_h : signOnce (.unused sk) m = none)
    (m2 : Message) (hlen : sk.length = m2.length) :
    ∃ sig, signOnce (.unused sk) m2 = some (sig, .consumed) := by
  refine ⟨sign sk m2, ?_⟩
  show (if sk.length = m2.length then
      some (sign sk m2, KeyState.consumed) else none) =
      some (sign sk m2, KeyState.consumed)
  simp [hlen]

/-- Explicit computational assumption for binding lemmas. A
production hash is not injective; its security is computational
collision resistance. Inventoried as an assumption. -/
def hashInjective (Hash : Nat → Nat) : Prop :=
  ∀ x y : Nat, Hash x = Hash y → x = y

theorem verify_unique_signature (hinj : hashInjective Hash)
    (pk : PublicKey) (m : Message) (sig sig' : Signature)
    (h : verify Hash pk m sig = true)
    (h' : verify Hash pk m sig' = true) :
    sig = sig' := by
  induction pk generalizing m sig sig' with
  | nil =>
    cases m with
    | nil =>
      cases sig with
      | nil =>
        cases sig' with
        | nil => rfl
        | cons s' sig' => simp [verify] at h'
      | cons s sig => simp [verify] at h
    | cons b m =>
      cases sig with
      | nil => simp [verify] at h
      | cons s sig => simp [verify] at h
  | cons p pk ih =>
    obtain ⟨h0, h1⟩ := p
    cases m with
    | nil =>
      cases sig with
      | nil => simp [verify] at h
      | cons s sig => simp [verify] at h
    | cons b m =>
      cases sig with
      | nil => simp [verify] at h
      | cons s sig =>
        cases sig' with
        | nil => simp [verify] at h'
        | cons s' sig' =>
          simp only [verify, Bool.and_eq_true, beq_iff_eq] at h h'
          obtain ⟨hs, hrest⟩ := h
          obtain ⟨hs', hrest'⟩ := h'
          have hss : s = s' := hinj s s' (by rw [hs, hs'])
          subst hss
          congr 1
          exact ih m sig sig' hrest hrest'

end SnapOS.Lamport
