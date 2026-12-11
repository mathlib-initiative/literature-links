# export_citations

`lake exe export_citations` writes the citations of a Lean project that depends on Mathlib as
Literature Links annotations, one per line:

- each citation of an entry of `docs/references.bib` in a docstring, written `[text][key]`,
  `[key]` or, in a Verso docstring, `{cite "key"}[text]`;
- each cross-reference tag, such as `@[stacks 05GG]`.

A citation written `[Author, *Title* (location)][key]` also gives its location.
`LiteratureLinks/ExportCitations.lean` describes the annotations and says when the export stops.
It began as the script of
[mathlib4#47111](https://github.com/leanprover-community/mathlib4/pull/47111).

## Use

The project needs Lean v4.36.0 or later, with the Mathlib of that release or a later one.

Add this repository to the project's `lakefile.toml`:

```toml
[[require]]
name = "literature-links"
git = "https://github.com/mathlib-initiative/literature-links"
rev = "v1.1.0"
```

or to its `lakefile.lean`:

```lean
require «literature-links» from git
  "https://github.com/mathlib-initiative/literature-links" @ "v1.1.0"
```

Run `lake update literature-links` once. It adds the package and leaves the project's Lean,
Mathlib and other packages as they are; Lake warns that the package has no manifest. Then, from
the project's root, after `lake build`:

```sh
lake exe export_citations
```

This writes `citations.jsonl`, or the file that `--out` names, with what its Lean ends share in
[`_defaults.json`](../docs/spec.md#folder-defaults) beside it, and
[`literature-links validate`](../docs/tools.md) checks it. It exports the Lean libraries that
`lake build` builds, at the commit of `HEAD`, and takes the repository's address from the git
remote `origin`. Module names, `--commit COMMIT` and `--repo URL` give others. `--bib FILE` names
the project's BibTeX file when it is not `docs/references.bib`, and `--bibliography URL` gives the
address of the project's bibliography page, for entries that have no address of their own. The
exporter builds with the project's Mathlib and Lean.

## Places

A folder of places says where the cited locations are: the copy of the work that was read, its
hash, the page, a quote and the statement as the work gives it, its `transcription`. The
exporter reads `literature-links/places` beside the BibTeX file, `docs/literature-links/places`,
or the folder that `--places` names. Each work has a folder there, with what its places share in
`_defaults.json`:

```json
{ "subject": { "type": "pdf", "uri": "https://example.com/reader2001.pdf", "version": "v2",
               "sha256": "6c6a04b64488546e49f0ebb4c6310bb091487b5861b5b525985faec6e80c2e7f",
               "citation": { "id": "reader2001", "type": "article-journal" } } }
```

and one place on each line of a file such as `places.jsonl`:

```json
{ "subject": [ { "title": "Lemma 8.16", "location": { "page": 41, "quote": { "exact": "is a finite test" } },
                "transcription": "Lemma 8.16. Every test is a finite test." } ], "object": [] }
```

A citation `[Reader, *A test entry* (Lemma 8.16)][reader2001]` is then exported with this
subject, with the entry `reader2001` of `docs/references.bib` as its `citation`, with the
entry's zbMATH, MathSciNet and arXiv identifiers, and with the `extensions` and the `kind` of the
place. `citation.id` is the key of the entry, and `title` is the location as the docstrings write
it, in the numbering of the copy that the place names.

A place is an [unlinked annotation](../docs/spec.md#unlinked-passages-and-checked-absences), read
with the [folder defaults](../docs/spec.md#folder-defaults) of the folder of places and of the
folders in it, so

    literature-links scan --root docs/literature-links/places docs/literature-links/places

checks the folder as the exporter reads it. The export stops on a place that names no entry of
the BibTeX file, or that has an end without a `type` or a `uri`. It warns about a location that
the places of its work lack, and stops on it with `--require-places`.

## Published exports

These projects publish their export, `citations.jsonl` with its `_defaults.json`, where a reader
can find it and pin it:

| Project | Export |
| --- | --- |
| Mathlib, Archive and Counterexamples | [Deicyde/mathlib-citations](https://github.com/Deicyde/mathlib-citations), on `main`, each day a citation changes |

To add a project, open a pull request that adds its row. Its export sits at an address that does
not change, such as a commit or a release asset, under the project's licence, and its places give
public addresses, not local paths.

## Tests

`test/run.sh` runs the exporter on the modules of `test`, with the places of
`test/docs/literature-links/places`. `test/downstream.sh` makes the project of `test/downstream`
require the package from git, as above, and exports its citations, with its places. The `lean`
workflow runs both,
the second also with a later Mathlib and Lean, exports the citations of the Mathlib in
`lakefile.toml`, and checks them with `literature-links validate`.
