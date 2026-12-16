"
I am the high-level vanilla Smalltalk facade for `fzf.st` (`Fzf-Core`).

Example:
```smalltalk
(FzfMatcher new filter: #( 'OrderedCollection' 'Array' 'Dictionary' 'IdentityDictionary' ) query: 'idict')
    collect: #item.
```

I support:
- `scheme:` (`#default`, `#path`, `#history` or an `FzfScheme` instance)
- `tiebreak:` (Array of criteria from `#(#score #length #begin #end #chunk #pathname #index)`)
- `caseMode:` (`#smart`, `#ignore`, `#respect`)
- `fuzzy:` (`true` / `false`), `fuzzyAlgo:` (`#fuzzyV2` / `#fuzzyV1`), `extended:` (`true` / `false`)
- `normalize:` (`true` / `false`), `forward:` (`true` / `false`), `withPositions:` (`true` / `false`)
- `nth:` (`'1,3..5'`) and `delimiter:` (`'/'` or `nil` for whitespace)
- `topK:` (bounded heap size, or `nil` for all matches) and `tac:` (reverse tiebreak index order)
- Incremental query cache narrowing prior matching indices when a cacheable query extends a previous query on the same collection.
"
Class {
	#name : 'FzfMatcher',
	#superclass : 'Object',
	#instVars : [
		'scheme',
		'tiebreak',
		'caseMode',
		'fuzzy',
		'fuzzyAlgo',
		'extended',
		'normalize',
		'forward',
		'withPositions',
		'nth',
		'delimiter',
		'topK',
		'tac',
		'slab',
		'cachedSource',
		'queryCache'
	],
	#category : 'Fzf-Core',
	#package : 'Fzf-Core'
}

