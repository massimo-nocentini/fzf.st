"
I port `junegunn/fzf/src/pattern_test.go` and verify `FzfPattern`, `FzfMatcher`, `--tiebreak` criteria, `--scheme` presets, `--nth` field extraction, `FzfTopKHeap`, and incremental query caching.
"
Class {
	#name : 'FzfPatternAndMatcherTest',
	#superclass : 'TestCase',
	#category : 'Fzf-Tests',
	#package : 'Fzf-Tests'
}

{ #category : 'tests' }
FzfPatternAndMatcherTest >> assertCacheKeyFor: str extended: ext fuzzy: fuzzy key: expectedKey cacheable: expectedCacheable [

	| pat |
	pat := FzfPattern
		       parse: str
		       fuzzy: fuzzy
		       fuzzyAlgo: #fuzzyV2
		       extended: ext
		       caseMode: #smart
		       normalize: false
		       forward: true
		       nth: #(  )
		       delimiter: nil
		       scheme: FzfScheme default.
	self assert: pat cacheKey equals: expectedKey.
	self assert: pat isCacheable equals: expectedCacheable
]

{ #category : 'tests' }
FzfPatternAndMatcherTest >> testCacheKeyAndCacheable [

	| tab |
	tab := Character tab asString.
	self assertCacheKeyFor: 'foo !bar' extended: false fuzzy: true key: 'foo !bar' cacheable: true.
	self assertCacheKeyFor: 'foo | bar !baz' extended: false fuzzy: true key: 'foo | bar !baz' cacheable: true.
	self assertCacheKeyFor: 'foo  bar  baz' extended: true fuzzy: true key: 'foo' , tab , 'bar' , tab , 'baz' cacheable: true.
	self assertCacheKeyFor: 'foo !bar' extended: true fuzzy: true key: 'foo' cacheable: false.
	self assertCacheKeyFor: 'foo !bar   baz' extended: true fuzzy: true key: 'foo' , tab , 'baz' cacheable: false.
	self assertCacheKeyFor: 'foo | bar baz' extended: true fuzzy: true key: 'baz' cacheable: false.
	self assertCacheKeyFor: 'foo | bar | baz' extended: true fuzzy: true key: '' cacheable: false.
	self assertCacheKeyFor: 'foo | bar !baz' extended: true fuzzy: true key: '' cacheable: false.
	self assertCacheKeyFor: '| | foo' extended: true fuzzy: true key: '' cacheable: false.
	self assertCacheKeyFor: '| | | foo' extended: true fuzzy: true key: 'foo' cacheable: false.
	self assertCacheKeyFor: 'foo ''bar' extended: true fuzzy: true key: 'foo' , tab , 'bar' cacheable: false.
	self assertCacheKeyFor: 'foo bar' extended: true fuzzy: false key: 'foo' , tab , 'bar' cacheable: true.
	self assertCacheKeyFor: 'foo ''bar' extended: true fuzzy: false key: 'foo' cacheable: false.
	self assertCacheKeyFor: 'foo ''' extended: true fuzzy: false key: 'foo' cacheable: true
]

{ #category : 'tests' }
FzfPatternAndMatcherTest >> testCaseSensitivityModes [

	| build |
	build := [ :mode :str |
	         FzfPattern
		         parse: str
		         fuzzy: true
		         fuzzyAlgo: #fuzzyV2
		         extended: false
		         caseMode: mode
		         normalize: false
		         forward: true
		         nth: #(  )
		         delimiter: nil
		         scheme: FzfScheme default ].

	self assert: (build value: #smart value: 'abc') text equals: 'abc'.
	self deny: (build value: #smart value: 'abc') caseSensitive.
	self assert: (build value: #smart value: 'Abc') text equals: 'Abc'.
	self assert: (build value: #smart value: 'Abc') caseSensitive.
	self assert: (build value: #ignore value: 'Abc') text equals: 'abc'.
	self deny: (build value: #ignore value: 'Abc') caseSensitive.
	self assert: (build value: #respect value: 'abc') text equals: 'abc'.
	self assert: (build value: #respect value: 'abc') caseSensitive
]

{ #category : 'tests' }
FzfPatternAndMatcherTest >> testEscapedSpacesInExtendedQuery [

	| matcher hits |
	matcher := FzfMatcher new.
	hits := matcher
		        filter: #( 'foo bar baz' 'foobarbaz' 'foo  bar' )
		        query: '''foo\ bar'.
	self assert: (hits collect: #item) equals: #( 'foo bar baz' )
]

{ #category : 'tests' }
FzfPatternAndMatcherTest >> testExtendedMatchingAndOrNegation [

	| items matcher hits |
	items := #(
		'src/core/FzfMatcher.st'
		'src/core/FzfPattern.st'
		'src/tests/FzfMatcherTest.st'
		'docs/README.md'
		'scripts/build.sh' ).
	matcher := FzfMatcher new.

	"AND + negation"
	hits := matcher filter: items query: '^src/ .st$ !Test'.
	self assert: (hits collect: #item) asSet equals: #( 'src/core/FzfMatcher.st' 'src/core/FzfPattern.st' ) asSet.

	"OR operator"
	hits := matcher filter: items query: '.md$ | .sh$'.
	self assert: (hits collect: #item) asSet equals: #( 'docs/README.md' 'scripts/build.sh' ) asSet.

	"Only-inverse query preserves original order (sortable = false)"
	hits := matcher filter: items query: '!src/'.
	self assert: (hits collect: #item) equals: #( 'docs/README.md' 'scripts/build.sh' )
]

{ #category : 'tests' }
FzfPatternAndMatcherTest >> testIncrementalCacheEquivalence [

	| corpus cachedMatcher queries |
	corpus := #(
		'src/main/java/com/example/service/UserService.java'
		'src/test/java/com/example/service/UserServiceTest.java'
		'docs/api/reference/endpoints.md'
		'lib/internal/utils/string_helper.go'
		'pkg/server/http/handler/auth.go'
		'build/output/release/app.exe'
		'config/production/database.yml'
		'scripts/deploy/kubernetes/setup.sh'
		'vendor/github.com/junegunn/fzf/src/core.go'
		'node_modules/.cache/babel/transform.js' ).
	queries := #( 's' 'se' 'ser' 'serv' 'servi' 'servi java' 'servi !Test' 'se' ).
	cachedMatcher := FzfMatcher new
		                 withPositions: true;
		                 yourself.
	queries do: [ :q |
		| fresh cached |
		fresh := (FzfMatcher new withPositions: true; yourself) filter: corpus query: q.
		cached := cachedMatcher filter: corpus query: q.
		self assert: (cached collect: #item) equals: (fresh collect: #item).
		self assert: (cached collect: #score) equals: (fresh collect: #score).
		self assert: (cached collect: #positions) equals: (fresh collect: #positions) ]
]

{ #category : 'tests' }
FzfPatternAndMatcherTest >> testInvertedOrRetainsPositiveScoreAndOffsets [
	"Regression test matching junegunn/fzf pattern.go: '!foo | bar' must continue evaluating 'bar' after '!foo' succeeds so 'bar' keeps its positive score and highlight positions."

	| matcher hits |
	matcher := FzfMatcher new
		           withPositions: true;
		           yourself.
	hits := matcher filter: #( 'baz' 'bar' 'foo' ) query: '!foo | bar'.
	self assert: (hits collect: #item) equals: #( 'bar' 'baz' ).
	self assert: hits first score > 0.
	self assert: hits first positions equals: #( 1 2 3 ).
	self assert: hits second score equals: 0
]

{ #category : 'tests' }
FzfPatternAndMatcherTest >> testNthFieldExtractionAndDelimiter [

	| items matcher hits |
	items := #(
		'100:OrderedCollection:Collections-Sequenceable'
		'200:Array:Collections-Sequenceable'
		'300:SequenceableCollection:Collections-Abstract' ).
	matcher := FzfMatcher new
		           delimiter: ':';
		           nth: '2';
		           withPositions: true;
		           yourself.
	"Searching 'Sequenceable' in field 2 only matches SequenceableCollection (not field 3 package name)"
	hits := matcher filter: items query: 'Sequenceable'.
	self assert: hits size equals: 1.
	self assert: hits first item equals: '300:SequenceableCollection:Collections-Abstract'.
	"Highlight positions are shifted back into full-line coordinates (after '300:')"
	self assert: hits first positions first equals: 5
]

{ #category : 'tests' }
FzfPatternAndMatcherTest >> testParseTermsEmpty [

	| terms |
	terms := FzfPattern parseTerms: ''' ^ !'' !^' fuzzy: true caseMode: #smart normalize: false.
	self assert: terms isEmpty
]

{ #category : 'tests' }
FzfPatternAndMatcherTest >> testParseTermsExtended [

	| terms |
	terms := FzfPattern
		         parseTerms: 'aaa ''bbb ^ccc ddd$ !eee !''fff !^ggg !hhh$ | ^iii$ ^xxx | ''yyy | zzz$ | !ZZZ |'
		         fuzzy: true
		         caseMode: #smart
		         normalize: false.
	self assert: terms size equals: 9.
	self assert: (terms at: 1) first type equals: #fuzzy.
	self deny: (terms at: 1) first isInverted.
	self assert: (terms at: 2) first type equals: #exact.
	self deny: (terms at: 2) first isInverted.
	self assert: (terms at: 3) first type equals: #prefix.
	self assert: (terms at: 4) first type equals: #suffix.
	self assert: (terms at: 5) first type equals: #exact.
	self assert: (terms at: 5) first isInverted.
	self assert: (terms at: 6) first type equals: #fuzzy.
	self assert: (terms at: 6) first isInverted.
	self assert: (terms at: 7) first type equals: #prefix.
	self assert: (terms at: 7) first isInverted.
	self assert: (terms at: 8) first type equals: #suffix.
	self assert: (terms at: 8) first isInverted.
	self assert: (terms at: 8) second type equals: #equal.
	self deny: (terms at: 8) second isInverted.
	self assert: (terms at: 9) size equals: 4.
	self assert: ((terms at: 9) at: 1) type equals: #prefix.
	self assert: ((terms at: 9) at: 2) type equals: #exact.
	self assert: ((terms at: 9) at: 3) type equals: #suffix.
	self assert: ((terms at: 9) at: 4) type equals: #exact.
	self assert: ((terms at: 9) at: 4) isInverted.
	self assert: ((terms at: 9) at: 4) caseSensitive
]

{ #category : 'tests' }
FzfPatternAndMatcherTest >> testParseTermsExtendedExact [

	| terms |
	terms := FzfPattern
		         parseTerms: 'aaa ''bbb ^ccc ddd$ !eee !''fff !^ggg !hhh$'
		         fuzzy: false
		         caseMode: #smart
		         normalize: false.
	self assert: terms size equals: 8.
	self assert: (terms at: 1) first type equals: #exact.
	self assert: (terms at: 2) first type equals: #fuzzy.
	self assert: (terms at: 3) first type equals: #prefix.
	self assert: (terms at: 4) first type equals: #suffix.
	self assert: (terms at: 5) first type equals: #exact.
	self assert: (terms at: 5) first isInverted.
	self assert: (terms at: 6) first type equals: #fuzzy.
	self assert: (terms at: 6) first isInverted.
	self assert: (terms at: 7) first type equals: #prefix.
	self assert: (terms at: 7) first isInverted.
	self assert: (terms at: 8) first type equals: #suffix.
	self assert: (terms at: 8) first isInverted
]

{ #category : 'tests' }
FzfPatternAndMatcherTest >> testTiebreakCriteria [

	| lenHits pathHits tacHits |
	"Length tiebreak prefers shorter string on equal score"
	lenHits := (FzfMatcher new tiebreak: #( #length ); yourself)
		           filter: #( 'abc____longer' 'abc_short' 'abc' )
		           query: 'abc'.
	self assert: (lenHits collect: #item) equals: #( 'abc' 'abc_short' 'abc____longer' ).

	"Pathname tiebreak prefers match in basename over directory component"
	pathHits := (FzfMatcher new scheme: #path; yourself)
		            filter: #( 'core/something_else.st' 'a/b/c/core.st' )
		            query: 'core'.
	self assert: pathHits first item equals: 'a/b/c/core.st'.

	"Tac reverses original index order on tie"
	tacHits := (FzfMatcher new tiebreak: #( #index ); tac: true; yourself)
		           filter: #( 'foo1' 'foo2' 'foo3' )
		           query: 'foo'.
	self assert: (tacHits collect: #item) equals: #( 'foo3' 'foo2' 'foo1' )
]

{ #category : 'tests' }
FzfPatternAndMatcherTest >> testTopKHeapMatchesFullSort [

	| items fullMatcher heapMatcher full top5 |
	items := (1 to: 200) collect: [ :i |
		         'OrderedCollection_' , (i printString) , '_' , ((i \\ 7 = 0) ifTrue: [ 'Fast' ] ifFalse: [ 'Slow' ]) ].
	fullMatcher := FzfMatcher new
		               withPositions: true;
		               yourself.
	heapMatcher := FzfMatcher new
		               topK: 10;
		               withPositions: true;
		               yourself.
	full := (fullMatcher filter: items query: 'ocf') copyFrom: 1 to: 10.
	top5 := heapMatcher filter: items query: 'ocf'.
	self assert: (top5 collect: #item) equals: (full collect: #item).
	self assert: (top5 collect: #score) equals: (full collect: #score).
	self assert: (top5 collect: #positions) equals: (full collect: #positions)
]
