#!/usr/bin/env bash
# A project that requires this package from git, as lean/README.md says, and exports its
# citations: the project of lean/test/downstream, which has a place for one of the two locations
# that it cites.
# Usage: lean/test/downstream.sh [MATHLIB TOOLCHAIN]
# MATHLIB is the revision of the project's Mathlib and TOOLCHAIN its Lean; by default they are
# this package's. The package is this checkout at its HEAD, which Lake can fetch only from a clone
# with its full history.
set -eu
root=$(cd "$(dirname "$0")/../.." && pwd)
rev=$(git -C "$root" rev-parse HEAD)
mathlib=${1:-$(sed -n 's/^rev = "\(.*\)"$/\1/p' "$root/lakefile.toml")}
toolchain=${2:-$(cat "$root/lean-toolchain")}
fail() { echo "FAILED: $1"; exit 1; }
[ "$(git -C "$root" rev-parse --is-shallow-repository)" = false ] ||
  fail "this clone is shallow, and Lake cannot fetch from it: run git fetch --unshallow"
git -C "$root" diff --quiet HEAD ||
  echo "note: the package is tested at HEAD, without the changes that are not committed"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT

cp -R "$root/lean/test/downstream/." "$tmp"
cd "$tmp"
echo "$toolchain" > lean-toolchain
cat > lakefile.toml <<END
name = "downstream"
defaultTargets = ["Downstream"]

[[lean_lib]]
name = "Downstream"

[[require]]
name = "mathlib"
git = "https://github.com/leanprover-community/mathlib4"
rev = "$mathlib"
END
# the project before it requires the package
MATHLIB_NO_CACHE_ON_UPDATE=1 lake update
cp lake-manifest.json before.json

# the two steps of lean/README.md
cat >> lakefile.toml <<END

[[require]]
name = "literature-links"
git = "$root"
rev = "$rev"
END
MATHLIB_NO_CACHE_ON_UPDATE=1 lake update literature-links

# they add the package, and leave the project's Lean, its Mathlib and its other packages
[ "$(cat lean-toolchain)" = "$toolchain" ] || fail "the update changes the project's Lean"
python3 - before.json lake-manifest.json <<'END' || fail "the update changes a package of the project"
import json, sys
# the manifest has a name that is not an identifier between « and »
before, after = ({p["name"].strip("«»"): p["rev"] for p in json.load(open(f))["packages"]}
                 for f in sys.argv[1:])
del after["literature-links"]
changed = [name for name in sorted(before.keys() | after.keys()) if before.get(name) != after.get(name)]
for name in changed:
    print(f"{name}: {before.get(name)} becomes {after.get(name)}")
sys.exit(bool(changed))
END

# the project is a git repository, whose remote and commit the export reads
git init -q
git remote add origin git@example.com:downstream.git
git add Downstream.lean docs lakefile.toml lean-toolchain
git -c user.name=test -c user.email=test@example.com commit -q -m "A project that cites"

lake exe cache get
lake build
lake exe export_citations > export.log 2>&1 || { cat export.log; fail "the export stops"; }
cat export.log
grep -qF 'warning: `testDoi` has no place `Theorem 2.3`' export.log ||
  fail "the export does not warn about the location that has no place"
cmp expected.jsonl citations.jsonl &&
  sed "s/0000000000000000000000000000000000000000/$(git rev-parse HEAD)/" \
    "$root/lean/test/downstream/_defaults.json" | cmp - _defaults.json ||
  { echo "FAILED: the export is not expected.jsonl, and _defaults.json at the commit of HEAD"
    cat citations.jsonl _defaults.json; exit 1; }
echo "lean/test/downstream.sh: a project with Mathlib $mathlib on $toolchain exports its citations"
