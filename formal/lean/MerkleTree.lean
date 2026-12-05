-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
-- Copyright (C) 2026 SnapKitty West
-- Status: PROVED-CORE

/-!
# Merkle trees and inclusion proofs (hash-based, post-quantum)

Lean 4 mirror of `formal/coq/MerkleTree.v`, proving equivalent
propositions. Leaf and internal-node hashing are domain-separated
by construction (`HashLeaf` vs `Hash2`); `domainSeparated` states
the separation assumption explicitly. Correctness holds for any
hash functions; soundness is conditional on explicitly stated
injectivity assumptions modelling collision resistance.
-/

namespace SnapOS.Merkle

variable (HashLeaf : Nat → Nat) (Hash2 : Nat → Nat → Nat)

inductive MTree where
  | leaf (data : Nat)
  | node (l r : MTree)

def root : MTree → Nat
  | .leaf d => HashLeaf d
  | .node l r => Hash2 (root l) (root r)

abbrev Proof := List (Nat × Bool)

def leafAt : MTree → List Bool → Option Nat
  | .leaf d, [] => some d
  | .node l _, false :: p => leafAt l p
  | .node _ r, true :: p => leafAt r p
  | _, _ => none

def prove : MTree → List Bool → Proof
  | .node l r, false :: p =>
      prove l p ++ [(root HashLeaf Hash2 r, true)]
  | .node l r, true :: p =>
      prove r p ++ [(root HashLeaf Hash2 l, false)]
  | _, _ => []

def verify : Nat → Proof → Nat
  | h, [] => h
  | h, (sib, true) :: pr => verify (Hash2 h sib) pr
  | h, (sib, false) :: pr => verify (Hash2 sib h) pr

theorem verify_app (h : Nat) (p1 p2 : Proof) :
    verify Hash2 h (p1 ++ p2) = verify Hash2 (verify Hash2 h p1) p2 := by
  induction p1 generalizing h with
  | nil => rfl
  | cons x p1 ih =>
    obtain ⟨sib, side⟩ := x
    cases side <;> simp [verify, ih]

theorem inclusion_correct (t : MTree) (path : List Bool) (d : Nat)
    (h : leafAt t path = some d) :
    verify Hash2 (HashLeaf d) (prove HashLeaf Hash2 t path) =
      root HashLeaf Hash2 t := by
  induction t generalizing path with
  | leaf d0 =>
    cases path with
    | nil =>
      simp [leafAt] at h
      subst h
      rfl
    | cons b path => simp [leafAt] at h
  | node l r ihl ihr =>
    cases path with
    | nil => simp [leafAt] at h
    | cons b path =>
      cases b with
      | false =>
        simp only [leafAt] at h
        simp [prove, root, verify_app, verify, ihl path h]
      | true =>
        simp only [leafAt] at h
        simp [prove, root, verify_app, verify, ihr path h]

theorem prove_length (t : MTree) (path : List Bool) (d : Nat)
    (h : leafAt t path = some d) :
    (prove HashLeaf Hash2 t path).length = path.length := by
  induction t generalizing path with
  | leaf d0 =>
    cases path with
    | nil => rfl
    | cons b path => simp [leafAt] at h
  | node l r ihl ihr =>
    cases path with
    | nil => simp [leafAt] at h
    | cons b path =>
      cases b with
      | false =>
        simp only [leafAt] at h
        simp [prove, ihl path h]
      | true =>
        simp only [leafAt] at h
        simp [prove, ihr path h]

def leaves : MTree → List Nat
  | .leaf d => [d]
  | .node l r => leaves l ++ leaves r

def depth : MTree → Nat
  | .leaf _ => 0
  | .node l r => Nat.max (depth l) (depth r) + 1

/-- Canonical balanced construction: repeatedly pair adjacent
trees, promoting an odd last tree, until one tree remains. -/
def buildLevel : List MTree → List MTree
  | [] => []
  | [t] => [t]
  | t1 :: t2 :: rest => .node t1 t2 :: buildLevel rest

def buildFuel : Nat → List MTree → MTree
  | _, [] => .leaf 0
  | _, [t] => t
  | 0, _ :: _ :: _ => .leaf 0
  | f + 1, t1 :: t2 :: rest =>
      buildFuel f (buildLevel (t1 :: t2 :: rest))

