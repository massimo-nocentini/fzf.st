"
I represent a single parsed search term in `junegunn/fzf`'s extended search syntax (`src/pattern.go`):
- `type`: `#fuzzy`, `#exact`, `#exactBoundary`, `#prefix`, `#suffix`, or `#equal`;
- `inverted`: `true` when negated with `!`;
- `text`: normalized/lowercased `String` pattern for this term;
- `caseSensitive`: `Boolean`;
- `normalize`: `Boolean`.
"
Class {
	#name : 'FzfTerm',
	#superclass : 'Object',
	#instVars : [
		'type',
		'inverted',
		'text',
		'caseSensitive',
		'normalize'
	],
	#category : 'Fzf-Core',
	#package : 'Fzf-Core'
}

{ #category : 'instance creation' }
FzfTerm class >> type: aTypeSymbol inverted: aBoolean text: aString caseSensitive: csBool normalize: normBool [

	^ self new
		  type: aTypeSymbol;
		  inverted: aBoolean;
		  text: aString;
		  caseSensitive: csBool;
		  normalize: normBool;
		  yourself
]

{ #category : 'accessing' }
FzfTerm >> algoSymbolForFuzzyAlgo: fuzzyAlgoSymbol [

	type == #fuzzy ifTrue: [ ^ fuzzyAlgoSymbol ].
	^ type
]

{ #category : 'accessing' }
FzfTerm >> caseSensitive [

	^ caseSensitive
]

{ #category : 'accessing' }
FzfTerm >> caseSensitive: aBoolean [

	caseSensitive := aBoolean
]

{ #category : 'accessing' }
FzfTerm >> inverted [

	^ inverted
]

{ #category : 'accessing' }
FzfTerm >> inverted: aBoolean [

	inverted := aBoolean
]

{ #category : 'testing' }
FzfTerm >> isInverted [

	^ inverted == true
]

{ #category : 'accessing' }
FzfTerm >> normalize [

	^ normalize
]

{ #category : 'accessing' }
FzfTerm >> normalize: aBoolean [

	normalize := aBoolean
]

{ #category : 'printing' }
FzfTerm >> printOn: aStream [

	super printOn: aStream.
	aStream
		nextPut: $(;
		nextPutAll: type asString;
		nextPutAll: (inverted ifTrue: [ ' !' ] ifFalse: [ ' ' ]);
		print: text;
		nextPutAll: (caseSensitive ifTrue: [ ' cs' ] ifFalse: [ ' ci' ]);
		nextPut: $)
]

{ #category : 'accessing' }
FzfTerm >> text [

	^ text
]

{ #category : 'accessing' }
FzfTerm >> text: aString [

	text := aString
]

{ #category : 'accessing' }
FzfTerm >> type [

	^ type
]

{ #category : 'accessing' }
FzfTerm >> type: aSymbol [

	type := aSymbol
]
