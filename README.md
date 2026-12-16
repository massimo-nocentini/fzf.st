# fzf.st

A pure vanilla Pharo Smalltalk port of [junegunn/fzf](https://github.com/junegunn/fzf) (`Fzf-Core`) paired with an interactive, `fzf`-powered Spotter replacement (`Fzf-Spotter`) for fuzzy searching across all objects of a Pharo 12–15 image.

## Installation

```smalltalk
Metacello new
	baseline: 'Fzf';
	repository: 'github://massimo-nocentini/fzf.st:master/src';
	load.
```

For a local checkout: `repository: 'tonel:///path/to/fzf.st/src'`.

> Loading `BaselineOfFzf` keeps Pharo's stock `StSpotter` active by default. Activate `FzfSpotter` on demand via `FzfSpotter installAsSpotter` (or **Settings → Tools → Fzf Spotter**).

## Quick Start

### `FzfSpotter` (Interactive Image Search & Spotter Replacement)

```smalltalk
FzfSpotter open.                    "Open FzfSpotter immediately"
FzfSpotter openWithText: 'ordcol'.  "Open pre-filled with a fuzzy query"
FzfSpotter openOn: UITheme current. "Dive directly into any live Pharo object"

FzfSpotter installAsSpotter.        "Opt-in: bind Shift+Enter & Searching -> Spotter to FzfSpotter"
FzfSpotter restoreDefaultSpotter.   "Restore stock StSpotter cleanly"
```

#### Scope Prefixes & Extended Query Syntax

All `junegunn/fzf` extended search operators work in every scope:

| Syntax | Meaning |
| --- | --- |
| `ordcol` | Fuzzy match (`FuzzyMatchV2` modified Smith-Waterman DP) |
| `'Ordered` | Exact substring match |
| `'add'` | Exact word-boundary match |
| `^Fzf` | Prefix-exact match |
| `Test$` | Suffix-exact match |
| `^Array$` | Full-line equal match |
| `!Test` / `!'foo` | Inverse exact / inverse fuzzy negation |
| `Array \| Set` | Logical OR within space-separated AND groups |
| `foo\ bar` | Escaped literal space inside a term |

Scope prefixes narrow or expand what `FzfSpotter` searches:

| Prefix | Scope |
| --- | --- |
| *(none)* | Unified search across History, Windows, Packages, Classes/Traits, Globals, Pragmas, World Menu, Settings, Files, and ~140k CompiledMethods |
| `#c` / `#class` | Classes & Traits |
| `#m` / `#method` | Methods / Implementors (`Class>>#selector`) |
| `#p` / `#pkg` | Packages |
| `#pr` / `#pragma` | Pragmas |
| `#g` / `#global` | Non-class Globals |
| `#s` / `#settings` | System Settings |
| `#w` / `#win` | Open Windows |
| `#menu` | World Menu commands |
| `#f` / `#file` | Working & image directory files (`--scheme=path`) |
| `#h` / `#history` | Recent selections (`--scheme=history`) |
| `#obj` / `@ClassName` | Opt-in live object instances (`@OrderedCollection`, `#obj`) |
| `= expr` | Evaluate & inspect a Smalltalk expression |

#### Keyboard Navigation

- **`↑` / `↓`** — Move selection while typing
- **`Enter`** — Open / browse / activate / evaluate selected item(s)
- **`→` / `Cmd+→`** — Dive into any object (reuses all existing `<stSpotterOrder:>` extensions, `<fzfSource:>` extensions, instance variables/slots, dictionary entries, indexed elements, and `class`)
- **`←` / `Cmd+←`** — Pop breadcrumb stack back to parent scope
- **`Tab`** — Multi-select (`fzf -m` style; `Enter` or `Cmd+I` acts on all marked items)
- **`Cmd+I`** — Inspect selected object(s)
- **`Cmd+P`** — Toggle live preview pane
- **`Shift+Enter`** — Switch to `StFinderPresenter` with the current query
- **`Esc`** — Close

### `Fzf-Core` (Pure Smalltalk Library, Zero UI Dependencies)

```smalltalk
"Default FuzzyMatchV2 + smart-case + extended search + length tiebreak"
(FzfMatcher filter: #( 'OrderedCollection' 'Array' 'IdentityDictionary' 'Dictionary' ) query: 'idict')
	collect: [ :m | m item -> m score ].

"Configured matcher with path scheme, --nth fields, positions, and bounded top-K heap"
(FzfMatcher new
	scheme: #path;
	caseMode: #smart;
	nth: '2';
	delimiter: ':';
	topK: 20;
	withPositions: true;
	yourself)
		filter: #( '1:src/core/FzfMatcher.st' '2:docs/README.md' )
		query: '^src/ .st$'.
```

## Architecture & Packages

- **`Fzf-Core`** (group `Core`): `FzfAlgorithm` (`FuzzyMatchV2` with `FzfSlab` reusable `IntegerArray` buffers + 1-char/2-char ASCII fast paths + VM primitive `ByteString>>#findFirstInString:inSet:startingAt:` prefilter + automatic `FuzzyMatchV1` fallback, `ExactMatchNaive`, `ExactMatchBoundary`, `PrefixMatch`, `SuffixMatch`, `EqualMatch`), `FzfScheme` (`#default`, `#path`, `#history`), `FzfNormalizer` (556-entry `normalize.go` folding map), `FzfPattern`, `FzfTerm`, `FzfFieldRange`, `FzfRankedMatch`, `FzfTopKHeap`, and `FzfMatcher` with incremental query refinement cache.
- **`Fzf-Spotter`** (group `Spotter`): `FzfCandidate`, `FzfQuerySpec`, `FzfSpotterStepCollector`, `FzfSpotterListProcessorCollector`, `FzfDiveInProvider`, `FzfImageIndex` (`SystemAnnouncer`-maintained), `FzfSearchEngine` (cancellable chunked background `Process`), `FzfSpotterPresenter`, and `FzfSpotter`.
- **`Fzf-Tests`** (group `Tests`): Golden SUnit tests ported from `junegunn/fzf`'s `algo_test.go` and `pattern_test.go` plus `FzfSpotter` index, dive-in, UI, and registration tests — verified green with `0` deprecations on Pharo 12, Pharo 14, and Pharo 15.

## License

MIT License — see [LICENSE](LICENSE). Core fuzzy matching algorithms and test vectors are ported from [junegunn/fzf](https://github.com/junegunn/fzf) (MIT, Copyright (c) 2013–2026 Junegunn Choi).
