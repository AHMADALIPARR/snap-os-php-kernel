-- SNAP-OS PARRHASH forest (Lean 4)
namespace SnapOS.ParrHash

def domain : String := "LAB-7319/PARRHASH/V1"
def chunkSize : Nat := 4096

structure Leaf where
  index  : Nat
  length : Nat
  deriving Repr

structure Forest where
  totalBytes : Nat
  leafCount  : Nat
  peaks      : List (Nat × String)
  deriving Repr

end SnapOS.ParrHash
