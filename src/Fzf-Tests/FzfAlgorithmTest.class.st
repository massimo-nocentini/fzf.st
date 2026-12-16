"
I port the golden algorithm test suite from `junegunn/fzf/src/algo/algo_test.go`, verifying exact start/end indices, scores, positions, normalization, reused slab safety, and 1-char / 2-char fast-path equivalence across `FuzzyMatchV2`, `FuzzyMatchV1`, `ExactMatchNaive`, `ExactMatchBoundary`, `PrefixMatch`, `SuffixMatch`, and `EqualMatch`.
"
Class {
	#name : 'FzfAlgorithmTest',
	#superclass : 'TestCase',
	#instVars : [
		'algo'
	],
	#category : 'Fzf-Tests',
	#package : 'Fzf-Tests'
}

{ #category : 'helpers' }
FzfAlgorithmTest >> assertAlgo: algoSym caseSensitive: cs forward: fwd input: input pattern: rawPat start: expectedStart0 end: expectedEnd0 score: expectedScore [

	self
		assertAlgo: algoSym
		caseSensitive: cs
		normalize: false
		forward: fwd
		input: input
		pattern: rawPat
		start: expectedStart0
		end: expectedEnd0
		score: expectedScore
]

{ #category : 'helpers' }
FzfAlgorithmTest >> assertAlgo: algoSym caseSensitive: cs normalize: norm forward: fwd input: input pattern: rawPat start: expectedStart0 end: expectedEnd0 score: expectedScore [

	| pat res start0 end0 |
	pat := cs ifTrue: [ rawPat ] ifFalse: [ rawPat asLowercase ].
	res := algo
		       matchUsing: algoSym
		       text: input
		       pattern: pat
		       caseSensitive: cs
		       normalize: norm
		       forward: fwd
		       withPositions: true
		       slab: nil.
	(res positions isNil or: [ res positions isEmpty ])
		ifTrue: [
			start0 := res zeroBasedStart.
			end0 := res zeroBasedEnd ]
		ifFalse: [
			start0 := res positions first - 1.
			end0 := res positions last ].
	self
		assert: start0 = expectedStart0
		description: 'Start mismatch for ' , algoSym , ' input=' , input printString , ' pat=' , pat printString , ' got=' , start0 printString , ' expected=' , expectedStart0 printString.
	self
		assert: end0 = expectedEnd0
		description: 'End mismatch for ' , algoSym , ' input=' , input printString , ' pat=' , pat printString , ' got=' , end0 printString , ' expected=' , expectedEnd0 printString.
	self
		assert: res score = expectedScore
		description: 'Score mismatch for ' , algoSym , ' input=' , input printString , ' pat=' , pat printString , ' got=' , res score printString , ' expected=' , expectedScore printString
]

{ #category : 'running' }
FzfAlgorithmTest >> setUp [

	super setUp.
	algo := FzfAlgorithm default
]

{ #category : 'tests' }
FzfAlgorithmTest >> testEmptyPattern [

	#( true false ) do: [ :dir |
		self assertAlgo: #fuzzyV1 caseSensitive: true forward: dir input: 'foobar' pattern: '' start: 0 end: 0 score: 0.
		self assertAlgo: #fuzzyV2 caseSensitive: true forward: dir input: 'foobar' pattern: '' start: 0 end: 0 score: 0.
		self assertAlgo: #exact caseSensitive: true forward: dir input: 'foobar' pattern: '' start: 0 end: 0 score: 0.
		self assertAlgo: #prefix caseSensitive: true forward: dir input: 'foobar' pattern: '' start: 0 end: 0 score: 0.
		self assertAlgo: #suffix caseSensitive: true forward: dir input: 'foobar' pattern: '' start: 6 end: 6 score: 0 ]
]

{ #category : 'tests' }
FzfAlgorithmTest >> testEqualMatch [

	| whiteBonus expected |
	whiteBonus := FzfScheme default bonusBoundaryWhite.
	expected := (FzfScheme scoreMatch + whiteBonus) * 3 + ((FzfScheme bonusFirstCharMultiplier - 1) * whiteBonus).
	self assertAlgo: #equal caseSensitive: true forward: true input: 'ABC' pattern: 'AbC' start: -1 end: -1 score: 0.
	self assertAlgo: #equal caseSensitive: true forward: true input: 'AbC' pattern: 'AbC' start: 0 end: 3 score: expected.
	self assertAlgo: #equal caseSensitive: true forward: true input: 'AbC  ' pattern: 'AbC' start: 0 end: 3 score: expected.
	self assertAlgo: #equal caseSensitive: true forward: true input: ' AbC ' pattern: 'AbC' start: 1 end: 4 score: expected.
	self assertAlgo: #equal caseSensitive: true forward: true input: '  AbC' pattern: 'AbC' start: 2 end: 5 score: expected
]

{ #category : 'tests' }
FzfAlgorithmTest >> testExactMatchBoundary [

	| rSpace rUnder rMid |
	rSpace := algo exactMatchBoundary: 'foo bar baz' pattern: 'bar' caseSensitive: false normalize: false forward: true withPositions: false slab: nil.
	self assert: rSpace isMatch.
	self assert: rSpace zeroBasedStart equals: 4.
	self assert: rSpace zeroBasedEnd equals: 7.

	rUnder := algo exactMatchBoundary: 'foo_bar_baz' pattern: 'bar' caseSensitive: false normalize: false forward: true withPositions: false slab: nil.
	self assert: rUnder isMatch.
	self assert: rUnder zeroBasedStart equals: 4.
	self assert: rUnder zeroBasedEnd equals: 7.
	"Underscore boundaries rank strictly lower than space/delimiter boundaries"
	self assert: rUnder score < rSpace score.

	rMid := algo exactMatchBoundary: 'foobarbaz' pattern: 'bar' caseSensitive: false normalize: false forward: true withPositions: false slab: nil.
	self deny: rMid isMatch
]

{ #category : 'tests' }
FzfAlgorithmTest >> testExactMatchNaive [

	| sm bCamel bConsec bDelim bBound mult |
	sm := FzfScheme scoreMatch.
	bCamel := FzfScheme bonusCamel123.
	bConsec := FzfScheme bonusConsecutive.
	bBound := FzfScheme bonusBoundary.
	bDelim := FzfScheme default bonusBoundaryDelimiter.
	mult := FzfScheme bonusFirstCharMultiplier.

	#( true false ) do: [ :dir |
		self assertAlgo: #exact caseSensitive: true forward: dir input: 'fooBarbaz' pattern: 'oBA' start: -1 end: -1 score: 0.
		self assertAlgo: #exact caseSensitive: true forward: dir input: 'fooBarbaz' pattern: 'fooBarbazz' start: -1 end: -1 score: 0.

		self assertAlgo: #exact caseSensitive: false forward: dir input: 'fooBarbaz' pattern: 'oBA' start: 2 end: 5 score: sm * 3 + bCamel + bConsec.
		self assertAlgo: #exact caseSensitive: false forward: dir input: '/AutomatorDocument.icns' pattern: 'rdoc' start: 9 end: 13 score: sm * 4 + bCamel + (bConsec * 2).
		self assertAlgo: #exact caseSensitive: false forward: dir input: '/man1/zshcompctl.1' pattern: 'zshc' start: 6 end: 10 score: sm * 4 + (bDelim * (mult + 3)).
		self assertAlgo: #exact caseSensitive: false forward: dir input: '/.oh-my-zsh/cache' pattern: 'zsh/c' start: 8 end: 13 score: sm * 5 + (bBound * (mult + 3)) + bDelim ]
]

{ #category : 'tests' }
FzfAlgorithmTest >> testExactMatchNaiveBackward [

	| sm bConsec |
	sm := FzfScheme scoreMatch.
	bConsec := FzfScheme bonusConsecutive.
	self assertAlgo: #exact caseSensitive: false forward: true input: 'foobar foob' pattern: 'oo' start: 1 end: 3 score: sm * 2 + bConsec.
	self assertAlgo: #exact caseSensitive: false forward: false input: 'foobar foob' pattern: 'oo' start: 8 end: 10 score: sm * 2 + bConsec
]

{ #category : 'tests' }
FzfAlgorithmTest >> testFuzzyMatch [

	| sm gs ge bBound bNonWord bCamel bConsec mult bWhite bDelim |
	sm := FzfScheme scoreMatch.
	gs := FzfScheme scoreGapStart.
	ge := FzfScheme scoreGapExtension.
	bBound := FzfScheme bonusBoundary.
	bNonWord := FzfScheme bonusNonWord.
	bCamel := FzfScheme bonusCamel123.
	bConsec := FzfScheme bonusConsecutive.
	mult := FzfScheme bonusFirstCharMultiplier.
	bWhite := FzfScheme default bonusBoundaryWhite.
	bDelim := FzfScheme default bonusBoundaryDelimiter.

	#( #fuzzyV1 #fuzzyV2 ) do: [ :fn |
		#( true false ) do: [ :forward |
			self assertAlgo: fn caseSensitive: false forward: forward input: 'fooBarbaz1' pattern: 'oBZ' start: 2 end: 9 score: sm * 3 + bCamel + gs + (ge * 3).
			self assertAlgo: fn caseSensitive: false forward: forward input: 'foo bar baz' pattern: 'fbb' start: 0 end: 9 score: sm * 3 + (bWhite * mult) + (bWhite * 2) + (2 * gs) + (4 * ge).
			self assertAlgo: fn caseSensitive: false forward: forward input: '/AutomatorDocument.icns' pattern: 'rdoc' start: 9 end: 13 score: sm * 4 + bCamel + (bConsec * 2).
			self assertAlgo: fn caseSensitive: false forward: forward input: '/man1/zshcompctl.1' pattern: 'zshc' start: 6 end: 10 score: sm * 4 + (bDelim * mult) + (bDelim * 3).
			self assertAlgo: fn caseSensitive: false forward: forward input: '/.oh-my-zsh/cache' pattern: 'zshc' start: 8 end: 13 score: sm * 4 + (bBound * mult) + (bBound * 2) + gs + bDelim.
			self assertAlgo: fn caseSensitive: false forward: forward input: '.vimrc' pattern: '.vimrc' start: 0 end: 6 score: sm * 6 + (bWhite * (mult + 5)).
			self assertAlgo: fn caseSensitive: false forward: forward input: '/.vimrc' pattern: '.vimrc' start: 1 end: 7 score: sm * 6 + (bDelim * (mult + 5)).
			self assertAlgo: fn caseSensitive: false forward: forward input: 'a.vimrc' pattern: '.vimrc' start: 1 end: 7 score: sm * 6 + (bBound * (mult + 5)).
			self assertAlgo: fn caseSensitive: false forward: forward input: 'ab0123 456' pattern: '12356' start: 3 end: 10 score: sm * 5 + (bConsec * 3) + gs + ge.
			self assertAlgo: fn caseSensitive: false forward: forward input: 'abc123 456' pattern: '12356' start: 3 end: 10 score: sm * 5 + (bCamel * mult) + (bCamel * 2) + bConsec + gs + ge.
			self assertAlgo: fn caseSensitive: false forward: forward input: 'foo/bar/baz' pattern: 'fbb' start: 0 end: 9 score: sm * 3 + (bWhite * mult) + (bDelim * 2) + (2 * gs) + (4 * ge).
			self assertAlgo: fn caseSensitive: false forward: forward input: 'fooBarBaz' pattern: 'fbb' start: 0 end: 7 score: sm * 3 + (bWhite * mult) + (bCamel * 2) + (2 * gs) + (2 * ge).
			self assertAlgo: fn caseSensitive: false forward: forward input: 'foo barbaz' pattern: 'fbb' start: 0 end: 8 score: sm * 3 + (bWhite * mult) + bWhite + (gs * 2) + (ge * 3).
			self assertAlgo: fn caseSensitive: false forward: forward input: 'fooBar Baz' pattern: 'foob' start: 0 end: 4 score: sm * 4 + (bWhite * mult) + (bWhite * 3).
			self assertAlgo: fn caseSensitive: false forward: forward input: 'xFoo-Bar Baz' pattern: 'foo-b' start: 1 end: 6 score: sm * 5 + (bCamel * mult) + (bCamel * 2) + bNonWord + bBound.

			self assertAlgo: fn caseSensitive: true forward: forward input: 'fooBarbaz' pattern: 'oBz' start: 2 end: 9 score: sm * 3 + bCamel + gs + (ge * 3).
			self assertAlgo: fn caseSensitive: true forward: forward input: 'Foo/Bar/Baz' pattern: 'FBB' start: 0 end: 9 score: sm * 3 + (bWhite * mult) + (bDelim * 2) + (gs * 2) + (ge * 4).
			self assertAlgo: fn caseSensitive: true forward: forward input: 'FooBarBaz' pattern: 'FBB' start: 0 end: 7 score: sm * 3 + (bWhite * mult) + (bCamel * 2) + (gs * 2) + (ge * 2).
			self assertAlgo: fn caseSensitive: true forward: forward input: 'FooBar Baz' pattern: 'FooB' start: 0 end: 4 score: sm * 4 + (bWhite * mult) + (bWhite * 2) + (bCamel max: bWhite).
			self assertAlgo: fn caseSensitive: true forward: forward input: 'foo-bar' pattern: 'o-ba' start: 2 end: 6 score: sm * 4 + (bBound * 3).

			self assertAlgo: fn caseSensitive: true forward: forward input: 'fooBarbaz' pattern: 'oBZ' start: -1 end: -1 score: 0.
			self assertAlgo: fn caseSensitive: true forward: forward input: 'Foo Bar Baz' pattern: 'fbb' start: -1 end: -1 score: 0.
			self assertAlgo: fn caseSensitive: true forward: forward input: 'fooBarbaz' pattern: 'fooBarbazz' start: -1 end: -1 score: 0 ] ]
]

{ #category : 'tests' }
FzfAlgorithmTest >> testFuzzyMatchBackward [

	| sm gs ge bWhite mult |
	sm := FzfScheme scoreMatch.
	gs := FzfScheme scoreGapStart.
	ge := FzfScheme scoreGapExtension.
	bWhite := FzfScheme default bonusBoundaryWhite.
	mult := FzfScheme bonusFirstCharMultiplier.

	self assertAlgo: #fuzzyV1 caseSensitive: false forward: true input: 'foobar fb' pattern: 'fb' start: 0 end: 4 score: sm * 2 + (bWhite * mult) + gs + ge.
	self assertAlgo: #fuzzyV1 caseSensitive: false forward: false input: 'foobar fb' pattern: 'fb' start: 7 end: 9 score: sm * 2 + (bWhite * mult) + bWhite
]

{ #category : 'tests' }
FzfAlgorithmTest >> testFuzzyMatchV2FindsOptimalAlignmentOverV1 [

	| r1 r2 |
	r1 := algo fuzzyMatchV1: 'a_____b__c__abc' pattern: 'abc' caseSensitive: false normalize: false forward: true withPositions: true slab: nil.
	r2 := algo fuzzyMatchV2: 'a_____b__c__abc' pattern: 'abc' caseSensitive: false normalize: false forward: true withPositions: true slab: nil.
	self assert: r2 score > r1 score.
	self assert: r2 positions equals: #( 13 14 15 )
]

{ #category : 'tests' }
FzfAlgorithmTest >> testFuzzyMatchV2SingleAndTwoFastPathEquivalence [

	| words exts corpus seed next pats slab |
	words := #( 'src' 'main' 'core' 'config' 'parser' 'render' 'server' 'client' 'index' 'handler' 'util' 'list' 'cache' 'reader' ).
	exts := #( '.go' '.st' '.py' '.md' '.c' '.txt' ).
	corpus := OrderedCollection new.
	seed := 12345.
	next := [ :n |
	        seed := seed * 1664525 + 1013904223 bitAnd: 16rFFFFFFFF.
	        ((seed bitShift: -8) \\ n) + 1 ].
	1 to: 250 do: [ :idx |
		| depth s |
		depth := 1 + (next value: 4).
		s := String streamContents: [ :st |
			     1 to: depth do: [ :d |
				     d > 1 ifTrue: [ st nextPut: $/ ].
				     st nextPutAll: (words at: (next value: words size)).
				     (next value: 5) = 1 ifTrue: [
					     st
						     nextPut: $_;
						     nextPutAll: (words at: (next value: words size)) ] ].
			     st nextPutAll: (exts at: (next value: exts size)) ].
		corpus add: s ].
	#( '' 'a' 'ab' 'aa' 'aXb' 'a/b' '//' '..' 'abcabc' 'AaBb' 'x.y.z' 'a_b_c' 'CoreCore' '  co' )
		do: [ :s | corpus add: s ].

	pats := #( 'c' 'a' '/' 'C' 'co' 'ab' 'aa' '//' '..' 'sr' 'a/' '_c' 'oo' 'Ab' 'z.' 'b.' 're' 'er' 'Co' ).
	slab := FzfSlab default.

	#( false true ) do: [ :cs |
		#( true false ) do: [ :fwd |
			#( false true ) do: [ :wp |
				pats do: [ :p |
					| pat |
					pat := cs ifTrue: [ p ] ifFalse: [ p asLowercase ].
					corpus do: [ :item |
						| rg rt |
						algo
							disableSingle: true;
							disableTwo: true.
						rg := algo fuzzyMatchV2: item pattern: pat caseSensitive: cs normalize: false forward: fwd withPositions: wp slab: slab.
						algo
							disableSingle: false;
							disableTwo: false.
						rt := algo fuzzyMatchV2: item pattern: pat caseSensitive: cs normalize: false forward: fwd withPositions: wp slab: slab.
						self assert: rt equals: rg ] ] ] ] ]
]

{ #category : 'tests' }
FzfAlgorithmTest >> testLatin1ByteStringWithoutNormalize [
	"Regression test: Pharo ByteStrings can hold Latin-1 bytes 128..255 (e.g. cafe with acute e, uppercase E-acute).
	 1-char and 2-char fast paths must not index 128-element asciiCharClasses out of bounds when normalize is false."

	| cafe eAcute r1 r2 r3 |
	cafe := 'caf' , (Character codePoint: 16r00E9) asString.
	eAcute := (Character codePoint: 16r00C9) asString , 'cole'.
	r1 := algo fuzzyMatchV2: cafe pattern: 'c' caseSensitive: false normalize: false forward: true withPositions: true slab: nil.
	self assert: r1 isMatch.
	self assert: r1 positions equals: #( 1 ).

	r2 := algo fuzzyMatchV2: cafe pattern: 'af' caseSensitive: false normalize: false forward: true withPositions: true slab: nil.
	self assert: r2 isMatch.
	self assert: r2 positions equals: #( 2 3 ).

	r3 := algo fuzzyMatchV2: eAcute pattern: (Character codePoint: 16r00E9) asString caseSensitive: false normalize: false forward: true withPositions: true slab: nil.
	self assert: r3 isMatch.
	self assert: r3 positions equals: #( 1 )
]

{ #category : 'tests' }
FzfAlgorithmTest >> testLongString [

	| str sm bConsec |
	sm := FzfScheme scoreMatch.
	bConsec := FzfScheme bonusConsecutive.
	str := String new: 131070 withAll: $x.
	str at: 65536 put: $z.
	self
		assertAlgo: #fuzzyV2
		caseSensitive: true
		forward: true
		input: str
		pattern: 'zx'
		start: 65535
		end: 65537
		score: sm * 2 + bConsec
]

{ #category : 'tests' }
FzfAlgorithmTest >> testLongStringWithNormalize [

	| prefix str |
	prefix := String new: 30000 withAll: $x.
	str := prefix , ' Min' , (Character codePoint: 16r00ED) asString , 'mal example'.
	self
		assertAlgo: #fuzzyV1
		caseSensitive: false
		normalize: true
		forward: false
		input: str
		pattern: 'minim'
		start: 30001
		end: 30006
		score: 140
]

{ #category : 'tests' }
FzfAlgorithmTest >> testNormalize [

	| s1 s2 |
	s1 := 'S' , (Character codePoint: 16r00F3) asString , ' Dan' , (Character codePoint: 16r00E7) asString , 'o Samba'.
	s2 := 'Dan' , (Character codePoint: 16r00E7) asString , 'o'.
	#( #fuzzyV1 #fuzzyV2 #prefix #exact ) do: [ :fn |
		self assertAlgo: fn caseSensitive: false normalize: true forward: true input: s1 pattern: 'So' start: 0 end: 2 score: 62 ].
	#( #fuzzyV1 #fuzzyV2 ) do: [ :fn |
		self assertAlgo: fn caseSensitive: false normalize: true forward: true input: s1 pattern: 'sodc' start: 0 end: 7 score: 97 ].
	#( #fuzzyV1 #fuzzyV2 #prefix #suffix #exact #equal ) do: [ :fn |
		self assertAlgo: fn caseSensitive: false normalize: true forward: true input: s2 pattern: 'danco' start: 0 end: 5 score: 140 ]
]

{ #category : 'tests' }
FzfAlgorithmTest >> testPrefixMatch [

	| score |
	score := FzfScheme scoreMatch * 3 + (FzfScheme default bonusBoundaryWhite * FzfScheme bonusFirstCharMultiplier) + (FzfScheme default bonusBoundaryWhite * 2).
	#( true false ) do: [ :dir |
		self assertAlgo: #prefix caseSensitive: true forward: dir input: 'fooBarbaz' pattern: 'Foo' start: -1 end: -1 score: 0.
		self assertAlgo: #prefix caseSensitive: false forward: dir input: 'fooBarBaz' pattern: 'baz' start: -1 end: -1 score: 0.
		self assertAlgo: #prefix caseSensitive: false forward: dir input: 'fooBarbaz' pattern: 'Foo' start: 0 end: 3 score: score.
		self assertAlgo: #prefix caseSensitive: false forward: dir input: 'foOBarBaZ' pattern: 'foo' start: 0 end: 3 score: score.
		self assertAlgo: #prefix caseSensitive: false forward: dir input: 'f-oBarbaz' pattern: 'f-o' start: 0 end: 3 score: score.
		self assertAlgo: #prefix caseSensitive: false forward: dir input: ' fooBar' pattern: 'foo' start: 1 end: 4 score: score.
		self assertAlgo: #prefix caseSensitive: false forward: dir input: ' fooBar' pattern: ' fo' start: 0 end: 3 score: score.
		self assertAlgo: #prefix caseSensitive: false forward: dir input: '     fo' pattern: 'foo' start: -1 end: -1 score: 0 ]
]

{ #category : 'tests' }
FzfAlgorithmTest >> testResultPositionsWithReusedSlab [
	"Port of TestResultPositionsWithReusedSlab in algo_test.go:
	 backtrace positions must not depend on stale data left in a reused slab."

	| freshRes slab reusedRes |
	freshRes := algo
		            fuzzyMatchV2: 'core_color/view/server.txt'
		            pattern: 'co/'
		            caseSensitive: false
		            normalize: false
		            forward: true
		            withPositions: true
		            slab: FzfSlab default.
	slab := FzfSlab default.
	algo
		fuzzyMatchV2: 'completion/keybinding/client/handler/writer_index.txt'
		pattern: 'co/'
		caseSensitive: false
		normalize: false
		forward: true
		withPositions: true
		slab: slab.
	reusedRes := algo
		             fuzzyMatchV2: 'core_color/view/server.txt'
		             pattern: 'co/'
		             caseSensitive: false
		             normalize: false
		             forward: true
		             withPositions: true
		             slab: slab.
	self assert: reusedRes positions equals: freshRes positions.
	self assert: reusedRes score equals: freshRes score
]

{ #category : 'tests' }
FzfAlgorithmTest >> testSchemesPathAndHistory [

	| pathAlgo histAlgo rPath rDef rHist |
	pathAlgo := FzfAlgorithm path.
	histAlgo := FzfAlgorithm history.
	rDef := algo fuzzyMatchV2: 'foo/bar' pattern: 'bar' caseSensitive: false normalize: false forward: true withPositions: false slab: nil.
	rPath := pathAlgo fuzzyMatchV2: 'foo/bar' pattern: 'bar' caseSensitive: false normalize: false forward: true withPositions: false slab: nil.
	rHist := histAlgo fuzzyMatchV2: 'foo/bar' pattern: 'bar' caseSensitive: false normalize: false forward: true withPositions: false slab: nil.
	"In path & default schemes '/' gets bonusBoundaryDelimiter=9; in history it gets bonusBoundary=8"
	self assert: rDef score equals: rPath score.
	self assert: rPath score > rHist score
]

{ #category : 'tests' }
FzfAlgorithmTest >> testSuffixMatch [

	| sm bCamel bConsec mult bWhite |
	sm := FzfScheme scoreMatch.
	bCamel := FzfScheme bonusCamel123.
	bConsec := FzfScheme bonusConsecutive.
	mult := FzfScheme bonusFirstCharMultiplier.
	bWhite := FzfScheme default bonusBoundaryWhite.

	#( true false ) do: [ :dir |
		self assertAlgo: #suffix caseSensitive: true forward: dir input: 'fooBarbaz' pattern: 'Baz' start: -1 end: -1 score: 0.
		self assertAlgo: #suffix caseSensitive: false forward: dir input: 'fooBarbaz' pattern: 'Foo' start: -1 end: -1 score: 0.
		self assertAlgo: #suffix caseSensitive: false forward: dir input: 'fooBarbaz' pattern: 'baz' start: 6 end: 9 score: sm * 3 + (bConsec * 2).
		self assertAlgo: #suffix caseSensitive: false forward: dir input: 'fooBarBaZ' pattern: 'baz' start: 6 end: 9 score: (sm + bCamel) * 3 + (bCamel * (mult - 1)).
		self assertAlgo: #suffix caseSensitive: false forward: dir input: 'fooBarbaz ' pattern: 'baz' start: 6 end: 9 score: sm * 3 + (bConsec * 2).
		self assertAlgo: #suffix caseSensitive: false forward: dir input: 'fooBarbaz ' pattern: 'baz ' start: 6 end: 10 score: sm * 4 + (bConsec * 2) + bWhite ]
]
