"
I represent a ranked search hit pairing a matched object (`item`), its searchable `text`, its original 1-based `index`, its `score`, optional matched 1-based `positions`, and a 4-slot tiebreak rank tuple (`p1`, `p2`, `p3`, `p4`, smaller is better) computed identically to `buildResultFromBounds` in `junegunn/fzf` `src/result.go`.
"
Class {
	#name : 'FzfRankedMatch',
	#superclass : 'Object',
	#instVars : [
		'item',
		'text',
		'index',
		'score',
		'positions',
		'p1',
		'p2',
		'p3',
		'p4'
	],
	#category : 'Fzf-Core',
	#package : 'Fzf-Core'
}

{ #category : 'instance creation' }
FzfRankedMatch class >> item: anObject text: aString index: itemIndex matchData: matchArray criteria: criteriaArray [

	^ self basicNew
		  initializeItem: anObject
		  text: aString
		  index: itemIndex
		  score: (matchArray at: 1)
		  minBegin: (matchArray at: 2)
		  minEnd: (matchArray at: 3)
		  maxEnd: (matchArray at: 4)
		  validOffset: (matchArray at: 5)
		  positions: (matchArray at: 6)
		  criteria: criteriaArray
]

{ #category : 'private' }
FzfRankedMatch >> clampUint16: anInteger [

	<llvmAot>
	<llvmBranchless>
	anInteger < 0 ifTrue: [ ^ 0 ].
	anInteger > 65535 ifTrue: [ ^ 65535 ].
	^ anInteger
]

{ #category : 'comparing' }
FzfRankedMatch >> compareTo: other tac: tacBool [
	"Answer -1 if self ranks strictly BETTER than other, +1 if worse, 0 if identical."

	<llvmAot>
	<llvmBranchless>
	p1 = other p1 ifFalse: [ ^ p1 < other p1 ifTrue: [ -1 ] ifFalse: [ 1 ] ].
	p2 = other p2 ifFalse: [ ^ p2 < other p2 ifTrue: [ -1 ] ifFalse: [ 1 ] ].
	p3 = other p3 ifFalse: [ ^ p3 < other p3 ifTrue: [ -1 ] ifFalse: [ 1 ] ].
	p4 = other p4 ifFalse: [ ^ p4 < other p4 ifTrue: [ -1 ] ifFalse: [ 1 ] ].
	index = other index ifTrue: [ ^ 0 ].
	^ tacBool
		  ifTrue: [ index > other index ifTrue: [ -1 ] ifFalse: [ 1 ] ]
		  ifFalse: [ index < other index ifTrue: [ -1 ] ifFalse: [ 1 ] ]
]

{ #category : 'private' }
FzfRankedMatch >> criterionValue: criterion score: aScore minBegin: minBegin minEnd: minEnd maxEnd: maxEnd validOffset: validOffset [

	<llvmInlineSelf: #( clampUint16: ) mode: #checked>
	<llvmAot>
	<llvmBranchless>
	| numChars |
	criterion == #score ifTrue: [ ^ 65535 - (self clampUint16: aScore) ].
	criterion == #length ifTrue: [ ^ self clampUint16: (self trimmedLengthOf: text) ].
	criterion == #index ifTrue: [ ^ 0 ].

	numChars := text size.
	criterion == #chunk ifTrue: [
		| b e |
		validOffset ifFalse: [ ^ 65535 ].
		b := minBegin.
		e := maxEnd.
		[ b >= 1 and: [ (text at: b) isSeparator not ] ] whileTrue: [ b := b - 1 ].
		[ e < numChars and: [ (text at: e + 1) isSeparator not ] ] whileTrue: [ e := e + 1 ].
		^ self clampUint16: e - b ].

	criterion == #pathname ifTrue: [
		| lastDelim |
		validOffset ifFalse: [ ^ 65535 ].
		lastDelim := -1.
		numChars to: 1 by: -1 do: [ :i |
			| ch |
			ch := text at: i.
			(ch = $/ or: [ ch = $\ ]) ifTrue: [
				lastDelim := i - 1.
				lastDelim <= minBegin ifTrue: [ ^ self clampUint16: minBegin - lastDelim ].
				^ 65535 ] ].
		^ self clampUint16: minBegin + 1 ].

	(criterion == #begin or: [ criterion == #end ]) ifTrue: [
		| whitePrefixLen trimLen |
		validOffset ifFalse: [ ^ 65535 ].
		whitePrefixLen := 0.
		0 to: numChars - 1 do: [ :i |
			whitePrefixLen := i.
			(i = minBegin or: [ (text at: i + 1) isSeparator not ]) ifTrue: [
				criterion == #begin ifTrue: [
					^ self clampUint16: minEnd - whitePrefixLen ].
				trimLen := self trimmedLengthOf: text.
				^ self clampUint16: 65535 - (65535 * (maxEnd - whitePrefixLen) // (trimLen + 1)) ] ] ].

	^ 65535
]

{ #category : 'accessing' }
FzfRankedMatch >> index [

	^ index
]

{ #category : 'initialization' }
FzfRankedMatch >> initializeItem: anObject text: aString index: itemIndex score: aScore minBegin: minBegin minEnd: minEnd maxEnd: maxEnd validOffset: validOffset positions: posArray criteria: criteriaArray [

	| cCount |
	item := anObject.
	text := aString.
	index := itemIndex.
	score := aScore.
	positions := posArray.
	p1 := 0.
	p2 := 0.
	p3 := 0.
	p4 := 0.

	cCount := criteriaArray size.
	cCount >= 1 ifTrue: [
		p1 := self
			      criterionValue: (criteriaArray at: 1)
			      score: aScore
			      minBegin: minBegin
			      minEnd: minEnd
			      maxEnd: maxEnd
			      validOffset: validOffset ].
	cCount >= 2 ifTrue: [
		p2 := self
			      criterionValue: (criteriaArray at: 2)
			      score: aScore
			      minBegin: minBegin
			      minEnd: minEnd
			      maxEnd: maxEnd
			      validOffset: validOffset ].
	cCount >= 3 ifTrue: [
		p3 := self
			      criterionValue: (criteriaArray at: 3)
			      score: aScore
			      minBegin: minBegin
			      minEnd: minEnd
			      maxEnd: maxEnd
			      validOffset: validOffset ].
	cCount >= 4 ifTrue: [
		p4 := self
			      criterionValue: (criteriaArray at: 4)
			      score: aScore
			      minBegin: minBegin
			      minEnd: minEnd
			      maxEnd: maxEnd
			      validOffset: validOffset ]
]

{ #category : 'accessing' }
FzfRankedMatch >> item [

	^ item
]

{ #category : 'accessing' }
FzfRankedMatch >> p1 [

	^ p1
]

{ #category : 'accessing' }
FzfRankedMatch >> p2 [

	^ p2
]

{ #category : 'accessing' }
FzfRankedMatch >> p3 [

	^ p3
]

{ #category : 'accessing' }
FzfRankedMatch >> p4 [

	^ p4
]

{ #category : 'accessing' }
FzfRankedMatch >> positions [

	^ positions
]

{ #category : 'accessing' }
FzfRankedMatch >> positions: anArray [

	positions := anArray
]

{ #category : 'printing' }
FzfRankedMatch >> printOn: aStream [

	super printOn: aStream.
	aStream
		nextPut: $(;
		print: text;
		nextPutAll: ' score=';
		print: score;
		nextPut: $)
]

{ #category : 'accessing' }
FzfRankedMatch >> score [

	^ score
]

{ #category : 'accessing' }
FzfRankedMatch >> text [

	^ text
]

{ #category : 'private' }
FzfRankedMatch >> trimmedLengthOf: aString [

	<llvmAot>
	<llvmBranchless>
	| start end |
	start := 1.
	end := aString size.
	[ start <= end and: [ (aString at: start) isSeparator ] ] whileTrue: [ start := start + 1 ].
	[ end >= start and: [ (aString at: end) isSeparator ] ] whileTrue: [ end := end - 1 ].
	^ end - start + 1
]
