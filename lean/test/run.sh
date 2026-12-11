#!/usr/bin/env bash
# Tests of `export_citations` on the modules of this folder, whose `docs` has their BibTeX file.
# Run from anywhere in the repository: lean/test/run.sh
set -eu
root=$(cd "$(dirname "$0")/../.." && pwd)
if [ -z "${EXPORT_CITATIONS_TEST:-}" ]; then
  # build the exporter, then run again with the search path of its package
  cd "$root"
  lake build -q export_citations
  EXPORT_CITATIONS_TEST=1 exec lake env "$root/lean/test/run.sh" "$@"
fi
lean=${LEAN:-lean}
exe=$root/.lake/build/bin/export_citations
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
export LEAN_PATH=$tmp:$LEAN_PATH
page=https://example.com/docs/references.html
commit=0000000000000000000000000000000000000000

# the export with the arguments $@, to $tmp/out.jsonl and $tmp/log
run() {
  rm -f "$tmp/out.jsonl"
  "$exe" --repo https://example.com/fixture --commit $commit --out "$tmp/out.jsonl" "$@" \
    > "$tmp/log" 2>&1
}
fail() { echo "FAILED: $1"; cat "$tmp/log"; exit 1; }
# the export is expected.jsonl, beside the `_defaults.json` of this folder at the commit $1
exported() {
  cmp "$tmp/out.jsonl" expected.jsonl &&
    sed "s/$commit/${1:-$commit}/" _defaults.json | cmp - "$tmp/_defaults.json"
}

cd "$root/lean/test"
# the build checks the keys of the roles against `docs/references.bib` of this folder, and has
# nothing to say
for module in Fixture FixtureBrackets FixtureMarkdown; do
  "$lean" -o "$tmp/$module.olean" $module.lean > "$tmp/log" 2>&1 && [ ! -s "$tmp/log" ] ||
    fail "$module.lean does not compile without a message"
done
# the functions that write a reference from another folder
"$lean" References.lean > "$tmp/log" 2>&1 && [ ! -s "$tmp/log" ] ||
  fail "a check of References.lean fails"

# roles, brackets and tags, with a location only from `Author, *Title* (location)`, sorted; a
# location that is a place of `docs/literature-links/places` is exported as the place
run --bibliography $page Fixture FixtureBrackets || fail "the export stops"
exported || fail "the export is not expected.jsonl and _defaults.json"
# the export warns about each location that the places of its work lack, and about no other
[ "$(grep -c '^warning: ' "$tmp/log")" = 4 ] || fail "the export does not give four warnings"
for site in 'Lemma 2`, cited in the docstring of `FixtureBrackets.otherForms`' \
    'Lemma 5`, cited in the docstring of `FixtureBrackets.notLinks`' \
    'Lemma 6`, cited in the docstring of `FixtureBrackets.nestedAndYear`' \
    'Proposition 3.1.2/1(2)`, cited in the docstring of `FixtureBrackets.located`'; do
  grep -qF "warning: \`testDoi\` has no place \`$site: its places are \`Lemma 8.16\`, \`Theorem 2.3\`" \
    "$tmp/log" || fail "the export does not warn about $site"
done
cp "$tmp/out.jsonl" "$tmp/first.jsonl"
run --bibliography $page Fixture FixtureBrackets && cmp "$tmp/out.jsonl" "$tmp/first.jsonl" ||
  fail "a second run differs"

# a project without `docs/references.bib` has no citation in brackets
(cd "$tmp" && run FixtureBrackets) && [ -e "$tmp/out.jsonl" ] && [ ! -s "$tmp/out.jsonl" ] ||
  fail "brackets cite without a BibTeX file"

# with an option that it does not have, the command only prints its usage
if "$exe" --nothing Fixture > "$tmp/log" 2>&1; then fail "the command runs with --nothing"; fi
grep -q '^usage: ' "$tmp/log" || fail "the command does not print its usage"

# without `--repo` and `--commit`, they are the address of the git remote `origin`, as that of a
# page and without what it has of a user, and the commit of `HEAD`
git init -q "$tmp/repo"
git -C "$tmp/repo" -c user.name=test -c user.email=test@example.com commit -q --allow-empty -m test
head=$(git -C "$tmp/repo" rev-parse HEAD)
# the export from `$tmp/repo`, with the arguments $@; the folder of places is the one beside the
# BibTeX file
inRepo() {
  rm -f "$tmp/out.jsonl"
  (cd "$tmp/repo" && "$exe" --out "$tmp/out.jsonl" --bib "$root/lean/test/docs/references.bib" \
    --bibliography $page "$@" Fixture FixtureBrackets > "$tmp/log" 2>&1)
}
for remote in git@example.com:fixture.git ssh://git@example.com:2222/fixture.git/ \
    https://user:password@example.com/fixture; do
  git -C "$tmp/repo" remote remove origin 2> /dev/null || true
  git -C "$tmp/repo" remote add origin "$remote"
  inRepo && exported $head ||
    fail "the export is not expected.jsonl with the remote $remote"
