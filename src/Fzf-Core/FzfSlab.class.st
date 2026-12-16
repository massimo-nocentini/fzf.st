"
I am a preallocated reusable integer buffer slab for `FzfAlgorithm>>#fuzzyMatchV2:...`, avoiding per-candidate array allocation during high-volume fuzzy matching across tens of thousands of Pharo image items.

I mirror `util.Slab` from `junegunn/fzf`: when `N * M` exceeds `maxMatrixCells` (default `100 * 1024`), `FuzzyMatchV2` automatically falls back to linear-time `FuzzyMatchV1`.
"
Class {
	#name : 'FzfSlab',
	#superclass : 'Object',
	#instVars : [
		'maxMatrixCells',
		'h0',
		'c0',
		'b',
		'f',
		't',
		'h',
		'c',
		'h1',
		'c1'
	],
	#category : 'Fzf-Core',
	#package : 'Fzf-Core'
}

{ #category : 'instance creation' }
FzfSlab class >> default [

	^ self new
]

{ #category : 'constants' }
FzfSlab class >> defaultMaxMatrixCells [
	"Matches junegunn/fzf slab16Size = 100 * 1024"

	^ 102400
]

{ #category : 'instance creation' }
FzfSlab class >> maxMatrixCells: anInteger [

	^ self new
		  maxMatrixCells: anInteger;
		  yourself
]

{ #category : 'buffers' }
FzfSlab >> bForSize: size [

	b size < size ifTrue: [ b := IntegerArray new: (size max: 256) ].
	^ b
]

{ #category : 'buffers' }
FzfSlab >> c0ForSize: size [

	c0 size < size ifTrue: [ c0 := IntegerArray new: (size max: 256) ].
	^ c0
]

{ #category : 'buffers' }
FzfSlab >> c1ForSize: size [

	c1 size < size ifTrue: [ c1 := IntegerArray new: (size max: 256) ].
	^ c1
]

{ #category : 'buffers' }
FzfSlab >> cForSize: size [

	c size < size ifTrue: [ c := IntegerArray new: (size max: 1024) ].
	^ c
]

{ #category : 'buffers' }
FzfSlab >> fForSize: size [

	f size < size ifTrue: [ f := IntegerArray new: (size max: 64) ].
	^ f
]

{ #category : 'buffers' }
FzfSlab >> h0ForSize: size [

	h0 size < size ifTrue: [ h0 := IntegerArray new: (size max: 256) ].
	^ h0
]

{ #category : 'buffers' }
FzfSlab >> h1ForSize: size [

	h1 size < size ifTrue: [ h1 := IntegerArray new: (size max: 256) ].
	^ h1
]

{ #category : 'buffers' }
FzfSlab >> hForSize: size [

	h size < size ifTrue: [ h := IntegerArray new: (size max: 1024) ].
	^ h
]

{ #category : 'initialization' }
FzfSlab >> initialize [

	super initialize.
	maxMatrixCells := self class defaultMaxMatrixCells.
	h0 := IntegerArray new: 512.
	c0 := IntegerArray new: 512.
	h1 := IntegerArray new: 512.
	c1 := IntegerArray new: 512.
	b := IntegerArray new: 512.
	f := IntegerArray new: 128.
	t := IntegerArray new: 512.
	h := IntegerArray new: 4096.
	c := IntegerArray new: 4096
]

{ #category : 'accessing' }
FzfSlab >> maxMatrixCells [

	^ maxMatrixCells
]

{ #category : 'accessing' }
FzfSlab >> maxMatrixCells: anInteger [

	maxMatrixCells := anInteger
]

{ #category : 'buffers' }
FzfSlab >> tForSize: size [

	t size < size ifTrue: [ t := IntegerArray new: (size max: 256) ].
	^ t
]
