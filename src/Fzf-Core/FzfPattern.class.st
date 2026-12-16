"
I port `src/pattern.go` from `junegunn/fzf`, parsing queries into extended search `termSets` (space-separated AND groups of pipe-separated OR `FzfTerm`s):

- `sbtrkt`        fuzzy-match (or exact when `fuzzy = false`)
- `'wild`         exact-match (flips exactness)
- `'wild'`        exact-boundary-match (word boundaries)
- `^music`        prefix-exact-match
- `.mp3$`         suffix-exact-match
- `^exact$`       equal-match
- `!fire`         inverse-exact-match (negation)
- `!'fire`        inverse-fuzzy-match
- `!^music`       inverse-prefix-match
- `!.mp3$`        inverse-suffix-match
- `a | b`         OR operator within a term set
- `\ `            escaped literal space inside a term

I also preserve `caseMode` (`#smart`, `#ignore`, `#respect`), `sortable`, `cacheable`, `cacheKey`, `--nth` field selection, and the direct single-term fast path.
"
Class {
	#name : 'FzfPattern',
	#superclass : 'Object',
	#instVars : [
		'fuzzy',
		'fuzzyAlgo',
		'extended',
		'caseSensitive',
		'normalize',
		'forward',
		'text',
		'termSets',
		'sortable',
		'cacheable',
		'cacheKey',
		'nth',
		'delimiter',
		'algorithm',
		'directTerm'
	],
	#category : 'Fzf-Core',
	#package : 'Fzf-Core'
}