{ #category : 'convenience' }
FzfMatcher class >> filter: aCollectionOfStrings query: aQueryString [

	^ self new filter: aCollectionOfStrings query: aQueryString
]

{ #category : 'convenience' }
FzfMatcher class >> filterObjects: aCollection textBlock: aBlock query: aQueryString [

	^ self new filterObjects: aCollection textBlock: aBlock query: aQueryString
]

{ #category : 'accessing' }
FzfMatcher >> caseMode [

	^ caseMode
]

{ #category : 'accessing' }
FzfMatcher >> caseMode: aSymbol [

	caseMode := aSymbol.
	queryCache := Dictionary new
]

{ #category : 'caching' }
FzfMatcher >> clearCache [

	cachedSource := nil.
	queryCache := Dictionary new
]

{ #category : 'accessing' }
FzfMatcher >> delimiter [

	^ delimiter
]

{ #category : 'accessing' }
FzfMatcher >> delimiter: aStringOrNil [

	delimiter := aStringOrNil.
	queryCache := Dictionary new
]

{ #category : 'accessing' }
FzfMatcher >> effectiveTiebreak [

	tiebreak ifNotNil: [ ^ tiebreak ].
	^ scheme defaultTiebreak
]

{ #category : 'accessing' }
FzfMatcher >> extended [

	^ extended
]

{ #category : 'accessing' }
FzfMatcher >> extended: aBoolean [

	extended := aBoolean.
	queryCache := Dictionary new
]

{ #category : 'matching' }
FzfMatcher >> filter: aCollectionOfStrings query: aQueryString [

	^ self
		  filterObjects: aCollectionOfStrings
		  textBlock: [ :s | s ]
		  query: aQueryString
]

{ #category : 'matching' }
FzfMatcher >> filterObjects: aCollection textBlock: aBlock query: aQueryString [
	"Filter and rank aCollection (extracting searchable strings via aBlock) against aQueryString.
	 Answers an Array of FzfRankedMatch."

	| pattern criteria candidateIndices matches matchedIndices useHeap heap limit |
	cachedSource == aCollection ifFalse: [
		cachedSource := aCollection.
		queryCache := Dictionary new ].

	pattern := self patternFor: aQueryString.
	criteria := self effectiveTiebreak.

	pattern isEmpty ifTrue: [
		limit := topK ifNil: [ aCollection size ] ifNotNil: [ topK min: aCollection size ].
		^ (1 to: limit) collect: [ :i |
			  | obj txt |
			  obj := aCollection at: i.
			  txt := aBlock value: obj.
			  FzfRankedMatch
				  item: obj
				  text: txt
				  index: i
				  matchData: { 0. 65535. 65535. 0. false. (withPositions ifTrue: [ #(  ) ] ifFalse: [ nil ]) }
				  criteria: criteria ] ].

	candidateIndices := self lookupCachedIndicesFor: pattern.
	useHeap := topK notNil and: [ pattern isSortable ].
	heap := useHeap ifTrue: [ FzfTopKHeap capacity: topK tac: tac ] ifFalse: [ nil ].
	matches := useHeap ifTrue: [ nil ] ifFalse: [ OrderedCollection new ].
	matchedIndices := pattern isCacheable ifTrue: [ OrderedCollection new ] ifFalse: [ nil ].

	candidateIndices
		ifNil: [
			1 to: aCollection size do: [ :idx |
				| obj txt data ranked |
				obj := aCollection at: idx.
				txt := aBlock value: obj.
				data := pattern matchString: txt withPositions: (withPositions and: [ useHeap not ]) slab: slab.
				data ifNotNil: [
					matchedIndices ifNotNil: [ matchedIndices add: idx ].
					ranked := FzfRankedMatch
						          item: obj
						          text: txt
						          index: idx
						          matchData: data
						          criteria: criteria.
					useHeap
						ifTrue: [ heap add: ranked ]
						ifFalse: [ matches add: ranked ] ] ] ]
		ifNotNil: [
			candidateIndices do: [ :idx |
				| obj txt data ranked |
				obj := aCollection at: idx.
				txt := aBlock value: obj.
				data := pattern matchString: txt withPositions: (withPositions and: [ useHeap not ]) slab: slab.
				data ifNotNil: [
					matchedIndices ifNotNil: [ matchedIndices add: idx ].
					ranked := FzfRankedMatch
						          item: obj
						          text: txt
						          index: idx
						          matchData: data
						          criteria: criteria.
					useHeap
						ifTrue: [ heap add: ranked ]
						ifFalse: [ matches add: ranked ] ] ] ].

	(pattern isCacheable and: [ pattern cacheKey isNotEmpty ]) ifTrue: [
		queryCache size > 32 ifTrue: [ queryCache := Dictionary new ].
		queryCache at: pattern cacheKey put: matchedIndices asArray ].

	useHeap ifTrue: [
		| topResults |
		topResults := heap sortedResults.
		"Compute highlight positions only for the winning top-K items"
		withPositions ifTrue: [
			topResults do: [ :each |
				| posData |
				posData := pattern matchString: each text withPositions: true slab: slab.
				posData ifNotNil: [ each positions: (posData at: 6) ] ] ].
		^ topResults ].

	pattern isSortable ifTrue: [
		matches sort: [ :a :b | (a compareTo: b tac: tac) < 0 ] ].
	(topK notNil and: [ matches size > topK ]) ifTrue: [
		^ (matches copyFrom: 1 to: topK) asArray ].
	^ matches asArray
]

{ #category : 'accessing' }
FzfMatcher >> forward [

	^ forward
]

{ #category : 'accessing' }
FzfMatcher >> forward: aBoolean [

	forward := aBoolean.
	queryCache := Dictionary new
]

{ #category : 'accessing' }
FzfMatcher >> fuzzy [

	^ fuzzy
]

{ #category : 'accessing' }
FzfMatcher >> fuzzy: aBoolean [

	fuzzy := aBoolean.
	queryCache := Dictionary new
]

{ #category : 'accessing' }
FzfMatcher >> fuzzyAlgo [

	^ fuzzyAlgo
]

{ #category : 'accessing' }
FzfMatcher >> fuzzyAlgo: aSymbol [

	fuzzyAlgo := aSymbol
]

{ #category : 'initialization' }
FzfMatcher >> initialize [

	super initialize.
	scheme := FzfScheme default.
	tiebreak := nil.
	caseMode := #smart.
	fuzzy := true.
	fuzzyAlgo := #fuzzyV2.
	extended := true.
	normalize := true.
	forward := true.
	withPositions := false.
	nth := #(  ).
	delimiter := nil.
	topK := nil.
	tac := false.
	slab := FzfSlab default.
	queryCache := Dictionary new
]

{ #category : 'private' }
FzfMatcher >> lookupCachedIndicesFor: aPattern [
	"Look up an exact or shortest-superset prefix cache entry when aPattern is cacheable."

	| key bestKey bestIndices |
	aPattern isCacheable ifFalse: [ ^ nil ].
	key := aPattern cacheKey.
	key isEmpty ifTrue: [ ^ nil ].
	(queryCache at: key ifAbsent: [ nil ]) ifNotNil: [ :exact | ^ exact ].
	"Only narrow from strict prefixes of key when caseMode is not #smart uppercase-tightening across tokens,
	 or more generally: any prefix of a cacheable key is a valid superset for fuzzy/exact matching
	 when the prefix has the same case sensitivity."
	bestKey := nil.
	bestIndices := nil.
	queryCache keysAndValuesDo: [ :k :indices |
		(k isNotEmpty and: [
			 k size < key size and: [
				 (key beginsWith: k) and: [
					 (bestKey isNil or: [ k size > bestKey size ]) and: [
						 "Ensure prefix didn't force case-sensitivity that key relaxed (impossible for prefix of key)"
						 true ] ] ] ]) ifTrue: [
			bestKey := k.
			bestIndices := indices ] ].
	^ bestIndices
]

{ #category : 'accessing' }
FzfMatcher >> normalize [

	^ normalize
]

{ #category : 'accessing' }
FzfMatcher >> normalize: aBoolean [

	normalize := aBoolean.
	queryCache := Dictionary new
]

{ #category : 'accessing' }
FzfMatcher >> nth [

	^ nth
]

{ #category : 'accessing' }
FzfMatcher >> nth: aRangeSpecOrArray [

	nth := aRangeSpecOrArray isString
		       ifTrue: [ FzfFieldRange parseRanges: aRangeSpecOrArray ]
		       ifFalse: [ aRangeSpecOrArray ifNil: [ #(  ) ] ].
	queryCache := Dictionary new
]

{ #category : 'parsing' }
FzfMatcher >> patternFor: aQueryString [

	^ FzfPattern
		  parse: aQueryString
		  fuzzy: fuzzy
		  fuzzyAlgo: fuzzyAlgo
		  extended: extended
		  caseMode: caseMode
		  normalize: normalize
		  forward: forward
		  nth: nth
		  delimiter: delimiter
		  scheme: scheme
]

{ #category : 'accessing' }
FzfMatcher >> scheme [

	^ scheme
]

{ #category : 'accessing' }
FzfMatcher >> scheme: aSchemeOrSymbol [

	scheme := aSchemeOrSymbol isSymbol
		          ifTrue: [ FzfScheme named: aSchemeOrSymbol ]
		          ifFalse: [ aSchemeOrSymbol ].
	queryCache := Dictionary new
]

{ #category : 'accessing' }
FzfMatcher >> slab [

	^ slab
]

{ #category : 'accessing' }
FzfMatcher >> tac [

	^ tac
]

{ #category : 'accessing' }
FzfMatcher >> tac: aBoolean [

	tac := aBoolean
]

{ #category : 'accessing' }
FzfMatcher >> tiebreak [

	^ tiebreak
]

{ #category : 'accessing' }
FzfMatcher >> tiebreak: aCriteriaArray [
	"Set tiebreak criteria, automatically prepending #score when omitted."

	(aCriteriaArray isNil or: [ aCriteriaArray isEmpty ]) ifTrue: [
		tiebreak := nil.
		^ self ].
	tiebreak := (aCriteriaArray includes: #score)
		            ifTrue: [ aCriteriaArray asArray ]
		            ifFalse: [ #( #score ) , aCriteriaArray asArray ]
]

{ #category : 'accessing' }
FzfMatcher >> topK [

	^ topK
]

{ #category : 'accessing' }
FzfMatcher >> topK: anIntegerOrNil [

	topK := anIntegerOrNil
]

{ #category : 'accessing' }
FzfMatcher >> withPositions [

	^ withPositions
]

{ #category : 'accessing' }
FzfMatcher >> withPositions: aBoolean [

	withPositions := aBoolean
]
