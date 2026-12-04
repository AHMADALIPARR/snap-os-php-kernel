(* SNAP-OS modular arithmetic (Coq) *)
Require Import ZArith.

Definition mod_add (a b m : Z) : Z :=
  Z.modulo (a + b) m.

Definition mod_mul (a b m : Z) : Z :=
  Z.modulo (a * b) m.

Lemma mod_add_comm : forall a b m,
  m > 0 -> mod_add a b m = mod_add b a m.
Proof.
  intros a b m Hm.
  unfold mod_add.
  rewrite Z.add_comm.
  reflexivity.
Qed.
