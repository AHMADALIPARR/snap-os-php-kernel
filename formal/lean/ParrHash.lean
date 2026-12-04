-- Domain constants for PARRHASH-V1.
-- Finite-field theorems:
--   formal/lean/SnapOs/PhpKernel/Mathematics/FiniteField/FieldElement.lean

namespace SnapOs.ParrHash

def domainByte : String := "LAB-7319/PARRHASH/V1\x00"
def chunkSize : Nat := 4096

end SnapOs.ParrHash