def build (ds : List Nat) : MTree :=
  buildFuel ds.length (ds.map .leaf)

theorem leaves_buildLevel_aux :
    ∀ n (ts : List MTree), ts.length ≤ n →
      (buildLevel ts).flatMap leaves = ts.flatMap leaves := by
  intro n
  induction n with
  | zero =>
    intro ts h
    cases ts with
    | nil => rfl
    | cons t ts => simp at h
  | succ n ih =>
    intro ts h
    cases ts with
    | nil => rfl
    | cons t1 ts =>
      cases ts with
      | nil => rfl
      | cons t2 rest =>
        simp only [buildLevel, List.flatMap_cons, leaves]
        rw [List.append_assoc]
        congr 1
        congr 1
        exact ih rest (by simp at h ⊢; omega)

theorem leaves_buildLevel (ts : List MTree) :
    (buildLevel ts).flatMap leaves = ts.flatMap leaves :=
  leaves_buildLevel_aux ts.length ts (Nat.le_refl _)

theorem length_buildLevel_le_aux :
    ∀ n (ts : List MTree), ts.length ≤ n →
      (buildLevel ts).length ≤ ts.length := by
  intro n
  induction n with
  | zero =>
    intro ts h
    cases ts with
    | nil => exact Nat.le_refl _
    | cons t ts => simp at h
  | succ n ih =>
    intro ts h
    cases ts with
    | nil => exact Nat.le_refl _
    | cons t1 ts =>
      cases ts with
      | nil => exact Nat.le_refl _
      | cons t2 rest =>
        have hrest : (buildLevel rest).length ≤ rest.length :=
          ih rest (by simp at h ⊢; omega)
        simp [buildLevel]
        omega

theorem length_buildLevel_le (ts : List MTree) :
    (buildLevel ts).length ≤ ts.length :=
  length_buildLevel_le_aux ts.length ts (Nat.le_refl _)

theorem leaves_buildFuel :
    ∀ f (ts : List MTree), ts ≠ [] → ts.length ≤ f + 1 →
      leaves (buildFuel f ts) = ts.flatMap leaves := by
  intro f
  induction f with
  | zero =>
    intro ts hne hlen
    cases ts with
    | nil => contradiction
    | cons t1 ts =>
      cases ts with
      | nil => simp [buildFuel]
      | cons t2 rest => simp at hlen
  | succ f ih =>
    intro ts hne hlen
    cases ts with
    | nil => contradiction
    | cons t1 ts =>
      cases ts with
      | nil => simp [buildFuel]
      | cons t2 rest =>
        have hne' : buildLevel (t1 :: t2 :: rest) ≠ [] := by
          simp [buildLevel]
        have hlen' :
            (buildLevel (t1 :: t2 :: rest)).length ≤ f + 1 := by
          have h1 := length_buildLevel_le rest
          simp [buildLevel] at hlen ⊢
          omega
        show leaves (buildFuel f (buildLevel (t1 :: t2 :: rest))) = _
        rw [ih _ hne' hlen', leaves_buildLevel]

theorem leaves_build (ds : List Nat) (h : ds ≠ []) :
    leaves (build ds) = ds := by
  have hflat : ∀ ds : List Nat,
      (ds.map MTree.leaf).flatMap leaves = ds := by
    intro ds
    induction ds with
    | nil => rfl
    | cons d ds ih => simp [leaves, ih]
  unfold build
  rw [leaves_buildFuel]
  · exact hflat ds
  · cases ds with
    | nil => contradiction
    | cons d ds => simp
  · simp

theorem build_singleton_root (d : Nat) :
    root HashLeaf Hash2 (build [d]) = HashLeaf d :=
  rfl

theorem build_pair_root (d1 d2 : Nat) :
    root HashLeaf Hash2 (build [d1, d2]) =
      Hash2 (HashLeaf d1) (HashLeaf d2) :=
  rfl

