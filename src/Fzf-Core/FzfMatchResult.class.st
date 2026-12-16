"
I represent the low-level result of running a single `FzfAlgorithm` matcher against a string:
- `matched`: `true` when matched, `false` otherwise;
- `start` and `end`: Smalltalk 1-based inclusive indices (for an empty match at 0-based offset `k`, `start = k + 1` and `end = k`; for a non-match, `start = 0` and `end = 0`);
- `score`: integer fzf score;
- `positions`: optional sorted `Array` of 1-based matched character indices (or `nil` when positions were not requested or the match is contiguous `[start..end]`).
"
Class {
	#name : 'FzfMatchResult',
	#superclass : 'Object',
	#instVars : [
		'matched',
		'start',
		'end',
		'score',
		'positions'
	],
	#classVars : [
		'NoMatch'
	],
	#category : 'Fzf-Core',
	#package : 'Fzf-Core'
}

{ #category : 'instance creation' }
FzfMatchResult class >> emptyAtZeroBased: zeroBasedOffset withPositions: withPos [

	^ self
		  start: zeroBasedOffset + 1
		  end: zeroBasedOffset
		  score: 0
		  positions: (withPos ifTrue: [ #(  ) ] ifFalse: [ nil ])
]

{ #category : 'initialization' }
FzfMatchResult class >> initialize [

	NoMatch := self basicNew
		           initializeMatched: false
		           start: 0
		           end: 0
		           score: 0
		           positions: nil
]

{ #category : 'instance creation' }
FzfMatchResult class >> noMatch [

	^ NoMatch ifNil: [
		  NoMatch := self basicNew
			             initializeMatched: false
			             start: 0
			             end: 0
			             score: 0
			             positions: nil ]
]

{ #category : 'instance creation' }
FzfMatchResult class >> start: startIdx end: endIdx score: scoreInt [

	^ self
		  start: startIdx
		  end: endIdx
		  score: scoreInt
		  positions: nil
]

{ #category : 'instance creation' }
FzfMatchResult class >> start: startIdx end: endIdx score: scoreInt positions: posArray [

	^ self basicNew
		  initializeMatched: true
		  start: startIdx
		  end: endIdx
		  score: scoreInt
		  positions: posArray
]

{ #category : 'comparing' }
FzfMatchResult >> = other [

	self == other ifTrue: [ ^ true ].
	self class == other class ifFalse: [ ^ false ].
	^ matched = other isMatch and: [
		  start = other start and: [
			  end = other end and: [
				  score = other score and: [ positions = other positions ] ] ] ]
]

{ #category : 'accessing' }
FzfMatchResult >> end [

	^ end
]

{ #category : 'comparing' }
FzfMatchResult >> hash [

	^ (((matched hash bitXor: start hash) bitXor: end hash) bitXor: score hash)
		  bitXor: positions hash
]

{ #category : 'initialization' }
FzfMatchResult >> initializeMatched: aBoolean start: startIdx end: endIdx score: scoreInt positions: posArray [

	matched := aBoolean.
	start := startIdx.
	end := endIdx.
	score := scoreInt.
	positions := posArray
]

{ #category : 'testing' }
FzfMatchResult >> isMatch [

	^ matched
]

{ #category : 'accessing' }
FzfMatchResult >> matchedPositions [
	"Return all 1-based matched character indices (expanding contiguous start..end when positions is nil)."

	matched ifFalse: [ ^ #(  ) ].
	positions ifNotNil: [ ^ positions ].
	end < start ifTrue: [ ^ #(  ) ].
	^ (start to: end) asArray
]

{ #category : 'accessing' }
FzfMatchResult >> positions [

	^ positions
]

{ #category : 'printing' }
FzfMatchResult >> printOn: aStream [

	super printOn: aStream.
	matched
		ifTrue: [
			aStream
				nextPutAll: '(start: ';
				print: start;
				nextPutAll: ' end: ';
				print: end;
				nextPutAll: ' score: ';
				print: score;
				nextPut: $) ]
		ifFalse: [ aStream nextPutAll: '(noMatch)' ]
]

{ #category : 'accessing' }
FzfMatchResult >> score [

	^ score
]

{ #category : 'accessing' }
FzfMatchResult >> start [

	^ start
]

{ #category : 'accessing' }
FzfMatchResult >> zeroBasedEnd [
	"Exclusive 0-based end index matching junegunn/fzf algo.Result.End (-1 when not matched)."

	matched ifFalse: [ ^ -1 ].
	^ end
]

{ #category : 'accessing' }
FzfMatchResult >> zeroBasedStart [
	"Inclusive 0-based start index matching junegunn/fzf algo.Result.Start (-1 when not matched)."

	matched ifFalse: [ ^ -1 ].
	^ start - 1
]