{ #category : 'instance creation' }
FzfPattern class >> parse: queryString [

	^ self
		  parse: queryString
		  fuzzy: true
		  fuzzyAlgo: #fuzzyV2
		  extended: true
		  caseMode: #smart
		  normalize: true
		  forward: true
		  nth: #(  )
		  delimiter: nil
		  scheme: FzfScheme default
]

{ #category : 'instance creation' }
FzfPattern class >> parse: queryString fuzzy: fuzzyBool fuzzyAlgo: algoSymbol extended: extBool caseMode: caseModeSymbol normalize: normBool forward: fwdBool nth: nthRanges delimiter: delimString scheme: aScheme [

	^ self new
		  initializeQuery: queryString
		  fuzzy: fuzzyBool
		  fuzzyAlgo: algoSymbol
		  extended: extBool
		  caseMode: caseModeSymbol
		  normalize: normBool
		  forward: fwdBool
		  nth: nthRanges
		  delimiter: delimString
		  scheme: aScheme
]

{ #category : 'parsing' }
FzfPattern class >> parseTerms: aString fuzzy: fuzzyBool caseMode: caseModeSymbol normalize: normBool [
	"Port of parseTerms in junegunn/fzf src/pattern.go."

	| escaped tokens sets currentSet switchSet afterBar |
	escaped := aString copyReplaceAll: '\ ' with: (String with: Character tab).
	tokens := self splitOnSpaces: escaped.
	sets := OrderedCollection new.
	currentSet := OrderedCollection new.
	switchSet := false.
	afterBar := false.

	tokens do: [ :rawToken |
		| tokenText lowerText cs normTerm typ inv |
		tokenText := rawToken copyReplaceAll: (String with: Character tab) with: ' '.
		lowerText := tokenText asLowercase.
		cs := caseModeSymbol == #respect or: [
			      caseModeSymbol == #smart and: [ tokenText ~= lowerText ] ].
		normTerm := normBool and: [
			            lowerText = (FzfNormalizer normalizeString: lowerText) ].
		cs ifFalse: [ tokenText := lowerText ].
		typ := fuzzyBool ifTrue: [ #fuzzy ] ifFalse: [ #exact ].
		inv := false.

		(currentSet isNotEmpty and: [ afterBar not and: [ tokenText = '|' ] ])
			ifTrue: [
				switchSet := false.
				afterBar := true ]
			ifFalse: [
				afterBar := false.
				(tokenText beginsWith: '!') ifTrue: [
					inv := true.
					typ := #exact.
					tokenText := tokenText allButFirst ].

				(tokenText ~= '$' and: [ tokenText endsWith: '$' ]) ifTrue: [
					typ := #suffix.
					tokenText := tokenText allButLast ].

				(tokenText size > 2 and: [
					 (tokenText beginsWith: '''') and: [ tokenText endsWith: '''' ] ])
					ifTrue: [
						typ := #exactBoundary.
						tokenText := tokenText copyFrom: 2 to: tokenText size - 1 ]
					ifFalse: [
						(tokenText beginsWith: '''')
							ifTrue: [
								typ := (fuzzyBool and: [ inv not ])
									       ifTrue: [ #exact ]
									       ifFalse: [ #fuzzy ].
								tokenText := tokenText allButFirst ]
							ifFalse: [
								(tokenText beginsWith: '^') ifTrue: [
									typ := typ == #suffix ifTrue: [ #equal ] ifFalse: [ #prefix ].
									tokenText := tokenText allButFirst ] ] ].

				tokenText isNotEmpty ifTrue: [
					switchSet ifTrue: [
						sets add: currentSet asArray.
						currentSet := OrderedCollection new ].
					normTerm ifTrue: [ tokenText := FzfNormalizer normalizeString: tokenText ].
					currentSet add: (FzfTerm
							 type: typ
							 inverted: inv
							 text: tokenText
							 caseSensitive: cs
							 normalize: normTerm).
					switchSet := true ] ] ].

	currentSet isNotEmpty ifTrue: [ sets add: currentSet asArray ].
	^ sets asArray
]

{ #category : 'private' }
FzfPattern class >> splitOnSpaces: aString [
	"Split aString on one or more ASCII space characters (matching Go _splitRegex = regexp.MustCompile(' +'))."

	| parts len i |
	parts := OrderedCollection new.
	len := aString size.
	i := 1.
	[ i <= len ] whileTrue: [
		| start |
		[ i <= len and: [ (aString at: i) = Character space ] ] whileTrue: [ i := i + 1 ].
		i <= len ifTrue: [
			start := i.
			[ i <= len and: [ (aString at: i) ~= Character space ] ] whileTrue: [ i := i + 1 ].
			parts add: (aString copyFrom: start to: i - 1) ] ].
	^ parts asArray
]

{ #category : 'accessing' }
FzfPattern >> algorithm [

	^ algorithm
]

{ #category : 'private' }
FzfPattern >> buildCacheKey [

	| cacheableTerms |
	extended ifFalse: [ ^ text ].
	cacheableTerms := OrderedCollection new.
	termSets do: [ :termSet |
		(termSet size = 1 and: [
			 termSet first isInverted not and: [
				 fuzzy or: [ termSet first type == #exact ] ] ]) ifTrue: [
			cacheableTerms add: termSet first text ] ].
	^ String streamContents: [ :s |
		  cacheableTerms
			  do: [ :t | s nextPutAll: t ]
			  separatedBy: [ s nextPut: Character tab ] ]
]

{ #category : 'accessing' }
FzfPattern >> cacheKey [

	^ cacheKey
]

{ #category : 'accessing' }
FzfPattern >> caseSensitive [

	^ caseSensitive
]

{ #category : 'accessing' }
FzfPattern >> delimiter [

	^ delimiter
]

{ #category : 'accessing' }
FzfPattern >> extended [

	^ extended
]

{ #category : 'accessing' }
FzfPattern >> forward [

	^ forward
]

{ #category : 'accessing' }
FzfPattern >> fuzzy [

	^ fuzzy
]

{ #category : 'accessing' }
FzfPattern >> fuzzyAlgo [

	^ fuzzyAlgo
]

{ #category : 'initialization' }
FzfPattern >> initializeQuery: queryString fuzzy: fuzzyBool fuzzyAlgo: algoSymbol extended: extBool caseMode: caseModeSymbol normalize: normBool forward: fwdBool nth: nthRanges delimiter: delimString scheme: aScheme [

	| asString lowerString |
	fuzzy := fuzzyBool.
	fuzzyAlgo := algoSymbol.
	extended := extBool.
	forward := fwdBool.
	nth := nthRanges ifNil: [ #(  ) ].
	delimiter := delimString.
	algorithm := FzfAlgorithm scheme: (aScheme ifNil: [ FzfScheme default ]).

	extBool
		ifTrue: [
			asString := self trimExtendedQuery: queryString.
			caseSensitive := true.
			normalize := normBool.
			termSets := self class
				            parseTerms: asString
				            fuzzy: fuzzyBool
				            caseMode: caseModeSymbol
				            normalize: normBool.
			sortable := false.
			cacheable := true.
			termSets do: [ :termSet |
				termSet withIndexDo: [ :term :idx |
					term isInverted ifFalse: [ sortable := true ].
					(cacheable and: [
						 idx > 1 or: [
							 term isInverted or: [
								 (fuzzyBool and: [ term type ~~ #fuzzy ]) or: [
									 fuzzyBool not and: [ term type ~~ #exact ] ] ] ] ]) ifTrue: [
						cacheable := false ] ] ] ]
		ifFalse: [
			asString := queryString.
			lowerString := asString asLowercase.
			normalize := normBool and: [
				             lowerString = (FzfNormalizer normalizeString: lowerString) ].
			caseSensitive := caseModeSymbol == #respect or: [
				                 caseModeSymbol == #smart and: [ lowerString ~= asString ] ].
			caseSensitive ifFalse: [ asString := lowerString ].
			normalize ifTrue: [ asString := FzfNormalizer normalizeString: asString ].
			termSets := #(  ).
			sortable := true.
			cacheable := true ].

	text := asString.
	cacheKey := self buildCacheKey.
	directTerm := (extBool and: [
		               nth isEmpty and: [
			               termSets size = 1 and: [
				               termSets first size = 1 and: [
					               termSets first first isInverted not and: [
						               termSets first first type == #fuzzy ] ] ] ] ])
		              ifTrue: [ termSets first first ]
		              ifFalse: [ nil ]
]

{ #category : 'testing' }
FzfPattern >> isCacheable [

	^ cacheable
]

{ #category : 'testing' }
FzfPattern >> isEmpty [

	extended ifFalse: [ ^ text isEmpty ].
	^ termSets isEmpty
]

{ #category : 'testing' }
FzfPattern >> isSortable [

	^ sortable
]

{ #category : 'private' }
FzfPattern >> matchBasic: aString withPositions: withPos slab: slab [

	| tokens algoSym |
	tokens := self tokensFor: aString.
	algoSym := fuzzy ifTrue: [ fuzzyAlgo ] ifFalse: [ #exact ].
	^ self
		  matchTokens: tokens
		  algo: algoSym
		  pattern: text
		  caseSensitive: caseSensitive
		  normalize: normalize
		  withPositions: withPos
		  slab: slab
]

{ #category : 'private' }
FzfPattern >> matchExtended: aString withPositions: withPos slab: slab [
	"Returns { matched. totalScore. minBegin0. minEnd0. maxEnd0. validOffset. positionsOrNil }."

	| tokens totalScore minBegin minEnd maxEnd validOffset allPos |
	tokens := self tokensFor: aString.
	totalScore := 0.
	minBegin := 65535.
	minEnd := 65535.
	maxEnd := 0.
	validOffset := false.
	allPos := withPos ifTrue: [ OrderedCollection new ] ifFalse: [ nil ].

	termSets do: [ :termSet |
		| setMatched positiveMatched setScore setStart0 setEnd0 setPos |
		setMatched := false.
		positiveMatched := false.
		setScore := 0.
		setStart0 := 0.
		setEnd0 := 0.
		setPos := nil.

		termSet do: [ :term |
			positiveMatched ifFalse: [
				| res |
				res := self
					       matchTokens: tokens
					       algo: (term algoSymbolForFuzzyAlgo: fuzzyAlgo)
					       pattern: term text
					       caseSensitive: term caseSensitive
					       normalize: term normalize
					       withPositions: withPos
					       slab: slab.
				res isMatch
					ifTrue: [
						term isInverted ifFalse: [
							setMatched := true.
							positiveMatched := true.
							setScore := res score.
							setStart0 := res zeroBasedStart.
							setEnd0 := res zeroBasedEnd.
							withPos ifTrue: [ setPos := res matchedPositions ] ] ]
					ifFalse: [
						term isInverted ifTrue: [
							setMatched := true.
							setScore := 0.
							setStart0 := 0.
							setEnd0 := 0.
							setPos := nil ] ] ] ].

		setMatched ifFalse: [ ^ nil ].
		totalScore := totalScore + setScore.
		setStart0 < setEnd0 ifTrue: [
			setStart0 < minBegin ifTrue: [ minBegin := setStart0 ].
			setEnd0 < minEnd ifTrue: [ minEnd := setEnd0 ].
			setEnd0 > maxEnd ifTrue: [ maxEnd := setEnd0 ].
			validOffset := true ].
		(withPos and: [ setPos notNil ]) ifTrue: [ allPos addAll: setPos ] ].

	^ {
		  totalScore.
		  minBegin.
		  minEnd.
		  maxEnd.
		  validOffset.
		  (withPos
			   ifTrue: [ allPos asSet asSortedCollection asArray ]
			   ifFalse: [ nil ]) }
]

{ #category : 'matching' }
FzfPattern >> matchString: aString withPositions: withPos slab: slab [
	"Match aString against this pattern. Returns nil when unmatched, or an Array:
	 { score. minBegin0. minEnd0. maxEnd0. validOffset. positionsOrNil }."

	| res |
	self isEmpty ifTrue: [
		^ { 0. 65535. 65535. 0. false. (withPos ifTrue: [ #(  ) ] ifFalse: [ nil ]) } ].

	"Fast path: single non-inverse fuzzy term, no --nth"
	directTerm ifNotNil: [
		res := algorithm
			       matchUsing: fuzzyAlgo
			       text: aString
			       pattern: directTerm text
			       caseSensitive: directTerm caseSensitive
			       normalize: directTerm normalize
			       forward: forward
			       withPositions: withPos
			       slab: slab.
		res isMatch ifFalse: [ ^ nil ].
		^ {
			  res score.
			  res zeroBasedStart.
			  res zeroBasedEnd.
			  res zeroBasedEnd.
			  (res zeroBasedStart < res zeroBasedEnd).
			  (withPos ifTrue: [ res matchedPositions ] ifFalse: [ nil ]) } ].

	extended ifTrue: [
		^ self matchExtended: aString withPositions: withPos slab: slab ].

	res := self matchBasic: aString withPositions: withPos slab: slab.
	res isMatch ifFalse: [ ^ nil ].
	^ {
		  res score.
		  res zeroBasedStart.
		  res zeroBasedEnd.
		  res zeroBasedEnd.
		  (res zeroBasedStart < res zeroBasedEnd).
		  (withPos ifTrue: [ res matchedPositions ] ifFalse: [ nil ]) }
]

{ #category : 'private' }
FzfPattern >> matchTokens: tokens algo: algoSym pattern: patText caseSensitive: cs normalize: norm withPositions: withPos slab: slab [

	tokens do: [ :tok |
		| partText prefixLen res |
		partText := tok first.
		prefixLen := tok second.
		res := algorithm
			       matchUsing: algoSym
			       text: partText
			       pattern: patText
			       caseSensitive: cs
			       normalize: norm
			       forward: forward
			       withPositions: withPos
			       slab: slab.
		res isMatch ifTrue: [
			prefixLen = 0 ifTrue: [ ^ res ].
			^ FzfMatchResult
				  start: res start + prefixLen
				  end: res end + prefixLen
				  score: res score
				  positions: (res positions ifNotNil: [ :ps | ps collect: [ :p | p + prefixLen ] ]) ] ].
	^ FzfMatchResult noMatch
]

{ #category : 'accessing' }
FzfPattern >> normalize [

	^ normalize
]

{ #category : 'accessing' }
FzfPattern >> nth [

	^ nth
]

{ #category : 'accessing' }
FzfPattern >> termSets [

	^ termSets
]

{ #category : 'accessing' }
FzfPattern >> text [

	^ text
]

{ #category : 'private' }
FzfPattern >> tokensFor: aString [

	nth isEmpty ifTrue: [ ^ { { aString. 0 } } ].
	^ FzfFieldRange selectTokensFrom: aString ranges: nth delimiter: delimiter
]

{ #category : 'private' }
FzfPattern >> trimExtendedQuery: queryString [
	"Strip leading spaces and unescaped trailing spaces (preserving trailing '\ ')."

	| s start end |
	start := 1.
	end := queryString size.
	[ start <= end and: [ (queryString at: start) = Character space ] ] whileTrue: [
		start := start + 1 ].
	[
	end >= start and: [
		(queryString at: end) = Character space and: [
			end = start or: [ (queryString at: end - 1) ~= $\ ] ] ] ] whileTrue: [
		end := end - 1 ].
	s := start <= end
		     ifTrue: [ queryString copyFrom: start to: end ]
		     ifFalse: [ '' ].
	^ s
]
