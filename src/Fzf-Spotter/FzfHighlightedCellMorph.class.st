"
I am a read-only `TextMorph` table cell that preserves per-character `Text` runs (bold + accent color on exact `fzf` matched character positions) inside Spec2 `SpTablePresenter` / `FTTableMorph`.

Stock `TextMorph>>#asReadOnlyMorph` converts itself to a single-style `StringMorph` (dropping all per-character runs beyond index 1). By returning `self` from `#asReadOnlyMorph`, I render true per-character match highlighting with zero overrides to Pharo core classes.
"
Class {
	#name : 'FzfHighlightedCellMorph',
	#superclass : 'TextMorph',
	#category : 'Fzf-Spotter',
	#package : 'Fzf-Spotter'
}

{ #category : 'instance creation' }
FzfHighlightedCellMorph class >> onText: aText [

	^ self new
		  contentsAsIs: aText;
		  margins: 0 @ 0;
		  backgroundColor: Color transparent;
		  borderWidth: 0;
		  autoFit: true;
		  wrapFlag: false;
		  lock;
		  yourself
]

{ #category : 'converting' }
FzfHighlightedCellMorph >> asMorph [

	^ self
]

{ #category : 'converting' }
FzfHighlightedCellMorph >> asReadOnlyMorph [

	^ self
]

{ #category : 'converting' }
FzfHighlightedCellMorph >> asString [

	^ self text asString
]

{ #category : 'converting' }
FzfHighlightedCellMorph >> asStringOrText [

	^ self text
]
