"
I collect dive-in `FzfCandidate`s for ANY Pharo object by combining:
1. Custom `<fzfSource: priority>` methods on the object's class hierarchy;
2. Existing Pharo `<stSpotterOrder: priority>` extensions (via `FzfSpotterStepCollector`, reusing all 45+ built-in and third-party Spotter extensions without modification);
3. Universal object-graph navigation (named instance variables/slots, Dictionary associations, indexed collection elements up to a safe cap, and the object's `class`) so EVERY object in a Pharo image can be explored via fuzzy search.
"
Class {
	#name : 'FzfDiveInProvider',
	#superclass : 'Object',
	#category : 'Fzf-Spotter',
	#package : 'Fzf-Spotter'
}

{ #category : 'collecting' }
FzfDiveInProvider class >> candidatesFor: anObject [

	| candidates |
	candidates := OrderedCollection new.
	anObject ifNil: [ ^ #(  ) ].
	self collectFzfSourcesFor: anObject into: candidates.
	self collectSpotterExtensionsFor: anObject into: candidates.
	self collectObjectGraphFor: anObject into: candidates.
	^ candidates asArray
]

{ #category : 'private' }
FzfDiveInProvider class >> collectFzfSourcesFor: anObject into: aCollection [

	| pragmas |
	pragmas := (Pragma allNamed: #fzfSource: from: anObject class to: Object) sorted: [ :a :b |
		           a arguments first <= b arguments first ].
	pragmas do: [ :pragma |
		[
		| res |
		res := anObject perform: pragma method selector.
		res ifNotNil: [
			res do: [ :each |
				(each isKindOf: FzfCandidate)
					ifTrue: [ aCollection add: each ]
					ifFalse: [
						aCollection add: (FzfCandidate
								 object: each
								 display: ([ each printStringLimitedTo: 120 ] on: Error do: [ :e | each class name ])
								 category: #diveIn
								 label: pragma method selector asString
								 icon: #smallObjects
								 detail: each class name) ] ] ] ]
			on: Error
			do: [ :e |  ] ]
]

{ #category : 'private' }
FzfDiveInProvider class >> collectObjectGraphFor: anObject into: aCollection [

	| ivars |
	"Always offer jumping to the object's class"
	anObject isBehavior ifFalse: [
		aCollection add: (FzfCandidate
				 object: anObject class
				 display: 'class -> ' , anObject class name
				 category: #class
				 label: 'Class'
				 icon: #class
				 detail: anObject class name) ].

	"Named instance variables / slots"
	[
	ivars := anObject class allInstVarNames.
	ivars withIndexDo: [ :ivName :idx |
		| val valStr |
		val := anObject instVarAt: idx.
		valStr := [ val printStringLimitedTo: 100 ]
			          on: Error
			          do: [ :e | val class name ].
		aCollection add: (FzfCandidate
				 object: val
				 display: ivName , ': ' , valStr
				 category: #diveIn
				 label: 'Slot'
				 icon: #smallObjects
				 detail: val class name) ] ]
		on: Error
		do: [ :e |  ].

	"Dictionary entries"
	(anObject isKindOf: Dictionary) ifTrue: [
		| count |
		count := 0.
		[
		anObject associationsDo: [ :assoc |
			count < 500 ifTrue: [
				| kStr vStr |
				count := count + 1.
				kStr := [ assoc key printStringLimitedTo: 60 ]
					        on: Error
					        do: [ :e | assoc key class name ].
				vStr := [ assoc value printStringLimitedTo: 80 ]
					        on: Error
					        do: [ :e | assoc value class name ].
				aCollection add: (FzfCandidate
						 object: assoc value
						 display: kStr , ' -> ' , vStr
						 category: #diveIn
						 label: 'Entry'
						 icon: #collection
						 detail: assoc value class name) ] ] ]
			on: Error
			do: [ :e |  ].
		^ self ].

	"Sequenceable / variable indexed items (excluding String/ByteArray)"
	((anObject isKindOf: SequenceableCollection) and: [
		 (anObject isString or: [ anObject isKindOf: ByteArray ]) not ]) ifTrue: [
		| limit |
		limit := anObject size min: 500.
		1 to: limit do: [ :i |
			| elem elemStr |
			elem := anObject at: i.
			elemStr := [ elem printStringLimitedTo: 100 ]
				           on: Error
				           do: [ :e | elem class name ].
			aCollection add: (FzfCandidate
					 object: elem
					 display: '[' , i asString , '] ' , elemStr
					 category: #diveIn
					 label: 'Item'
					 icon: #collection
					 detail: elem class name) ] ]
]

{ #category : 'private' }
FzfDiveInProvider class >> collectSpotterExtensionsFor: anObject into: aCollection [

	| pragmas collector |
	pragmas := (Pragma allNamed: #stSpotterOrder: from: anObject class to: Object) sorted: [ :a :b |
		           a arguments first <= b arguments first ].
	collector := FzfSpotterStepCollector on: anObject.
	pragmas do: [ :pragma |
		[
		[
		collector currentOrder: pragma arguments first.
		anObject perform: pragma method selector with: collector ]
			on: Deprecation
			do: [ :d | d resume ] ]
			on: Error
			do: [ :e |  ] ].
	(collector processors sorted: [ :a :b | a order <= b order ]) do: [ :proc |
		proc collectCandidatesInto: aCollection ]
]
