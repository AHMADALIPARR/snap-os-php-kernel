-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
-- Copyright (C) 2026 SnapKitty West
-- Status: PROVED-CORE

/- Durable one-time signing state machine.

   Monotonic single-use state for one-time signing material.
   Commit (durable persistence) must precede Emit; a crash
   after Commit recovers as Used, never as Unused; Corrupt
   state fails closed on every event. This is the formal
   specification the production Vault binding must implement;
   it makes no claim about any particular storage backend. -/

namespace OneTimeState

inductive State where
  | unused
  | committed
  | used
  | corrupt
deriving DecidableEq

inductive Event where
  | commit
  | emit
  | crash
  | recover
deriving DecidableEq

/-- none = fail-closed rejection. -/
def step : State → Event → Option State
  | .unused, .commit => some .committed
  | .unused, .crash => some .unused
  | .unused, .recover => some .unused
  | .committed, .emit => some .used
  | .committed, .crash => some .used
  | .committed, .recover => some .used
  | .used, .crash => some .used
  | .used, .recover => some .used
  | _, _ => none

def rank : State → Nat
  | .unused => 0
  | .committed => 1
  | .used => 2
  | .corrupt => 3

/-- Emit succeeds only from Committed, and lands in Used:
    no signature is emitted before durable commit. -/
theorem emit_only_from_committed (s s' : State)
    (h : step s .emit = some s') :
    s = .committed ∧ s' = .used := by
  cases s <;> simp [step] at h
  exact ⟨rfl, h.symm⟩

/-- Corrupt state fails closed on every event. -/
theorem corrupt_fail_closed (e : Event) :
    step .corrupt e = none := by
  cases e <;> rfl

/-- Used is absorbing: no event returns to Unused or
    Committed, and Emit from Used is rejected. -/
theorem used_absorbing (e : Event) (s' : State)
    (h : step .used e = some s') : s' = .used := by
  cases e <;> simp [step] at h
  · exact h.symm
  · exact h.symm

theorem used_emit_rejected : step .used .emit = none := rfl

/-- Crash after commit recovers as consumed, never reusable. -/
theorem crash_after_commit_consumed :
    step .committed .crash = some .used := rfl

/-- Rank never decreases on a successful transition. -/
theorem rank_monotonic (s : State) (e : Event) (s' : State)
    (h : step s e = some s') : rank s ≤ rank s' := by
  cases s <;> cases e <;> simp [step] at h <;> subst h <;> decide

def run : State → List Event → Option State
  | s, [] => some s
  | s, e :: es =>
      match step s e with
      | some s' => run s' es
      | none => none

/-- Once a run reaches Used, every continuation either stays
    in Used or is rejected; it can never sign again. -/
theorem run_used_no_reuse : ∀ (es : List Event) (s' : State),
    run .used es = some s' → s' = .used
  | [], _, h => by
      simp [run] at h
      exact h.symm
  | .commit :: _, _, h => by simp [run, step] at h
  | .emit :: _, _, h => by simp [run, step] at h
  | .crash :: es, s', h => run_used_no_reuse es s' h
  | .recover :: es, s', h => run_used_no_reuse es s' h

/-- A full lifecycle trace emits at most once: after Commit
    then Emit, any further Emit in the trace is rejected. -/
theorem emit_at_most_once (es : List Event) :
    run .unused (.commit :: .emit :: es) = run .used es := rfl

end OneTimeState
