#!/usr/bin/env bash
# Usage: lean/mathlib-citations.sh [OUT [MATHLIB]]
# Exports the citations of Mathlib, Archive and Counterexamples at the revision MATHLIB (default:
# master) to OUT (default: citations.jsonl), with this checkout's HEAD, which needs full history.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
rev=$(git -C "$root" rev-parse HEAD)
out=${1:-citations.jsonl}
out=$(cd "$(dirname "$out")" && pwd)/$(basename "$out")
repo=https://github.com/leanprover-community/mathlib4
mathlib=${2:-$(git ls-remote "$repo" refs/heads/master | cut -f1)}
[ -n "$mathlib" ] || { echo "FAILED: no commit of Mathlib master"; exit 1; }
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT

cd "$tmp"
curl -sSfL "https://raw.githubusercontent.com/leanprover-community/mathlib4/$mathlib/lean-toolchain" \
  > lean-toolchain
cat > lakefile.toml <<END
name = "mathlib-citations"

[[require]]
name = "mathlib"
git = "$repo"
rev = "$mathlib"

[[require]]
name = "literature-links"
git = "$root"
rev = "$rev"
END
MATHLIB_NO_CACHE_ON_UPDATE=1 lake update
lake exe cache get Mathlib Archive Counterexamples
lake exe export_citations --repo "$repo" --commit "$mathlib" \
  --bib .lake/packages/mathlib/docs/references.bib \
  --bibliography https://leanprover-community.github.io/mathlib4_docs/references.html \
  --out "$out" Mathlib Archive Counterexamples