theorem path_length_le_depth (t : MTree) (path : List Bool)
    (d : Nat) (h : leafAt t path = some d) :
    path.length ≤ depth t := by
  induction t generalizing path with
  | leaf d0 =>
    cases path with
    | nil => exact Nat.le_refl _
    | cons b path => simp [leafAt] at h
  | node l r ihl ihr =>
    cases path with
    | nil => simp [leafAt] at h
    | cons b path =>
      cases b with
      | false =>
        simp only [leafAt] at h
        have h1 := ihl path h
        have h2 : depth l ≤ Nat.max (depth l) (depth r) :=
          Nat.le_max_left _ _
        simp [depth]
        omega
      | true =>
        simp only [leafAt] at h
        have h1 := ihr path h
        have h2 : depth r ≤ Nat.max (depth l) (depth r) :=
          Nat.le_max_right _ _
        simp [depth]
        omega

/-- Explicit computational assumptions (collision-resistance
model). Inventoried, never derived from correctness. -/
def leafInjective (HashLeaf : Nat → Nat) : Prop :=
  ∀ x y : Nat, HashLeaf x = HashLeaf y → x = y

def nodeInjective (Hash2 : Nat → Nat → Nat) : Prop :=
  ∀ a b c d : Nat, Hash2 a b = Hash2 c d → a = c ∧ b = d

def domainSeparated (HashLeaf : Nat → Nat)
    (Hash2 : Nat → Nat → Nat) : Prop :=
  ∀ x a b : Nat, HashLeaf x ≠ Hash2 a b

/-- Conditional authentication soundness: under leaf/node
injectivity, any leaf value whose inclusion proof folds to the
root at a given path is the leaf actually at that path. -/
theorem opening_binds_leaf
    (hleaf : leafInjective HashLeaf)
    (hnode : nodeInjective Hash2)
    (t : MTree) (path : List Bool) (d d' : Nat)
    (hat : leafAt t path = some d)
    (hverify : verify Hash2 (HashLeaf d')
      (prove HashLeaf Hash2 t path) = root HashLeaf Hash2 t) :
    d' = d := by
  induction t generalizing path with
  | leaf d0 =>
    cases path with
    | nil =>
      simp [leafAt] at hat
      subst hat
      exact hleaf d' d0 hverify
    | cons b path => simp [leafAt] at hat
  | node l r ihl ihr =>
    cases path with
    | nil => simp [leafAt] at hat
    | cons b path =>
      cases b with
      | false =>
        simp only [leafAt] at hat
        simp only [prove, root] at hverify
        rw [verify_app] at hverify
        simp only [verify] at hverify
        obtain ⟨hverify, -⟩ := hnode _ _ _ _ hverify
        exact ihl path hat hverify
      | true =>
        simp only [leafAt] at hat
        simp only [prove, root] at hverify
        rw [verify_app] at hverify
        simp only [verify] at hverify
        obtain ⟨-, hverify⟩ := hnode _ _ _ _ hverify
        exact ihr path hat hverify

/-- Fail-closed path verification: malformed paths and
inconsistent indices are rejected, never defaulted. -/
def verifyPath (t : MTree) (path : List Bool) (d : Nat) : Bool :=
  match leafAt t path with
  | some d' =>
      (d == d') &&
      (verify Hash2 (HashLeaf d) (prove HashLeaf Hash2 t path) ==
        root HashLeaf Hash2 t)
  | none => false

theorem verifyPath_correct (t : MTree) (path : List Bool) (d : Nat)
    (h : leafAt t path = some d) :
    verifyPath HashLeaf Hash2 t path d = true := by
  unfold verifyPath
  rw [h]
  simp [inclusion_correct HashLeaf Hash2 t path d h]

theorem verifyPath_rejects_malformed (t : MTree) (path : List Bool)
    (d : Nat) (h : leafAt t path = none) :
    verifyPath HashLeaf Hash2 t path d = false := by
  unfold verifyPath
  rw [h]

theorem verifyPath_sound (t : MTree) (path : List Bool) (d : Nat)
    (h : verifyPath HashLeaf Hash2 t path d = true) :
    leafAt t path = some d := by
  unfold verifyPath at h
  cases hat : leafAt t path with
  | none => simp [hat] at h
  | some d' =>
    rw [hat] at h
    simp only [Bool.and_eq_true, beq_iff_eq] at h
    obtain ⟨hdd, -⟩ := h
    rw [hdd]

end SnapOS.Merkle