done

# the export with the arguments $2... stops, with the message $1
stops() {
  say=$1; shift
  if run "$@"; then fail "the export does not stop: $say"; fi
  grep -qF "$say" "$tmp/log" || fail "the export does not say: $say"
  [ ! -e "$tmp/out.jsonl" ] || fail "the export writes a file and stops: $say"
}
# the same on `Fixture`, or with the arguments $3..., once `sed` has run $2 on the BibTeX file
bibStops() {
  say=$1
  sed "$2" docs/references.bib > "$tmp/references.bib"
  shift 2
  stops "$say" --bib "$tmp/references.bib" "${@:-Fixture}"
}
# a remote that is a folder, and a folder that is in no git repository
git -C "$tmp/repo" remote set-url origin "$tmp/elsewhere"
if inRepo; then fail "the export takes a folder as the repository's address"; fi
grep -qF 'give `--repo URL`' "$tmp/log" || fail "the export does not ask for --repo"
inRepo --repo https://example.com/fixture && exported $head ||
  fail "the export is not expected.jsonl with --repo and the commit of HEAD"
if (cd "$tmp" && "$exe" --repo https://example.com/fixture Fixture > "$tmp/log" 2>&1); then
  fail "the export finds a commit where there is none"
fi
grep -qF 'give `--commit COMMIT`' "$tmp/log" || fail "the export does not ask for --commit"
# this package has no Lean library, so it has no modules to export when none is given
if (cd "$root" && run); then fail "the export finds modules in a project without a library"; fi
grep -qF 'the project has no Lean library: give the modules' "$tmp/log" ||
  fail "the export does not ask for the modules"
stops 'run `lake build`' FixtureNotBuilt
stops 'there is no BibTeX file' --bib "$tmp/absent.bib" FixtureBrackets
stops 'the entry `testNoAddress` has no `url`, `doi`, `zbl`, `mrnumber` or arXiv `eprint`, and there is no `--bibliography` page' \
  FixtureBrackets
stops 'the docstring of `FixtureMarkdown.markdown` has the text of a `{cite}` role, and is not a Verso docstring' \
  FixtureMarkdown
if grep -qF 'FixtureMarkdown.plain' "$tmp/log"; then
  fail "a docstring without the text of a role stops the export"
fi
bibStops 'has no entry `testZbl`, cited in the docstring of `Fixture.notPublic`' 's/testZbl,/testOther,/'
bibStops 'the entry `testZbl` has no `url`, `doi`, `zbl`, `mrnumber` or arXiv `eprint`' \
  '/zbl  /d;/mrnumber  /d'
bibStops 'the field `zbl` of the entry `testZbl` is malformed: `940.14012`' 's/0000.00000/940.14012/'
bibStops 'the key `testDoi` is given twice' 's/testZbl,/testDoi,/'
bibStops 'the field `eprint` of the entry `testArxiv` is malformed: `2101.1`' 's/2101.00001v2/2101.1/'
bibStops 'the field `url` of the entry `testString` is malformed: `https://example.org/a test`' \
  's|a\\_test|a test|' --bibliography $page FixtureBrackets
bibStops 'a field or `}` is expected in the entry `testDoi`' 's/^  volume .*/  volume = {7/'

# the folder of places: with `--require-places`, a location that the places of its work lack
# stops the export
stops '`testDoi` has no place `Lemma 2`, cited in the docstring of `FixtureBrackets.otherForms`' \
  --bibliography $page --require-places Fixture FixtureBrackets
stops "there is no folder of places \`$tmp/absent\`" --places "$tmp/absent" Fixture
touch "$tmp/file"
stops "\`$tmp/file\` is not a folder of places: it is a file" --places "$tmp/file" Fixture
# without a place, a location is the `title` of the work, and there is nothing to warn about
mkdir "$tmp/none"
run --bibliography $page --places "$tmp/none" Fixture || fail "the export stops without places"
grep -qF '"id":"testDoi:Lemma 8.16"' "$tmp/out.jsonl" || fail "a location is not exported"
if grep -q 'sha256\|^warning: ' "$tmp/out.jsonl" "$tmp/log"; then
  fail "the export has a place, or a warning, without places"
fi
# the export with the folder of places `$tmp/places`, whose file $1 has the lines $3..., stops
# with the message $2
placesStop() {
  file=$1 say=$2; shift 2
  rm -rf "$tmp/places"; mkdir -p "$tmp/places/work"
  printf '%s\n' "$@" > "$tmp/places/work/$file"
  stops "$say" --bibliography $page --places "$tmp/places" Fixture
}
end='{"type":"html","uri":"https://example.com/lemma","citation":{"id":"testDoi"},"title":"Lemma 8.16"}'
file=$tmp/places/work/places.jsonl
placesStop places.jsonl \
  "there are two places for \`Lemma 8.16\` of \`testDoi\`: line 1 of \`$file\` and line 3 of \`$file\`" \
  "{\"subject\":[$end],\"object\":[]}" '' "{\"subject\":[$end],\"object\":[]}"
placesStop linked.json 'linked.json` is not a place: its `object` is not `[]`' \
  "{\"subject\":[$end],\"object\":[{\"type\":\"lean\"}]}"
placesStop checked.json 'checked.json` is not a place: its `object` is not `[]`' "{\"subject\":[$end]}"
placesStop untitled.json \
  'untitled.json` is not a place: no end of its `subject` has a `citation.id` and a `title`' \
  '{"subject":[{"citation":{"id":"testDoi"}}],"object":[]}'
placesStop cut.json 'cut.json` is not JSON' '{"subject":'
placesStop list.json 'list.json` is not a JSON object' '[]'
placesStop bare.json 'bare.json` has an end of its `subject` without a `type` or without a `uri`' \
  '{"subject":[{"type":"html","citation":{"id":"testDoi"},"title":"Lemma 8.16"}],"object":[]}'
# a place of a key that the BibTeX file lacks, here in another case, is one that no citation uses
placesStop other.json \
  'other.json` is a place of `testdoi`, and `docs/references.bib` has no such entry' \
  "{\"subject\":[${end/testDoi/testdoi}],\"object\":[]}"
# the folder is read as `literature-links scan` reads it: the defaults of a folder are no
# symbolic link; a hidden folder is read, CR ends a line, and a symbolic link is skipped, which
# would give each place here a second time
rm -rf "$tmp/places"; mkdir -p "$tmp/places/work" "$tmp/places/.hidden"
echo '{}' > "$tmp/defaults.json"; ln -s "$tmp/defaults.json" "$tmp/places/work/_defaults.json"
stops '_defaults.json` is a symbolic link' --bibliography $page --places "$tmp/places" Fixture
rm "$tmp/places/work/_defaults.json"
printf '%s\r' "{\"subject\":[$end],\"object\":[]}" "{\"subject\":[${end/8.16/8.17}],\"object\":[]}" \
  > "$tmp/places/.hidden/places.jsonl"
ln -s .hidden "$tmp/places/linked"; ln -s ../.hidden/places.jsonl "$tmp/places/work/linked.jsonl"
run --bibliography $page --places "$tmp/places" Fixture || fail "the export stops on a symbolic link"
grep -qF '"uri":"https://example.com/lemma"' "$tmp/out.jsonl" ||
  fail "a place of a hidden folder is not read"
# a relative `uri` or `profile` of a place, or of the defaults of its folder, is rewritten to
# resolve from the exported file
rm -rf "$tmp/places"; mkdir -p "$tmp/places/a work" "$tmp/sub"
echo '{"subject":{"type":"pdf","uri":"../copies/test-entry.pdf","citation":{"id":"testDoi"}}}' \
  > "$tmp/places/a work/_defaults.json"
echo '{"subject":[{"title":"Lemma 8.16","location":{"page":41}},
  {"type":"html","uri":"errata.html?lemma=8.16","title":"Lemma 8.16",
   "location":{"profile":"profiles/row.md","row":3}},
  {"type":"html","uri":"https://example.com/errata.html","title":"Lemma 8.16"}],"object":[]}' \
  > "$tmp/places/a work/lemma.json"
run --bibliography $page --places "$tmp/places" Fixture || fail "the export stops on a relative uri"
for reference in '"uri":"places/a%20work/../copies/test-entry.pdf"' \
    '"uri":"places/a%20work/errata.html?lemma=8.16"' '"profile":"places/a%20work/profiles/row.md"' \
    '"uri":"https://example.com/errata.html"'; do
  grep -qF "$reference" "$tmp/out.jsonl" || fail "the export does not have $reference"
done
run --out "$tmp/sub/out.jsonl" --bibliography $page --places "$tmp/places" Fixture &&
  grep -qF '"uri":"../places/a%20work/../copies/test-entry.pdf"' "$tmp/sub/out.jsonl" ||
  fail "a relative uri does not resolve from a file in another folder"
echo "lean/test/run.sh: all tests pass"
