"
I am a bounded binary max-heap (ordered by worst rank at the root) that retains the best `capacity` `FzfRankedMatch` items in O(N log K) time without sorting all N matches.
"
Class {
	#name : 'FzfTopKHeap',
	#superclass : 'Object',
	#instVars : [
		'capacity',
		'heap',
		'size',
		'tac'
	],
	#category : 'Fzf-Core',
	#package : 'Fzf-Core'
}

{ #category : 'instance creation' }
FzfTopKHeap class >> capacity: k [

	^ self capacity: k tac: false
]

{ #category : 'instance creation' }
FzfTopKHeap class >> capacity: k tac: tacBool [

	^ self new
		  initializeCapacity: k tac: tacBool;
		  yourself
]

{ #category : 'adding' }
FzfTopKHeap >> add: aRankedMatch [

	<llvmAot>
	<llvmBranchless>
	capacity <= 0 ifTrue: [ ^ self ].
	size < capacity ifTrue: [
		size := size + 1.
		heap at: size put: aRankedMatch.
		self siftUp: size.
		^ self ].
	"Root is the worst retained item; replace only if aRankedMatch is strictly better"
	(aRankedMatch compareTo: (heap at: 1) tac: tac) < 0 ifTrue: [
		heap at: 1 put: aRankedMatch.
		self siftDown: 1 ]
]

{ #category : 'initialization' }
FzfTopKHeap >> initializeCapacity: k tac: tacBool [

	capacity := k max: 0.
	heap := Array new: (capacity max: 1).
	size := 0.
	tac := tacBool
]

{ #category : 'private' }
FzfTopKHeap >> siftDown: startIdx [

	<llvmAot>
	<llvmAotType: #startIdx as: #SmallInteger>
	<llvmBranchless>
	<llvmJit: #eager>
	| idx item |
	idx := startIdx.
	item := heap at: idx.
	[
	| left right worst child |
	left := idx * 2.
	left > size ifTrue: [
		heap at: idx put: item.
		^ self ].
	right := left + 1.
	worst := left.
	child := heap at: left.
	(right <= size and: [ ((heap at: right) compareTo: child tac: tac) > 0 ]) ifTrue: [
		worst := right.
		child := heap at: right ].
	(child compareTo: item tac: tac) > 0
		ifTrue: [
			heap at: idx put: child.
			idx := worst ]
		ifFalse: [
			heap at: idx put: item.
			^ self ] ] repeat
]

{ #category : 'private' }
FzfTopKHeap >> siftUp: startIdx [

	<llvmAot>
	<llvmAotType: #startIdx as: #SmallInteger>
	<llvmBranchless>
	<llvmJit: #eager>
	| idx item |
	idx := startIdx.
	item := heap at: idx.
	[ idx > 1 ] whileTrue: [
		| parentIdx parent |
		parentIdx := idx // 2.
		parent := heap at: parentIdx.
		(item compareTo: parent tac: tac) > 0
			ifTrue: [
				heap at: idx put: parent.
				idx := parentIdx ]
			ifFalse: [
				heap at: idx put: item.
				^ self ] ].
	heap at: 1 put: item
]

{ #category : 'accessing' }
FzfTopKHeap >> size [

	^ size
]

{ #category : 'converting' }
FzfTopKHeap >> sortedResults [
	"Return retained matches sorted from best to worst."

	| out |
	size = 0 ifTrue: [ ^ #(  ) ].
	out := (heap copyFrom: 1 to: size) asArray.
	out sort: [ :a :b | (a compareTo: b tac: tac) < 0 ].
	^ out
]
