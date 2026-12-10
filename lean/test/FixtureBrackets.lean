module

public import Batteries.Tactic.Alias
public import Mathlib.Util.VersoRoles

/-!
# A fixture with citations in brackets

See [testDoi] and [testDoi] again, and [a link](https://example.com/testDoi).

## References

* [The Test Group, *A test entry*
  with a second line][testZbl]
* [testArxiv]
* [not a key][notAKey], [testNoAddress], [testDoi](https://example.com) and [testDoi][testZbl]

[testDoi]: https://example.com/a-definition
-/

namespace FixtureBrackets

/-- A statement of [Reader and van Writer, Theorem 2.3][testDoi]; see also [testDoi]. -/
public theorem withText : True := trivial

public alias withTextOld := withText -- the docstring it copies is not read

/-- An alias's own docstring is read: [testArxiv]. -/
public alias withTextAgain := withText

/-- See [testZbl], Theorem 14, and [testOldArxiv]. -/
theorem bare : True := trivial

/-- No citation: `[simp]`, `a[i]` and [1, 2]. -/
public theorem none : True := trivial

/-- A location in the format of the bibliography:
[Reader and van Writer, *A test entry* (Theorem 7.21)][testDoi], and again
[Reader and van Writer, *A test entry*
(Proposition 3.1.2/1(2))][testDoi]. The same work without a location: [testDoi].
An entry without an address: [N. Body, *No address* (Section 7)][testNoAddress]. -/
public theorem located : True := trivial

/-- Not in the format: [Reader and van Writer, *A test entry*, Theorem 3][testZbl],
[Komiya (1988)][testArxiv] and [Theorem 6.6][testOldArxiv]. -/
public theorem notLocated : True := trivial

/-- The key's own link, [testString][], and a title between underscores:
[Reader and van Writer, _A test entry_ (Lemma 2)][testDoi]. -/
public theorem otherForms : True := trivial

/-- What Markdown does not read as a link: [testZbl](Ch. V, §9, Lemma 3), and a list of references.

* [testArxiv]: The Test Group, *A test entry with an arXiv identifier*

A citation before a colon, [Reader and van Writer, *A test entry* (Lemma 5)][testDoi]: it is one. -/
public theorem notLinks : True := trivial

/-- A text with brackets of its own, [Reader [and van Writer], *A test entry* (Lemma 6)][testDoi],
and a year, which is not a location: [The Test Group, *A test entry* (1974)][testZbl]. -/
public theorem nestedAndYear : True := trivial

/-- The text of a role in code, `{cite "testDoi"}[Theorem 9]`, is not read and does not stop the
export. -/
public theorem roleInCode : True := trivial

end FixtureBrackets
