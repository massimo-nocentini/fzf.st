"
I load `fzf.st`, a vanilla Pharo Smalltalk port of `junegunn/fzf` and an interactive fuzzy Spotter replacement (`FzfSpotter`) for searching across all objects of a Pharo image (Pharo 12 to 15):

- `Fzf-Core` (group `Core`): pure Smalltalk fuzzy matching engine (`FuzzyMatchV2` Smith-Waterman DP with reusable slab + `FuzzyMatchV1` fallback, `ExactMatchNaive`, `ExactMatchBoundary`, `PrefixMatch`, `SuffixMatch`, `EqualMatch`, Unicode/Latin normalization, extended search syntax parser, `--nth` field extraction, `--tiebreak` / `--scheme` ranker, bounded top-K heap, and incremental query cache) with zero UI dependencies;
- `Fzf-Spotter` (group `Spotter`): cached `SystemAnnouncer`-maintained Pharo image index (Classes, Traits, Methods, Packages, Pragmas, Globals, Settings, Open Windows, World Menu, Files, History, plus opt-in `#obj` live instances), Spotter `<stSpotterOrder:>` + `<fzfSource:>` + object-slot dive-in, cancellable background search, Spec2 hybrid UI with matched-character highlighting, live preview pane, multi-select (`Tab`), and opt-in `ToolRegistry` `#spotter` registration;
- `Fzf-Tests` (group `Tests`): golden SUnit tests ported from `junegunn/fzf`'s `algo_test.go` and `pattern_test.go` plus Spotter index, dive-in, UI, and registration tests;
- group `default`: `Core`, `Spotter`, and `Tests`.

Loading keeps stock `StSpotter` active until `FzfSpotter installAsSpotter` (or the Settings Browser toggle) is invoked.
"
Class {
	#name : 'BaselineOfFzf',
	#superclass : 'BaselineOf',
	#category : 'BaselineOfFzf',
	#package : 'BaselineOfFzf'
}

{ #category : 'baselines' }
BaselineOfFzf >> baseline: spec [

	<baseline>
	spec for: #common do: [
		spec
			package: 'Fzf-Core';
			package: 'Fzf-Spotter' with: [ spec requires: #( 'Fzf-Core' ) ];
			package: 'Fzf-Tests' with: [ spec requires: #( 'Fzf-Core' 'Fzf-Spotter' ) ].
		spec
			group: 'Core' with: #( 'Fzf-Core' );
			group: 'Spotter' with: #( 'Fzf-Core' 'Fzf-Spotter' );
			group: 'Tests' with: #( 'Fzf-Tests' );
			group: 'default' with: #( 'Core' 'Spotter' 'Tests' ) ]
]
