"
I implement `junegunn/fzf`'s `--nth` field range specification (`1`, `2..4`, `-1`, `..2`, `2..`) and field tokenization (`--delimiter`, defaulting to AWK whitespace splitting).
"
Class {
	#name : 'FzfFieldRange',
	#superclass : 'Object',
	#instVars : [
		'beginIndex',
		'endIndex'
	],
	#category : 'Fzf-Core',
	#package : 'Fzf-Core'
}

{ #category : 'instance creation' }
FzfFieldRange class >> begin: beginInt end: endInt [

	^ self new
		  beginIndex: beginInt;
		  endIndex: endInt;
		  yourself
]

{ #category : 'parsing' }
FzfFieldRange class >> parseRanges: aString [
	"Parse comma-separated fzf --nth specification such as '1,3..5,-1' into an Array of FzfFieldRange."

	| parts ranges |
	(aString isNil or: [ aString isEmpty ]) ifTrue: [ ^ #(  ) ].
	parts := aString splitOn: $,.
	ranges := OrderedCollection new.
	parts do: [ :raw |
		| token |
		token := raw trimBoth.
		token isNotEmpty ifTrue: [
			ranges add: (self parseSingleRange: token) ] ].
	^ ranges asArray
]

{ #category : 'parsing' }
FzfFieldRange class >> parseSingleRange: aString [

	| idx left right b e |
	idx := aString indexOfSubCollection: '..' startingAt: 1.
	idx = 0 ifTrue: [
		b := aString asInteger.
		^ self begin: b end: b ].
	left := aString copyFrom: 1 to: idx - 1.
	right := aString copyFrom: idx + 2 to: aString size.
	b := left isEmpty ifTrue: [ 1 ] ifFalse: [ left asInteger ].
	e := right isEmpty ifTrue: [ SmallInteger maxVal ] ifFalse: [ right asInteger ].
	^ self begin: b end: e
]

{ #category : 'tokenizing' }
FzfFieldRange class >> selectTokensFrom: aString ranges: rangeArray delimiter: delimiterStringOrNil [
	"Answer an Array of { tokenText. zeroBasedPrefixLength } pairs for the selected --nth fields."

	| tokens numTokens out |
	tokens := self tokenize: aString delimiter: delimiterStringOrNil.
	numTokens := tokens size.
	numTokens = 0 ifTrue: [ ^ #(  ) ].
	out := OrderedCollection new.
	rangeArray do: [ :range |
		| b e |
		b := range beginIndex < 0
			     ifTrue: [ numTokens + range beginIndex + 1 ]
			     ifFalse: [ range beginIndex ].
		e := range endIndex < 0
			     ifTrue: [ numTokens + range endIndex + 1 ]
			     ifFalse: [ range endIndex ].
		b := b max: 1.
		e := e min: numTokens.
		b <= e ifTrue: [
			| firstTok lastTok startPos endPos |
			firstTok := tokens at: b.
			lastTok := tokens at: e.
			startPos := firstTok second + 1.
			endPos := lastTok second + lastTok first size.
			out add: {
					(aString copyFrom: startPos to: endPos).
					firstTok second } ] ].
	^ out asArray
]

{ #category : 'tokenizing' }
FzfFieldRange class >> tokenize: aString delimiter: delimiterStringOrNil [
	"Split aString into an Array of { tokenString. zeroBasedStartOffset } pairs.
	 When delimiterStringOrNil is nil or empty, splits on runs of whitespace (AWK style)."

	| tokens len i delimLen |
	tokens := OrderedCollection new.
	len := aString size.
	len = 0 ifTrue: [ ^ #(  ) ].

	(delimiterStringOrNil isNil or: [ delimiterStringOrNil isEmpty ]) ifTrue: [
		i := 1.
		[ i <= len ] whileTrue: [
			| start |
			[ i <= len and: [ (aString at: i) isSeparator ] ] whileTrue: [ i := i + 1 ].
			i <= len ifTrue: [
				start := i.
				[ i <= len and: [ (aString at: i) isSeparator not ] ] whileTrue: [ i := i + 1 ].
				tokens add: {
						(aString copyFrom: start to: i - 1).
						start - 1 } ] ].
		^ tokens asArray ].

	delimLen := delimiterStringOrNil size.
	i := 1.
	[ i <= len ] whileTrue: [
		| pos |
		pos := aString indexOfSubCollection: delimiterStringOrNil startingAt: i.
		pos = 0
			ifTrue: [
				tokens add: {
						(aString copyFrom: i to: len).
						i - 1 }.
				i := len + 1 ]
			ifFalse: [
				tokens add: {
						(aString copyFrom: i to: pos - 1).
						i - 1 }.
				i := pos + delimLen.
				i > len ifTrue: [
					tokens add: {
							''.
							len } ] ] ].
	^ tokens asArray
]

{ #category : 'accessing' }
FzfFieldRange >> beginIndex [

	^ beginIndex
]

{ #category : 'accessing' }
FzfFieldRange >> beginIndex: anInteger [

	beginIndex := anInteger
]

{ #category : 'accessing' }
FzfFieldRange >> endIndex [

	^ endIndex
]

{ #category : 'accessing' }
FzfFieldRange >> endIndex: anInteger [

	endIndex := anInteger
]
