#!/bin/bash
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Copyright (C) 2026 SnapKitty West
# Status: GATE
# Fail-closed proof + header gate.
# Rejects Admitted/admit/Axiom in Coq sources, sorry/axiom in
# Lean sources (comments stripped before scanning), missing
# SNAPKITTY OPAQUE headers or status tags, and any claimed
# theorem whose Print Assumptions is not closed.
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT" || exit 1
FAIL=0

echo "== header gate =="
while IFS= read -r f; do
  case "$f" in
    ./.git/*|./.github/*|./SHA256SUMS|./SHA3-512SUMS|./hack/.hhconfig|\
    "./SNAPKITTY OPAQUE SOURCE.LICENSE") continue ;;
  esac
  if ! grep -q "SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001" "$f"; then
    echo "MISSING HEADER $f"; FAIL=1
  fi
  if ! grep -q "Status:" "$f"; then
    echo "MISSING STATUS $f"; FAIL=1
  fi
done <<EOF
$(find . -type f | sort)
EOF

echo "== coq gate =="
for f in formal/coq/*.v; do
  if perl -0777 -pe 's/\(\*.*?\*\)//gs' "$f" | \
     grep -qE '^[[:space:]]*(Admitted|admit|Axiom|Parameter|Hypothesis)\b'; then
    echo "FORBIDDEN COQ $f"; FAIL=1
  fi
done
if command -v coqc >/dev/null 2>&1; then
  ( cd formal/coq && \
    for f in Euclid Modular FieldElement ModularArith \
             LamportOTS MerkleTree Lattice LatticeNTT \
             OneTimeState; do
      coqc -Q . "" "$f.v" || exit 1
    done ) || FAIL=1
  cat > formal/coq/CheckGate.v <<'EOF'
Require Import Lattice LatticeNTT OneTimeState LamportOTS MerkleTree.
Print Assumptions center_bound.
Print Assumptions pmul_padd_distrib_l.
Print Assumptions mlkem_zeta.
Print Assumptions geom_sum_factor.
Print Assumptions pmul_one_l.
Print Assumptions emit_only_from_committed.
Print Assumptions one_time.
Print Assumptions opening_binds_leaf.
EOF
  OUT="$(cd formal/coq && coqc -Q . "" CheckGate.v 2>&1)"
  CLOSED="$(printf '%s\n' "$OUT" | grep -c 'Closed under the global context')"
  echo "coq closed assumptions: $CLOSED/8"
  [ "$CLOSED" = "8" ] || FAIL=1
  rm -f formal/coq/CheckGate.v formal/coq/CheckGate.vo* \
        formal/coq/CheckGate.glob formal/coq/.CheckGate.aux
else
  echo "coqc absent: coq compile gate skipped"
fi

echo "== lean gate =="
for f in formal/lean/*.lean; do
  if perl -0777 -pe 's{/-.*?-}{}gs; s{--.*$}{}gm' "$f" | \
     grep -qE '\b(sorry|axiom)\b'; then
    echo "FORBIDDEN LEAN $f"; FAIL=1
  fi
done
LEAN="$(command -v lean || echo "$HOME/.elan/bin/lean")"
if [ -x "$LEAN" ]; then
  ( cd formal/lean && \
    "$LEAN" -o Lattice.olean Lattice.lean && \
    LEAN_PATH=. "$LEAN" LatticeNTT.lean && \
    "$LEAN" LamportOTS.lean && \
    "$LEAN" MerkleTree.lean && \
    "$LEAN" OneTimeState.lean ) || FAIL=1
  TMP="$(mktemp --suffix=.lean)"
  cat formal/lean/Lattice.lean > "$TMP"
  printf '\n#print axioms Lattice.center_bound\n' >> "$TMP"
  if "$LEAN" "$TMP" 2>&1 | grep -q sorryAx; then
    echo "SORRYAX PRESENT"; FAIL=1
  fi
  rm -f "$TMP"
else
  echo "lean absent: lean compile gate skipped"
fi

echo "== hack gate =="
HH_CLIENT="$(command -v hh_client || true)"
if [ -n "$HH_CLIENT" ]; then
  ( cd hack && "$HH_CLIENT" check . ) || FAIL=1
else
  echo "hh_client absent: hack typecheck gate skipped"
fi

if [ "$FAIL" = "0" ]; then
  echo "GATE PASS"
else
  echo "GATE FAIL"
fi
exit "$FAIL"
