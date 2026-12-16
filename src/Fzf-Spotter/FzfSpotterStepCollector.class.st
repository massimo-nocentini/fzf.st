"
I stand in for `StSpotterStep` when invoking existing `<stSpotterOrder:>` methods on any Pharo object during `FzfSpotter` dive-in, collecting all declared `FzfSpotterListProcessorCollector` definitions cleanly.
"
Class {
	#name : 'FzfSpotterStepCollector',
	#superclass : 'Object',
	#instVars : [
		'origin',
		'processors',
		'currentOrder'
	],
	#category : 'Fzf-Spotter',
	#package : 'Fzf-Spotter'
}

{ #category : 'instance creation' }
FzfSpotterStepCollector class >> on: anObject [

	^ self new
		  origin: anObject;
		  yourself
]

{ #category : 'accessing' }
FzfSpotterStepCollector >> currentOrder: aNumber [

	currentOrder := aNumber
]

{ #category : 'initialization' }
FzfSpotterStepCollector >> initialize [

	super initialize.
	processors := OrderedCollection new.
	currentOrder := 100
]

{ #category : 'spotter protocol' }
FzfSpotterStepCollector >> listProcessor [

	| proc |
	proc := FzfSpotterListProcessorCollector new
		        order: currentOrder;
		        yourself.
	processors add: proc.
	^ proc
]

{ #category : 'accessing' }
FzfSpotterStepCollector >> origin [

	^ origin
]

{ #category : 'accessing' }
FzfSpotterStepCollector >> origin: anObject [

	origin := anObject
]

{ #category : 'spotter protocol' }
FzfSpotterStepCollector >> previousProcessorFrom: anObject [
	"Compatibility shim for Collection>>#spotterItemsFor:."

	^ FzfSpotterListProcessorCollector new
		  title: 'Items';
		  yourself
]

{ #category : 'accessing' }
FzfSpotterStepCollector >> processors [

	^ processors
]
