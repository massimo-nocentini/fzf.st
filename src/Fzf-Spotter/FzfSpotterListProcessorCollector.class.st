"
I am a lightweight processor collector returned by `FzfSpotterStepCollector>>#listProcessor` so existing `<stSpotterOrder:>` methods work unchanged inside `FzfSpotter` without depending on `StSpotter` UI internals.
"
Class {
	#name : 'FzfSpotterListProcessorCollector',
	#superclass : 'Object',
	#instVars : [
		'title',
		'candidatesBlock',
		'itemNameBlock',
		'itemIconNameBlock',
		'actLogicBlock',
		'order'
	],
	#category : 'Fzf-Spotter',
	#package : 'Fzf-Spotter'
}

{ #category : 'spotter protocol' }
FzfSpotterListProcessorCollector >> actLogic [

	^ actLogicBlock
]

{ #category : 'spotter protocol' }
FzfSpotterListProcessorCollector >> actLogic: aBlock [

	actLogicBlock := aBlock
]

{ #category : 'spotter protocol' }
FzfSpotterListProcessorCollector >> allCandidates: aBlock [

	candidatesBlock := aBlock
]

{ #category : 'spotter protocol' }
FzfSpotterListProcessorCollector >> candidatesLimit: aNumber [
	"Ignored: FzfSpotter uses fzf scoring + bounded top-K heap."
]

{ #category : 'collecting' }
FzfSpotterListProcessorCollector >> collectCandidatesInto: aCollection [

	| rawItems label |
	candidatesBlock ifNil: [ ^ self ].
	rawItems := [ [ candidatesBlock value ] on: Deprecation do: [ :d | d resume ] ]
		            on: Error
		            do: [ :e | ^ self ].
	rawItems ifNil: [ ^ self ].
	label := title ifNil: [ 'Items' ].
	rawItems do: [ :each |
		| target name icon cand |
		target := (each respondsTo: #value)
			          ifTrue: [
				          (each class name = #StSpotterCandidateLink)
					          ifTrue: [ each value ]
					          ifFalse: [ each ] ]
			          ifFalse: [ each ].
		name := self nameFor: target.
		icon := self iconNameFor: target.
		cand := FzfCandidate
			        object: target
			        display: name
			        category: #diveIn
			        label: label
			        icon: icon
			        detail: target class name.
		actLogicBlock ifNotNil: [
			cand actionBlock: [ :obj |
				[ actLogicBlock cull: obj cull: nil ]
					on: Error
					do: [ :e | obj inspect ] ] ].
		aCollection add: cand ]
]

{ #category : 'spotter protocol' }
FzfSpotterListProcessorCollector >> filter [

	^ nil
]

{ #category : 'spotter protocol' }
FzfSpotterListProcessorCollector >> filter: aFilter [
	"Ignored: FzfSpotter always ranks with junegunn/fzf FuzzyMatchV2."
]

{ #category : 'private' }
FzfSpotterListProcessorCollector >> iconNameFor: anObject [

	itemIconNameBlock ifNotNil: [
		^ [ [ itemIconNameBlock cull: anObject ] on: Deprecation do: [ :d | d resume ] ]
			  on: Error
			  do: [ :e | #smallObjects ] ].
	(anObject respondsTo: #systemIconName) ifTrue: [
		^ [ [ anObject systemIconName ] on: Deprecation do: [ :d | d resume ] ]
			  on: Error
			  do: [ :e | #smallObjects ] ].
	^ #smallObjects
]

{ #category : 'spotter protocol' }
FzfSpotterListProcessorCollector >> itemIcon: aBlock [
	"Compatibility no-op for legacy processors passing Forms instead of icon names."
]

{ #category : 'spotter protocol' }
FzfSpotterListProcessorCollector >> itemIconName [

	^ itemIconNameBlock
]

{ #category : 'spotter protocol' }
FzfSpotterListProcessorCollector >> itemIconName: aBlock [

	itemIconNameBlock := aBlock
]

{ #category : 'spotter protocol' }
FzfSpotterListProcessorCollector >> itemName [

	^ itemNameBlock
]

{ #category : 'spotter protocol' }
FzfSpotterListProcessorCollector >> itemName: aBlockOrSymbol [

	itemNameBlock := aBlockOrSymbol
]

{ #category : 'spotter protocol' }
FzfSpotterListProcessorCollector >> items: aBlock [

	candidatesBlock := aBlock
]

{ #category : 'spotter protocol' }
FzfSpotterListProcessorCollector >> keyBinding: aShortcut [
	"Ignored."
]

{ #category : 'spotter protocol' }
FzfSpotterListProcessorCollector >> matchAlike [
]

{ #category : 'spotter protocol' }
FzfSpotterListProcessorCollector >> matchSubstring [
]

{ #category : 'spotter protocol' }
FzfSpotterListProcessorCollector >> matchSubstrings [
]

{ #category : 'private' }
FzfSpotterListProcessorCollector >> nameFor: anObject [

	itemNameBlock ifNotNil: [
		^ [
		  [
		  (itemNameBlock isSymbol
			   ifTrue: [ anObject perform: itemNameBlock ]
			   ifFalse: [ itemNameBlock cull: anObject ]) asString ]
			  on: Deprecation
			  do: [ :d | d resume ] ]
			  on: Error
			  do: [ :e | anObject printStringLimitedTo: 120 ] ].
	^ [ anObject printStringLimitedTo: 120 ]
		  on: Error
		  do: [ :e | anObject class name ]
]

{ #category : 'accessing' }
FzfSpotterListProcessorCollector >> order [

	^ order ifNil: [ 100 ]
]

{ #category : 'accessing' }
FzfSpotterListProcessorCollector >> order: aNumber [

	order := aNumber
]

{ #category : 'spotter protocol' }
FzfSpotterListProcessorCollector >> sort: aBlock [
	"Ignored: FzfSpotter sorts by fzf V2 score + tiebreak."
]

{ #category : 'spotter protocol' }
FzfSpotterListProcessorCollector >> title [

	^ title
]

{ #category : 'spotter protocol' }
FzfSpotterListProcessorCollector >> title: aString [

	title := aString
]

{ #category : 'spotter protocol' }
FzfSpotterListProcessorCollector >> wantsToDisplayOnEmptyQuery: aBoolean [
	"Ignored: FzfSpotter displays all dive-in candidates on empty query."
]
