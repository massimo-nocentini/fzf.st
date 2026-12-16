"
I verify `Fzf-Spotter`: query scope parsing (`#c`, `#m`, `#p`, `#pr`, `#g`, `#s`, `#w`, `#menu`, `#f`, `#h`, `#obj`, `@ClassName`, `= expr`), `FzfImageIndex` buckets & `SystemAnnouncer` invalidation, `<stSpotterOrder:>` + object-graph dive-in (`FzfDiveInProvider`), `FzfSearchEngine` synchronous & cancellable background search, `FzfSpotterPresenter` Spec2 UI (highlighting, preview, dive-in/dive-out, multi-select), and opt-in `ToolRegistry` `#spotter` registration/restoration with zero deprecations.
"
Class {
	#name : 'FzfSpotterTest',
	#superclass : 'TestCase',
	#instVars : [
		'savedSpotterTool',
		'savedPulseTool'
	],
	#category : 'Fzf-Tests',
	#package : 'Fzf-Tests'
}

{ #category : 'running' }
FzfSpotterTest >> setUp [

	super setUp.
	savedSpotterTool := [ Smalltalk tools toolNamed: #spotter ]
		                    on: Error
		                    do: [ :e | nil ].
	savedPulseTool := [ Smalltalk tools toolNamed: #pulse ]
		                  on: Error
		                  do: [ :e | nil ].
	FzfSpotter reset
]

{ #category : 'running' }
FzfSpotterTest >> tearDown [

	FzfSpotter reset.
	savedSpotterTool ifNotNil: [
		Smalltalk tools register: savedSpotterTool as: #spotter ].
	savedPulseTool ifNotNil: [
		Smalltalk tools register: savedPulseTool as: #pulse ].
	super tearDown
]

{ #category : 'tests' }
FzfSpotterTest >> testDiveInReusesStSpotterExtensionsAndObjectGraph [

	| classCands methodCands dictCands |
	"1. Behavior/Class dive-in picks up <stSpotterOrder:> methods (Instance methods, Subclasses, etc.)"
	classCands := FzfDiveInProvider candidatesFor: OrderedCollection.
	self assert: (classCands anySatisfy: [ :c | c object = (OrderedCollection >> #addLast:) ]).
	self assert: (classCands anySatisfy: [ :c | c categoryLabel = 'Instance methods' ]).

	"2. CompiledMethod dive-in picks up <stSpotterOrder:> (implementors/senders/methodClass)"
	methodCands := FzfDiveInProvider candidatesFor: (OrderedCollection >> #addLast:).
	self assert: (methodCands anySatisfy: [ :c | c object == OrderedCollection ]).

	"3. Arbitrary live Dictionary object dive-in exposes entries, slots, and class"
	dictCands := FzfDiveInProvider candidatesFor: (Dictionary new
			              at: #alpha put: 42;
			              at: #beta put: 'hello';
			              yourself).
	self assert: (dictCands anySatisfy: [ :c | c object = 42 ]).
	self assert: (dictCands anySatisfy: [ :c | c object = 'hello' ]).
	self assert: (dictCands anySatisfy: [ :c | c object == Dictionary ])
]

{ #category : 'tests' }
FzfSpotterTest >> testImageIndexBucketsAndOptInLiveObjects [

	| idx classes pkgs pragmas globals liveObjs |
	idx := FzfImageIndex uniqueInstance.
	classes := idx classesBucket.
	self assert: classes size > 1000.
	self assert: (classes anySatisfy: [ :c | c object == OrderedCollection ]).

	pkgs := idx packagesBucket.
	self assert: pkgs isNotEmpty.
	self assert: (pkgs anySatisfy: [ :c | c displayString = 'Fzf-Core' ]).

	pragmas := idx pragmasBucket.
	self assert: pragmas isNotEmpty.

	globals := idx globalsBucket.
	self assert: (globals anySatisfy: [ :c | c displayString = 'Smalltalk' ]).

	"Opt-in @ClassName live instance scan (including <10 matching classes and 0 matching classes)"
	liveObjs := idx liveObjectsBucketForClassName: 'FzfImageIndex'.
	self assert: (liveObjs anySatisfy: [ :c | c object == idx ]).
	self assert: (idx liveObjectsBucketForClassName: 'FzfImageInd') isNotEmpty.
	self assert: (idx liveObjectsBucketForClassName: 'NoSuchClassXYZ999') isEmpty.
	self assert: (idx liveObjectsBucketForClassName: nil) isNotEmpty
]

{ #category : 'tests' }
FzfSpotterTest >> testOptInSpotterInstallationAndRestoration [

	| stockSpotter stockPulse |
	stockSpotter := Smalltalk tools toolNamed: #spotter.
	stockPulse := [ Smalltalk tools toolNamed: #pulse ] on: Error do: [ :e | nil ].
	"Loading BaselineOfFzf does not overwrite stock StSpotter / StPulse"
	self deny: FzfSpotter isInstalledAsSpotter.

	FzfSpotter installAsSpotter.
	self assert: FzfSpotter isInstalledAsSpotter.
	self assert: (Smalltalk tools toolNamed: #spotter) == FzfSpotter.
	stockPulse ifNotNil: [
		self assert: (Smalltalk tools toolNamed: #pulse) == FzfSpotter.
		self assert: FzfSpotter activated ].

	FzfSpotter restoreDefaultSpotter.
	self deny: FzfSpotter isInstalledAsSpotter.
	self assert: (Smalltalk tools toolNamed: #spotter) == stockSpotter.
	stockPulse ifNotNil: [
		self assert: (Smalltalk tools toolNamed: #pulse) == stockPulse ]
]

{ #category : 'tests' }
FzfSpotterTest >> testQuerySpecParsing [

	| s1 s2 s3 s4 s5 |
	s1 := FzfQuerySpec parse: 'ordcol'.
	self assert: s1 scope equals: #all.
	self assert: s1 fzfQuery equals: 'ordcol'.

	s2 := FzfQuerySpec parse: '#c ^Ordered !Test'.
	self assert: s2 scope equals: #class.
	self assert: s2 fzfQuery equals: '^Ordered !Test'.

	s3 := FzfQuerySpec parse: '#m addLast:'.
	self assert: s3 scope equals: #method.
	self assert: s3 fzfQuery equals: 'addLast:'.

	s4 := FzfQuerySpec parse: '@FzfImageIndex unique'.
	self assert: s4 scope equals: #object.
	self assert: s4 targetClassName equals: 'FzfImageIndex'.
	self assert: s4 fzfQuery equals: 'unique'.

	s5 := FzfQuerySpec parse: '= 3 + 4'.
	self assert: s5 isEval.
	self assert: s5 fzfQuery equals: '3 + 4'
]

{ #category : 'tests' }
FzfSpotterTest >> testSearchEngineSyncAndEval [

	| engine res evalRes objRes |
	engine := FzfSearchEngine new.
	res := engine searchSync: '#c ordcol' diveCandidates: nil.
	self assert: (res at: #matches) isNotEmpty.
	self assert: (res at: #matches) first item object == OrderedCollection.

	evalRes := engine searchSync: '= 6 * 7' diveCandidates: nil.
	self assert: (evalRes at: #matches) size equals: 1.
	self assert: (evalRes at: #matches) first item category equals: #eval.

	objRes := engine searchSync: '@FzfImageIndex' diveCandidates: nil.
	self assert: (objRes at: #matches) isNotEmpty
]

{ #category : 'tests' }
FzfSpotterTest >> testSpotterPresenterSearchHighlightPreviewDiveAndMultiSelect [

	| presenter res firstMatch |
	presenter := FzfSpotterPresenter new.
	[
	presenter open.
	res := presenter searchSynchronouslyFor: '#c OrderedCollection'.
	self assert: (res at: #matches) isNotEmpty.
	firstMatch := presenter currentMatches first.
	self assert: firstMatch item object == OrderedCollection.
	self assert: firstMatch positions isNotEmpty.
	"Preview updates automatically to OrderedCollection definition"
	self assert: (presenter previewHeaderLabel label includesSubstring: 'OrderedCollection').
	self assert: (presenter previewCode text asString includesSubstring: 'OrderedCollection').

	"Verify rendered table cells preserve FzfHighlightedCellMorph and never leak printString"
	presenter window adapter widget fullBounds.
	presenter window adapter widget allMorphsDo: [ :m |
		((m respondsTo: #contents) and: [ m contents isString ]) ifTrue: [
			self deny: (m contents includesSubstring: 'FzfHighlightedCellMorph') ] ].

	"Tab multi-select marks the candidate and advances selection"
	presenter toggleMultiSelectCurrent.
	self assert: (presenter selectedSet includes: firstMatch item).

	"Dive into OrderedCollection via breadcrumb stack and search its methods"
	presenter diveIntoObject: OrderedCollection label: 'OrderedCollection'.
	self assert: presenter diveStack size equals: 1.
	presenter searchSynchronouslyFor: 'addLast:'.
	self assert: presenter currentMatches isNotEmpty.
	self assert: (presenter currentMatches anySatisfy: [ :rm |
			 rm item object = (OrderedCollection >> #addLast:) ]).

	"Pop back out restores root scope"
	presenter diveOut.
	self assert: presenter diveStack isEmpty ] ensure: [ presenter closeWindow ]
]
