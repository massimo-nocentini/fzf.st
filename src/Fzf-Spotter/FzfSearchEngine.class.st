"
I execute cancellable, time-budgeted background fuzzy searches over `FzfImageIndex` buckets (or dive-in candidate arrays) using `FzfPattern` and `FzfTopKHeap`.

Every keystroke increments `generation`, cancelling any in-flight background `Process`. Fast buckets (`History`, `Windows`, `Packages`, `Classes`, `Globals`, `Pragmas`, `Menu`, `Settings`, `Files`) publish an immediate first-frame update via `UIManager default defer:`, followed by chunked streaming over ~140k `Methods` with periodic `Processor yield` so both native JIT and WebAssembly remain silky smooth.
"
Class {
	#name : 'FzfSearchEngine',
	#superclass : 'Object',
	#instVars : [
		'index',
		'generation',
		'workerProcess',
		'topK',
		'chunkSize',
		'frameBudgetMs',
		'scheme'
	],
	#category : 'Fzf-Spotter',
	#package : 'Fzf-Spotter'
}

{ #category : 'instance creation' }
FzfSearchEngine class >> onIndex: anFzfImageIndex [

	^ self new
		  index: anFzfImageIndex;
		  yourself
]

{ #category : 'controlling' }
FzfSearchEngine >> cancel [

	generation := generation + 1.
	workerProcess ifNotNil: [ :proc |
		workerProcess := nil.
		[ proc terminate ]
			on: Error
			do: [ :e |  ] ]
]

{ #category : 'accessing' }
FzfSearchEngine >> chunkSize [

	^ chunkSize
]

{ #category : 'accessing' }
FzfSearchEngine >> chunkSize: anInteger [

	chunkSize := anInteger
]

{ #category : 'accessing' }
FzfSearchEngine >> frameBudgetMs [

	^ frameBudgetMs
]

{ #category : 'accessing' }
FzfSearchEngine >> frameBudgetMs: anInteger [

	frameBudgetMs := anInteger
]

{ #category : 'accessing' }
FzfSearchEngine >> index [

	^ index ifNil: [ index := FzfImageIndex uniqueInstance ]
]

{ #category : 'accessing' }
FzfSearchEngine >> index: anFzfImageIndex [

	index := anFzfImageIndex
]

{ #category : 'initialization' }
FzfSearchEngine >> initialize [

	super initialize.
	generation := 0.
	topK := 150.
	chunkSize := 4000.
	frameBudgetMs := 16.
	scheme := FzfScheme default
]

{ #category : 'private' }
FzfSearchEngine >> patternForSpec: spec [

	| effectiveScheme |
	effectiveScheme := spec scope == #file
		                   ifTrue: [ FzfScheme path ]
		                   ifFalse: [
			                   spec scope == #history
				                   ifTrue: [ FzfScheme history ]
				                   ifFalse: [ scheme ] ].
	^ FzfPattern
		  parse: spec fzfQuery
		  fuzzy: true
		  fuzzyAlgo: #fuzzyV2
		  extended: true
		  caseMode: #smart
		  normalize: true
		  forward: true
		  nth: #(  )
		  delimiter: nil
		  scheme: effectiveScheme
]

{ #category : 'private' }
FzfSearchEngine >> populateHighlightPositionsOn: rankedArray pattern: pattern slab: slab [

	pattern isEmpty ifTrue: [ ^ rankedArray ].
	rankedArray do: [ :rm |
		| posData |
		posData := pattern matchString: rm text withPositions: true slab: slab.
		posData ifNotNil: [ rm positions: (posData at: 6) ] ].
	^ rankedArray
]

{ #category : 'searching' }
FzfSearchEngine >> searchAsync: queryString diveCandidates: diveCandidatesOrNil onProgress: progressBlock onComplete: completeBlock [
	"Launch a cancellable background search. Calls progressBlock/completeBlock on the UI thread via UIManager defer:
	 with arguments (rankedMatchesArray, totalMatchedCount, totalScannedCount, elapsedMs)."

	| myGen |
	self cancel.
	myGen := generation.
	workerProcess := [
		self
			runSearchForGeneration: myGen
			query: queryString
			diveCandidates: diveCandidatesOrNil
			onProgress: progressBlock
			onComplete: completeBlock ]
		                 forkAt: Processor userBackgroundPriority
		                 named: 'FzfSpotter search'
]

{ #category : 'searching' }
FzfSearchEngine >> searchSync: queryString diveCandidates: diveCandidatesOrNil [
	"Synchronous deterministic search returning a Dictionary with #matches, #matchedCount, #totalCount, #elapsedMs."

	| startMs spec buckets pattern criteria slab heap totalCount matchedCount ordIdx results |
	startMs := Time millisecondClockValue.
	spec := FzfQuerySpec parse: queryString.

	(diveCandidatesOrNil isNil and: [ spec isEval ]) ifTrue: [
		| evalCands ranked |
		evalCands := self index evalCandidateFor: spec fzfQuery.
		ranked := evalCands withIndexCollect: [ :cand :i |
			          FzfRankedMatch
				          item: cand
				          text: cand displayString
				          index: i
				          matchData: { 1000. 0. cand displayString size. cand displayString size. true. #(  ) }
				          criteria: #( #score #index ) ].
		^ Dictionary new
			  at: #matches put: ranked;
			  at: #matchedCount put: ranked size;
			  at: #totalCount put: ranked size;
			  at: #elapsedMs put: Time millisecondClockValue - startMs;
			  yourself ].

	buckets := diveCandidatesOrNil
		           ifNotNil: [ { diveCandidatesOrNil } ]
		           ifNil: [
			           self index
				           candidatesForScope: spec scope
				           targetClassName: spec targetClassName ].
	pattern := self patternForSpec: spec.
	criteria := pattern algorithm scheme defaultTiebreak.
	slab := FzfSlab default.
	totalCount := 0.
	buckets do: [ :b | totalCount := totalCount + b size ].

	pattern isEmpty ifTrue: [
		| out |
		out := OrderedCollection new: topK.
		ordIdx := 0.
		buckets do: [ :bucket |
			bucket do: [ :cand |
				out size < topK ifTrue: [
					ordIdx := ordIdx + 1.
					out add: (FzfRankedMatch
							 item: cand
							 text: cand displayString
							 index: ordIdx
							 matchData: { 0. 65535. 65535. 0. false. #(  ) }
							 criteria: criteria) ] ] ].
		^ Dictionary new
			  at: #matches put: out asArray;
			  at: #matchedCount put: totalCount;
			  at: #totalCount put: totalCount;
			  at: #elapsedMs put: Time millisecondClockValue - startMs;
			  yourself ].

	heap := FzfTopKHeap capacity: topK tac: false.
	matchedCount := 0.
	ordIdx := 0.
	buckets do: [ :bucket |
		1 to: bucket size do: [ :i |
			| cand txt data |
			ordIdx := ordIdx + 1.
			cand := bucket at: i.
			txt := cand displayString.
			data := pattern matchString: txt withPositions: false slab: slab.
			data ifNotNil: [
				matchedCount := matchedCount + 1.
				heap add: (FzfRankedMatch
						 item: cand
						 text: txt
						 index: ordIdx
						 matchData: data
						 criteria: criteria) ] ] ].

	results := self populateHighlightPositionsOn: heap sortedResults pattern: pattern slab: slab.
	^ Dictionary new
		  at: #matches put: results;
		  at: #matchedCount put: matchedCount;
		  at: #totalCount put: totalCount;
		  at: #elapsedMs put: Time millisecondClockValue - startMs;
		  yourself
]

{ #category : 'private' }
FzfSearchEngine >> runSearchForGeneration: myGen query: queryString diveCandidates: diveCandidatesOrNil onProgress: progressBlock onComplete: completeBlock [

	| startMs spec buckets pattern criteria slab heap totalCount matchedCount ordIdx lastEmitMs |
	startMs := Time millisecondClockValue.
	spec := FzfQuerySpec parse: queryString.

	(diveCandidatesOrNil isNil and: [ spec isEval ]) ifTrue: [
		| evalCands ranked |
		evalCands := self index evalCandidateFor: spec fzfQuery.
		ranked := evalCands withIndexCollect: [ :cand :i |
			          FzfRankedMatch
				          item: cand
				          text: cand displayString
				          index: i
				          matchData: { 1000. 0. cand displayString size. cand displayString size. true. #(  ) }
				          criteria: #( #score #index ) ].
		myGen = generation ifTrue: [
			UIManager default defer: [
				myGen = generation ifTrue: [
					completeBlock
						value: ranked
						value: ranked size
						value: ranked size
						value: Time millisecondClockValue - startMs ] ] ].
		^ self ].

	buckets := diveCandidatesOrNil
		           ifNotNil: [ { diveCandidatesOrNil } ]
		           ifNil: [
			           self index
				           candidatesForScope: spec scope
				           targetClassName: spec targetClassName ].
	myGen = generation ifFalse: [ ^ self ].

	pattern := self patternForSpec: spec.
	criteria := pattern algorithm scheme defaultTiebreak.
	slab := FzfSlab default.
	totalCount := 0.
	buckets do: [ :b | totalCount := totalCount + b size ].

	pattern isEmpty ifTrue: [
		| out |
		out := OrderedCollection new: topK.
		ordIdx := 0.
		buckets do: [ :bucket |
			bucket do: [ :cand |
				out size < topK ifTrue: [
					ordIdx := ordIdx + 1.
					out add: (FzfRankedMatch
							 item: cand
							 text: cand displayString
							 index: ordIdx
							 matchData: { 0. 65535. 65535. 0. false. #(  ) }
							 criteria: criteria) ] ] ].
		myGen = generation ifTrue: [
			| finalRes elapsed |
			finalRes := out asArray.
			elapsed := Time millisecondClockValue - startMs.
			UIManager default defer: [
				myGen = generation ifTrue: [
					completeBlock value: finalRes value: totalCount value: totalCount value: elapsed ] ] ].
		^ self ].

	heap := FzfTopKHeap capacity: topK tac: false.
	matchedCount := 0.
	ordIdx := 0.
	lastEmitMs := startMs.

	buckets withIndexDo: [ :bucket :bIdx |
		| bSize pos |
		bSize := bucket size.
		pos := 1.
		[ pos <= bSize ] whileTrue: [
			| chunkEnd chunkStartMs |
			myGen = generation ifFalse: [ ^ self ].
			chunkEnd := (pos + chunkSize - 1) min: bSize.
			chunkStartMs := Time millisecondClockValue.
			pos to: chunkEnd do: [ :i |
				| cand txt data |
				ordIdx := ordIdx + 1.
				cand := bucket at: i.
				txt := cand displayString.
				data := pattern matchString: txt withPositions: false slab: slab.
				data ifNotNil: [
					matchedCount := matchedCount + 1.
					heap add: (FzfRankedMatch
							 item: cand
							 text: txt
							 index: ordIdx
							 matchData: data
							 criteria: criteria) ] ].
			pos := chunkEnd + 1.
			"Emit first fast-bucket snapshot immediately before scanning ~140k methods, and periodically during long scans"
			((buckets size > 1 and: [ bIdx = (buckets size - 1) and: [ pos > bSize ] ]) or: [
				 Time millisecondClockValue - lastEmitMs >= 50 ]) ifTrue: [
				| snap snapMatched elapsed |
				myGen = generation ifFalse: [ ^ self ].
				snap := self populateHighlightPositionsOn: heap sortedResults pattern: pattern slab: slab.
				snapMatched := matchedCount.
				elapsed := Time millisecondClockValue - startMs.
				lastEmitMs := Time millisecondClockValue.
				progressBlock ifNotNil: [
					UIManager default defer: [
						myGen = generation ifTrue: [
							progressBlock value: snap value: snapMatched value: totalCount value: elapsed ] ] ] ].
			(Time millisecondClockValue - chunkStartMs >= frameBudgetMs) ifTrue: [
				Processor yield ] ] ].

	myGen = generation ifTrue: [
		| finalRes finalMatched elapsed |
		finalRes := self populateHighlightPositionsOn: heap sortedResults pattern: pattern slab: slab.
		finalMatched := matchedCount.
		elapsed := Time millisecondClockValue - startMs.
		UIManager default defer: [
			myGen = generation ifTrue: [
				completeBlock value: finalRes value: finalMatched value: totalCount value: elapsed ] ] ]
]

{ #category : 'accessing' }
FzfSearchEngine >> topK [

	^ topK
]

{ #category : 'accessing' }
FzfSearchEngine >> topK: anInteger [

	topK := anInteger
]
