"
I implement `junegunn/fzf`'s exact string-matching algorithms in vanilla Smalltalk, ported faithfully from `src/algo/algo.go`:

- `FuzzyMatchV2`: modified Smith-Waterman dynamic programming finding the globally optimal match score with word-boundary, camelCase, delimiter, consecutive-chunk, and first-character bonuses, using reusable `FzfSlab` buffers and specialized 1-char / 2-char ASCII fast paths (falling back to `FuzzyMatchV1` when `N * M` exceeds slab capacity or `M > 1000`);
- `FuzzyMatchV1`: linear-time forward/backward greedy fuzzy match with V2-equivalent scoring;
- `ExactMatchNaive` & `ExactMatchBoundary`: exact substring and word-boundary substring matches with best-bonus selection;
- `PrefixMatch`, `SuffixMatch`, and `EqualMatch`: anchored matches with leading/trailing whitespace handling.

All matchers assume (matching `junegunn/fzf`):
1. `pattern` is already lowercased when `caseSensitive` is `false`;
2. `pattern` is already normalized when `normalize` is `true`.
"
Class {
	#name : 'FzfAlgorithm',
	#superclass : 'Object',
	#instVars : [
		'scheme',
		'disableSingle',
		'disableTwo',
		'boundStart',
		'boundEnd'
	],
	#classVars : [
		'AsciiMapsCI',
		'AsciiMapsCINorm',
		'AsciiMapsCS',
		'AsciiMapsCSNorm'
	],
	#category : 'Fzf-Core',
	#package : 'Fzf-Core'
}

{ #category : 'instance creation' }
FzfAlgorithm class >> buildAsciiMapsCaseSensitive: cs normalize: norm [
	"Build 128 cached 256-byte lookup maps for ByteString>>findFirstInString:inSet:startingAt: (VM primitive 245).
	 When norm is true, bytes 128..255 are also marked so any Latin-1 byte triggers safe fallback to Phase 2 in zero extra passes."

	| maps |
	maps := Array new: 128.
	0 to: 127 do: [ :b |
		| map |
		map := ByteArray new: 256.
		map at: b + 1 put: 1.
		(cs not and: [ b >= 97 and: [ b <= 122 ] ]) ifTrue: [
			map at: b - 32 + 1 put: 1 ].
		norm ifTrue: [
			129 to: 256 do: [ :k | map at: k put: 1 ] ].
		maps at: b + 1 put: map ].
	^ maps
]

{ #category : 'initialization' }
FzfAlgorithm class >> initialize [

	AsciiMapsCS := nil.
	AsciiMapsCI := nil.
	AsciiMapsCSNorm := nil.
	AsciiMapsCINorm := nil
]

{ #category : 'private' }
FzfAlgorithm class >> mapsForCaseSensitive: cs normalize: norm [

	cs
		ifTrue: [
			^ norm
				  ifTrue: [ AsciiMapsCSNorm ifNil: [ AsciiMapsCSNorm := self buildAsciiMapsCaseSensitive: true normalize: true ] ]
				  ifFalse: [ AsciiMapsCS ifNil: [ AsciiMapsCS := self buildAsciiMapsCaseSensitive: true normalize: false ] ] ]
		ifFalse: [
			^ norm
				  ifTrue: [ AsciiMapsCINorm ifNil: [ AsciiMapsCINorm := self buildAsciiMapsCaseSensitive: false normalize: true ] ]
				  ifFalse: [ AsciiMapsCI ifNil: [ AsciiMapsCI := self buildAsciiMapsCaseSensitive: false normalize: false ] ] ]
]

{ #category : 'instance creation' }
FzfAlgorithm class >> default [

	^ self scheme: FzfScheme default
]

{ #category : 'instance creation' }
FzfAlgorithm class >> history [

	^ self scheme: FzfScheme history
]

{ #category : 'instance creation' }
FzfAlgorithm class >> path [

	^ self scheme: FzfScheme path
]

{ #category : 'instance creation' }
FzfAlgorithm class >> scheme: aFzfScheme [

	^ self new
		  scheme: aFzfScheme;
		  yourself
]

{ #category : 'private' }
FzfAlgorithm >> asciiFuzzyBoundsFor: input pattern: pattern caseSensitive: caseSensitive normalize: normalize [
	"Phase 1 ASCII prefilter using VM primitive ByteString>>findFirstInString:inSet:startingAt:.
	 Stores 1-based inclusive bounds in boundStart..boundEnd and answers true if a match is possible,
	 or false if no match is possible. Falls back to 1..len (and answers true) on non-ASCII / Latin-1."

	<llvmAot>
	<llvmAotType: #input as: #ByteString>
	<llvmAotType: #pattern as: #ByteString>
	<llvmAotUnroll: 4>
	| len m firstIdx idx lastIdx b upperB maps |
	len := input size.
	m := pattern size.
	boundStart := 1.
	boundEnd := len.
	(input isByteString and: [ pattern isByteString ]) ifFalse: [ ^ true ].
	1 to: m do: [ :i |
		(pattern byteAt: i) >= 128 ifTrue: [
			(FzfNormalizer isPureAscii: input) ifTrue: [ ^ false ].
			^ true ] ].

	maps := self class mapsForCaseSensitive: caseSensitive normalize: normalize.
	firstIdx := 1.
	idx := 1.
	lastIdx := 1.
	b := 0.
	1 to: m do: [ :pidx |
		| map |
		b := pattern byteAt: pidx.
		map := maps at: b + 1.
		idx := ByteString findFirstInString: input inSet: map startingAt: idx.
		idx = 0 ifTrue: [ ^ false ].
		(normalize and: [ (input byteAt: idx) >= 128 ]) ifTrue: [
			boundStart := 1.
			boundEnd := len.
			^ true ].
		(pidx = 1 and: [ idx > 1 ]) ifTrue: [ firstIdx := idx - 1 ].
		lastIdx := idx.
		idx := idx + 1 ].

	lastIdx < len ifTrue: [
		upperB := (caseSensitive not and: [ b >= 97 and: [ b <= 122 ] ])
			          ifTrue: [ b - 32 ]
			          ifFalse: [ -1 ].
		len to: lastIdx + 1 by: -1 do: [ :k |
			| kb |
			kb := input byteAt: k.
			(normalize and: [ kb >= 128 ]) ifTrue: [
				boundStart := 1.
				boundEnd := len.
				^ true ].
			(kb = b or: [ kb = upperB ]) ifTrue: [
				boundStart := firstIdx.
				boundEnd := k.
				^ true ] ] ].
	boundStart := firstIdx.
	boundEnd := lastIdx.
	^ true
]

{ #category : 'scoring' }
FzfAlgorithm >> calculateScore: text pattern: pattern start: sidx end: eidx caseSensitive: caseSensitive normalize: normalize withPositions: withPos [
	"Compute V2-equivalent score for a matched slice [sidx..eidx] (1-based inclusive). Answers { score. positionsOrNil }."

	<llvmInlineSelf: #( lowercaseCodePoint: ) mode: #unchecked>
	<llvmAot>
	<llvmAotType: #text as: #ByteString>
	<llvmAotType: #pattern as: #ByteString>
	<llvmAotType: #sidx as: #SmallInteger>
	<llvmAotType: #eidx as: #SmallInteger>
	<llvmAotUnroll: 4>
	| pidx score inGap consecutive firstBonus pos prevClass bonusMatrix |
	pidx := 1.
	score := 0.
	inGap := false.
	consecutive := 0.
	firstBonus := 0.
	pos := withPos ifTrue: [ Array new: pattern size ] ifFalse: [ nil ].
	bonusMatrix := scheme bonusMatrix.

	prevClass := sidx > 1
		             ifTrue: [ scheme charClassOfCodePoint: (text at: sidx - 1) codePoint ]
		             ifFalse: [ scheme initialCharClass ].

	sidx to: eidx do: [ :idx |
		| cp class pcp |
		cp := (text at: idx) codePoint.
		class := scheme charClassOfCodePoint: cp.
		caseSensitive ifFalse: [ cp := self lowercaseCodePoint: cp ].
		normalize ifTrue: [ cp := FzfNormalizer normalizeCodePoint: cp ].
		pcp := (pattern at: pidx) codePoint.
		cp = pcp
			ifTrue: [
				| bonus |
				withPos ifTrue: [ pos at: pidx put: idx ].
				score := score + 16.
				bonus := bonusMatrix at: (prevClass - 1) * 7 + class.
				consecutive = 0
					ifTrue: [ firstBonus := bonus ]
					ifFalse: [
						(bonus >= 8 and: [ bonus > firstBonus ]) ifTrue: [
							firstBonus := bonus ].
						bonus := (bonus max: firstBonus) max: 4 ].
				pidx = 1
					ifTrue: [ score := score + (bonus * 2) ]
					ifFalse: [ score := score + bonus ].
				inGap := false.
				consecutive := consecutive + 1.
				pidx := pidx + 1 ]
			ifFalse: [
				score := score + (inGap ifTrue: [ -1 ] ifFalse: [ -3 ]).
				inGap := true.
				consecutive := 0.
				firstBonus := 0 ].
		prevClass := class ].

	^ { score. pos }
]

{ #category : 'accessing' }
FzfAlgorithm >> disableSingle [

	^ disableSingle
]

{ #category : 'accessing' }
FzfAlgorithm >> disableSingle: aBoolean [

	disableSingle := aBoolean
]

{ #category : 'accessing' }
FzfAlgorithm >> disableTwo [

	^ disableTwo
]

{ #category : 'accessing' }
FzfAlgorithm >> disableTwo: aBoolean [

	disableTwo := aBoolean
]

{ #category : 'matching' }
FzfAlgorithm >> equalMatch: text pattern: pattern caseSensitive: caseSensitive normalize: normalize forward: forward withPositions: withPos slab: slab [
	"Anchored full-string exact match (stripping leading/trailing whitespace unless pattern starts/ends with whitespace)."

	| m len trimmedStart trimmedEnd score whiteBonus |
	m := pattern size.
	m = 0 ifTrue: [ ^ FzfMatchResult noMatch ].
	len := text size.

	trimmedStart := (self isWhitespaceCodePoint: (pattern at: 1) codePoint)
		                ifTrue: [ 0 ]
		                ifFalse: [ self leadingWhitespacesOf: text ].
	trimmedEnd := (self isWhitespaceCodePoint: (pattern at: m) codePoint)
		              ifTrue: [ 0 ]
		              ifFalse: [ self trailingWhitespacesOf: text ].

	len - trimmedStart - trimmedEnd = m ifFalse: [ ^ FzfMatchResult noMatch ].

	1 to: m do: [ :i |
		| cp pcp |
		cp := (text at: trimmedStart + i) codePoint.
		pcp := (pattern at: i) codePoint.
		caseSensitive ifFalse: [ cp := self lowercaseCodePoint: cp ].
		normalize ifTrue: [
			cp := FzfNormalizer normalizeCodePoint: cp.
			pcp := FzfNormalizer normalizeCodePoint: pcp ].
		cp = pcp ifFalse: [ ^ FzfMatchResult noMatch ] ].

	whiteBonus := scheme bonusBoundaryWhite.
	score := (FzfScheme scoreMatch + whiteBonus) * m + ((FzfScheme bonusFirstCharMultiplier - 1) * whiteBonus).
	^ FzfMatchResult start: trimmedStart + 1 end: trimmedStart + m score: score
]

{ #category : 'matching' }
FzfAlgorithm >> exactMatchBoundary: text pattern: pattern caseSensitive: caseSensitive normalize: normalize forward: forward withPositions: withPos slab: slab [

	^ self
		  exactMatchNaive: text
		  pattern: pattern
		  caseSensitive: caseSensitive
		  normalize: normalize
		  forward: forward
		  boundaryCheck: true
		  withPositions: withPos
		  slab: slab
]

{ #category : 'matching' }
FzfAlgorithm >> exactMatchNaive: text pattern: pattern caseSensitive: caseSensitive normalize: normalize forward: forward boundaryCheck: boundaryCheck withPositions: withPos slab: slab [

	| m len pidx bestPos bonus bbonus bestBonus index bonusBoundary cDelim whiteBonus |
	m := pattern size.
	m = 0 ifTrue: [ ^ FzfMatchResult emptyAtZeroBased: 0 withPositions: false ].
	len := text size.
	len < m ifTrue: [ ^ FzfMatchResult noMatch ].
	(self
		 asciiFuzzyBoundsFor: text
		 pattern: pattern
		 caseSensitive: caseSensitive
		 normalize: normalize) ifFalse: [ ^ FzfMatchResult noMatch ].

	bonusBoundary := FzfScheme bonusBoundary.
	cDelim := FzfScheme charDelimiter.
	whiteBonus := scheme bonusBoundaryWhite.

	pidx := 0.
	bestPos := -1.
	bonus := 0.
	bbonus := 0.
	bestBonus := -1.
	index := 0.

	[ index < len ] whileTrue: [
		| index1 cp pidx0 pcp ok |
		index1 := (self indexAtZeroBased: index max: len forward: forward) + 1.
		cp := (text at: index1) codePoint.
		caseSensitive ifFalse: [ cp := self lowercaseCodePoint: cp ].
		normalize ifTrue: [ cp := FzfNormalizer normalizeCodePoint: cp ].
		pidx0 := self indexAtZeroBased: pidx max: m forward: forward.
		pcp := (pattern at: pidx0 + 1) codePoint.
		ok := pcp = cp.
		ok ifTrue: [
			pidx0 = 0 ifTrue: [ bonus := scheme bonusAt: index1 in: text ].
			boundaryCheck ifTrue: [
				(forward and: [ pidx0 = 0 ])
					ifTrue: [ bbonus := bonus ]
					ifFalse: [
						(forward not and: [ pidx0 = (m - 1) ]) ifTrue: [
							bbonus := index1 < len
								          ifTrue: [ scheme bonusAt: index1 + 1 in: text ]
								          ifFalse: [ whiteBonus ] ] ].
				ok := bbonus >= bonusBoundary.
				(ok and: [ pidx0 = 0 ]) ifTrue: [
					ok := index1 = 1 or: [
						      (scheme charClassOfCodePoint: (text at: index1 - 1) codePoint) <= cDelim ] ].
				(ok and: [ pidx0 = (m - 1) ]) ifTrue: [
					ok := index1 = len or: [
						      (scheme charClassOfCodePoint: (text at: index1 + 1) codePoint) <= cDelim ] ] ] ].
		ok
			ifTrue: [
				pidx := pidx + 1.
				pidx = m ifTrue: [
					bonus > bestBonus ifTrue: [
						bestPos := index.
						bestBonus := bonus ].
					bonus >= bonusBoundary ifTrue: [ index := len ] ifFalse: [
						index := index - (pidx - 1).
						pidx := 0.
						bonus := 0 ] ] ]
			ifFalse: [
				index := index - pidx.
				pidx := 0.
				bonus := 0 ].
		index := index + 1 ].

	bestPos >= 0 ifTrue: [
		| sidx eidx score |
		forward
			ifTrue: [
				sidx := bestPos - m + 2.
				eidx := bestPos + 1 ]
			ifFalse: [
				sidx := len - bestPos.
				eidx := len - (bestPos - m + 1) ].
		boundaryCheck
			ifTrue: [
				| deduct |
				score := bestBonus.
				deduct := bestBonus - bonusBoundary + 1.
				(sidx > 1 and: [ (text at: sidx - 1) = $_ ]) ifTrue: [
					score := score - (deduct + 1).
					deduct := 1 ].
				(eidx < len and: [ (text at: eidx + 1) = $_ ]) ifTrue: [
					score := score - deduct ].
				score := score + (FzfScheme scoreMatch * m) + (whiteBonus * (m + 1)) ]
			ifFalse: [
				score := (self
					          calculateScore: text
					          pattern: pattern
					          start: sidx
					          end: eidx
					          caseSensitive: caseSensitive
					          normalize: normalize
					          withPositions: false) first ].
		^ FzfMatchResult start: sidx end: eidx score: score ].
	^ FzfMatchResult noMatch
]

{ #category : 'matching' }
FzfAlgorithm >> exactMatchNaive: text pattern: pattern caseSensitive: caseSensitive normalize: normalize forward: forward withPositions: withPos slab: slab [

	^ self
		  exactMatchNaive: text
		  pattern: pattern
		  caseSensitive: caseSensitive
		  normalize: normalize
		  forward: forward
		  boundaryCheck: false
		  withPositions: withPos
		  slab: slab
]

{ #category : 'matching' }
FzfAlgorithm >> fuzzyMatchV1: text pattern: pattern caseSensitive: caseSensitive normalize: normalize forward: forward withPositions: withPos slab: slab [
	"O(N) forward/backward greedy fuzzy match with V2-equivalent scoring."

	| m len pidx sidx eidx scored |
	m := pattern size.
	m = 0 ifTrue: [ ^ FzfMatchResult emptyAtZeroBased: 0 withPositions: false ].
	len := text size.
	m > len ifTrue: [ ^ FzfMatchResult noMatch ].
	(self
		 asciiFuzzyBoundsFor: text
		 pattern: pattern
		 caseSensitive: caseSensitive
		 normalize: normalize) ifFalse: [ ^ FzfMatchResult noMatch ].

	pidx := 0.
	sidx := -1.
	eidx := -1.
	0 to: len - 1 do: [ :index |
		| tidx cp pcp |
		tidx := (self indexAtZeroBased: index max: len forward: forward) + 1.
		cp := (text at: tidx) codePoint.
		caseSensitive ifFalse: [ cp := self lowercaseCodePoint: cp ].
		normalize ifTrue: [ cp := FzfNormalizer normalizeCodePoint: cp ].
		pcp := (pattern at: (self indexAtZeroBased: pidx max: m forward: forward) + 1) codePoint.
		cp = pcp ifTrue: [
			sidx < 0 ifTrue: [ sidx := index ].
			pidx := pidx + 1.
			pidx = m ifTrue: [
				eidx := index + 1.
				"Break out via helper below"
				scored := self
					          fuzzyMatchV1Finish: text
					          pattern: pattern
					          sidx: sidx
					          eidx: eidx
					          caseSensitive: caseSensitive
					          normalize: normalize
					          forward: forward
					          withPositions: withPos.
				^ scored ] ] ].
	^ FzfMatchResult noMatch
]

{ #category : 'private' }
FzfAlgorithm >> fuzzyMatchV1Finish: text pattern: pattern sidx: initialSidx eidx: initialEidx caseSensitive: caseSensitive normalize: normalize forward: forward withPositions: withPos [

	| len m pidx sidx eidx start1 end1 scored |
	len := text size.
	m := pattern size.
	pidx := m - 1.
	sidx := initialSidx.
	eidx := initialEidx.

	eidx - 1 to: sidx by: -1 do: [ :index |
		| tidx cp pcp |
		tidx := (self indexAtZeroBased: index max: len forward: forward) + 1.
		cp := (text at: tidx) codePoint.
		caseSensitive ifFalse: [ cp := self lowercaseCodePoint: cp ].
		normalize ifTrue: [ cp := FzfNormalizer normalizeCodePoint: cp ].
		pcp := (pattern at: (self indexAtZeroBased: pidx max: m forward: forward) + 1) codePoint.
		cp = pcp ifTrue: [
			pidx := pidx - 1.
			pidx < 0 ifTrue: [
				sidx := index.
				forward
					ifTrue: [
						start1 := sidx + 1.
						end1 := eidx ]
					ifFalse: [
						start1 := len - eidx + 1.
						end1 := len - sidx ].
				scored := self
					          calculateScore: text
					          pattern: pattern
					          start: start1
					          end: end1
					          caseSensitive: caseSensitive
					          normalize: normalize
					          withPositions: withPos.
				^ FzfMatchResult
					  start: start1
					  end: end1
					  score: scored first
					  positions: scored second ] ] ].
	^ FzfMatchResult noMatch
]

{ #category : 'matching' }
FzfAlgorithm >> fuzzyMatchV2: text pattern: pattern caseSensitive: caseSensitive normalize: normalize forward: forward withPositions: withPos slab: aSlab [
	"Modified Smith-Waterman DP finding the globally optimal fuzzy match."

	<llvmAot>
	<llvmAotType: #text as: #ByteString>
	<llvmAotType: #pattern as: #ByteString>
	| m len slab firstIdx maxIdx |
	m := pattern size.
	m = 0 ifTrue: [ ^ FzfMatchResult emptyAtZeroBased: 0 withPositions: withPos ].
	len := text size.
	m > len ifTrue: [ ^ FzfMatchResult noMatch ].

	slab := aSlab ifNil: [ FzfSlab default ].
	((len * m > slab maxMatrixCells) or: [ m > 1000 ]) ifTrue: [
		^ self
			  fuzzyMatchV1: text
			  pattern: pattern
			  caseSensitive: caseSensitive
			  normalize: normalize
			  forward: forward
			  withPositions: withPos
			  slab: slab ].

	"Single-character pure-7-bit-ASCII fast path (guard against Latin-1 bytes 128..255)"
	(disableSingle not and: [
		 m = 1 and: [
			 text isByteString and: [
				 (pattern at: 1) codePoint < 128 and: [
					 FzfNormalizer isPureAscii: text ] ] ] ]) ifTrue: [
		^ self
			  fuzzyMatchV2Single: text
			  byte: (pattern byteAt: 1)
			  caseSensitive: caseSensitive
			  forward: forward
			  withPositions: withPos ].

	"Phase 1: VM-primitive ASCII prefilter"
	(self
		 asciiFuzzyBoundsFor: text
		 pattern: pattern
		 caseSensitive: caseSensitive
		 normalize: normalize) ifFalse: [ ^ FzfMatchResult noMatch ].
	firstIdx := boundStart.
	maxIdx := boundEnd.

	"Two-character pure-7-bit-ASCII fused fast path (guard against Latin-1 bytes 128..255)"
	(disableTwo not and: [
		 m = 2 and: [
			 text isByteString and: [
				 (pattern at: 1) codePoint < 128 and: [
					 (pattern at: 2) codePoint < 128 and: [
						 FzfNormalizer isPureAscii: text ] ] ] ] ]) ifTrue: [
		^ self
			  fuzzyMatchV2Two: text
			  byte0: (pattern byteAt: 1)
			  byte1: (pattern byteAt: 2)
			  firstIdx: firstIdx
			  maxIdx: maxIdx
			  caseSensitive: caseSensitive
			  forward: forward
			  withPositions: withPos
			  slab: slab ].

	^ self
		  fuzzyMatchV2Phase2: text
		  pattern: pattern
		  firstIdx: firstIdx
		  maxIdx: maxIdx
		  caseSensitive: caseSensitive
		  normalize: normalize
		  forward: forward
		  withPositions: withPos
		  slab: slab
]

{ #category : 'private' }
FzfAlgorithm >> fuzzyMatchV2BacktraceH: h c: c f: f m: m f0: f0 width: width lastIdx: lastIdx firstIdx: firstIdx maxScore: maxScore maxScorePos: maxScorePos [

	<llvmAot>
	<llvmBranchless>
	| pos posIdx i j preferMatch |
	pos := Array new: m.
	posIdx := m.
	i := m.
	j := maxScorePos.
	preferMatch := true.

	[ true ] whileTrue: [
		| rowBase s s1 s2 row |
		rowBase := (i - 1) * width - f0 + 1.
		s := h at: rowBase + j.
		s1 := (i > 1 and: [ j >= (f at: i) ])
			      ifTrue: [ h at: rowBase - width + j - 1 ]
			      ifFalse: [ 0 ].
		s2 := j > (f at: i)
			      ifTrue: [ h at: rowBase + j - 1 ]
			      ifFalse: [ 0 ].
		row := i.
		(s > s1 and: [ s > s2 or: [ s = s2 and: [ preferMatch ] ] ]) ifTrue: [
			pos at: posIdx put: firstIdx + j - 1.
			posIdx := posIdx - 1.
			i = 1 ifTrue: [
				^ FzfMatchResult
					  start: firstIdx + j - 1
					  end: firstIdx + maxScorePos - 1
					  score: maxScore
					  positions: pos ].
			i := i - 1 ].
		preferMatch := (c at: rowBase + j) > 1 or: [
			               row < m and: [
				               j < lastIdx and: [
					               j + 1 >= (f at: row + 1) and: [
						               (c at: rowBase + width + j + 1) > 0 ] ] ] ].
		j := j - 1 ]
]

{ #category : 'private' }
FzfAlgorithm >> fuzzyMatchV2MatrixAndBacktracePattern: pattern h0: h0 c0: c0 b: b f: f t: t firstIdx: firstIdx lastIdx: lastIdx forward: forward withPositions: withPos slab: slab [

	<llvmJit: #eager>
	<llvmAot>
	<llvmAotType: #pattern as: #ByteString>
	<llvmBranchless>
	| m f0 width h c maxScore maxScorePos |
	m := pattern size.
	f0 := f at: 1.
	width := lastIdx - f0 + 1.
	h := slab hForSize: width * m.
	c := slab cForSize: width * m.

	1 to: width do: [ :k |
		h at: k put: (h0 at: f0 + k - 1).
		c at: k put: (c0 at: f0 + k - 1) ].

	maxScore := 0.
	maxScorePos := f0.
	2 to: m do: [ :rowIdx |
		| fStart rowPChar rowBase prevRowBase rowInGap |
		fStart := f at: rowIdx.
		rowPChar := (pattern at: rowIdx) codePoint.
		rowBase := (rowIdx - 1) * width - f0 + 1.
		prevRowBase := (rowIdx - 2) * width - f0 + 1.
		rowInGap := false.
		h at: rowBase + fStart - 1 put: 0.

		fStart to: lastIdx do: [ :col |
			| s1 s2 consecutive left sc |
			left := h at: rowBase + col - 1.
			s2 := rowInGap ifTrue: [ left - 1 ] ifFalse: [ left - 3 ].
			s1 := 0.
			consecutive := 0.
			(t at: col) = rowPChar ifTrue: [
				| bVal |
				s1 := (h at: prevRowBase + col - 1) + 16.
				bVal := b at: col.
				consecutive := (c at: prevRowBase + col - 1) + 1.
				consecutive > 1 ifTrue: [
					| fb |
					fb := b at: col - consecutive + 1.
					(bVal >= 8 and: [ bVal > fb ])
						ifTrue: [ consecutive := 1 ]
						ifFalse: [ bVal := (bVal max: 4) max: fb ] ].
				s1 + bVal < s2
					ifTrue: [
						s1 := s1 + (b at: col).
						consecutive := 0 ]
					ifFalse: [ s1 := s1 + bVal ] ].
			c at: rowBase + col put: consecutive.
			rowInGap := s1 < s2.
			sc := (s1 max: s2) max: 0.
			(rowIdx = m and: [
				 (forward and: [ sc > maxScore ]) or: [ forward not and: [ sc >= maxScore ] ] ])
				ifTrue: [
					maxScore := sc.
					maxScorePos := col ].
			h at: rowBase + col put: sc ] ].

	withPos ifFalse: [
		^ FzfMatchResult
			  start: firstIdx + f0 - 1
			  end: firstIdx + maxScorePos - 1
			  score: maxScore
			  positions: nil ].

	"Phase 4: Backtrace to recover optimal matched positions in ascending 1-based order"
	^ self
		  fuzzyMatchV2BacktraceH: h
		  c: c
		  f: f
		  m: m
		  f0: f0
		  width: width
		  lastIdx: lastIdx
		  firstIdx: firstIdx
		  maxScore: maxScore
		  maxScorePos: maxScorePos
]

{ #category : 'private' }
FzfAlgorithm >> fuzzyMatchV2Phase2: text pattern: pattern firstIdx: firstIdx maxIdx: maxIdx caseSensitive: caseSensitive normalize: normalize forward: forward withPositions: withPos slab: slab [
	"Phase 2: Copy slice, compute char classes & bonuses, fill row 1 (H0, C0)."

	<llvmAot>
	<llvmAotType: #text as: #ByteString>
	<llvmAotType: #pattern as: #ByteString>
	<llvmBranchless>
	| m n h0 c0 b f t maxScore maxScorePos pidx lastIdx pchar0 pchar prevH0 prevClass inGap asciiClasses bonusMatrix |
	m := pattern size.
	n := maxIdx - firstIdx + 1.
	h0 := slab h0ForSize: n.
	c0 := slab c0ForSize: n.
	b := slab bForSize: n.
	f := slab fForSize: m.
	t := slab tForSize: n.

	asciiClasses := scheme asciiCharClasses.
	bonusMatrix := scheme bonusMatrix.

	maxScore := 0.
	maxScorePos := 1.
	pidx := 1.
	lastIdx := 1.
	pchar0 := (pattern at: 1) codePoint.
	pchar := pchar0.
	prevH0 := 0.
	prevClass := scheme initialCharClass.
	inGap := false.

	1 to: n do: [ :off |
		| cp class bonus |
		cp := (text at: firstIdx + off - 1) codePoint.
		cp <= 127
			ifTrue: [
				class := asciiClasses at: cp + 1.
				(caseSensitive not and: [ class = 5 ]) ifTrue: [ cp := cp + 32 ] ]
			ifFalse: [
				class := scheme charClassOfNonAsciiCodePoint: cp.
				(caseSensitive not and: [ class = 5 ]) ifTrue: [ cp := self lowercaseCodePoint: cp ].
				normalize ifTrue: [ cp := FzfNormalizer normalizeCodePoint: cp ] ].
		t at: off put: cp.
		bonus := bonusMatrix at: (prevClass - 1) * 7 + class.
		b at: off put: bonus.
		prevClass := class.

		cp = pchar ifTrue: [
			pidx <= m ifTrue: [
				f at: pidx put: off.
				pidx := pidx + 1.
				pchar := (pattern at: (pidx min: m)) codePoint ].
			lastIdx := off ].

		cp = pchar0
			ifTrue: [
				| sc |
				sc := 16 + (bonus * 2).
				h0 at: off put: sc.
				c0 at: off put: 1.
				(m = 1 and: [
					 (forward and: [ sc > maxScore ]) or: [ forward not and: [ sc >= maxScore ] ] ])
					ifTrue: [
						maxScore := sc.
						maxScorePos := off.
						(forward and: [ bonus >= 8 ]) ifTrue: [
							| matchPos |
							matchPos := firstIdx + maxScorePos - 1.
							^ FzfMatchResult
								  start: matchPos
								  end: matchPos
								  score: maxScore
								  positions: (withPos ifTrue: [ { matchPos } ] ifFalse: [ nil ]) ] ].
				inGap := false ]
			ifFalse: [
				h0 at: off put: ((inGap ifTrue: [ prevH0 - 1 ] ifFalse: [ prevH0 - 3 ]) max: 0).
				c0 at: off put: 0.
				inGap := true ].
		prevH0 := h0 at: off ].

	pidx <= m ifTrue: [ ^ FzfMatchResult noMatch ].

	m = 1 ifTrue: [
		| matchPos |
		matchPos := firstIdx + maxScorePos - 1.
		^ FzfMatchResult
			  start: matchPos
			  end: matchPos
			  score: maxScore
			  positions: (withPos ifTrue: [ { matchPos } ] ifFalse: [ nil ]) ].

	"Phase 3: Fill Smith-Waterman score matrix H and consecutive-run matrix C"
	^ self
		  fuzzyMatchV2MatrixAndBacktracePattern: pattern
		  h0: h0
		  c0: c0
		  b: b
		  f: f
		  t: t
		  firstIdx: firstIdx
		  lastIdx: lastIdx
		  forward: forward
		  withPositions: withPos
		  slab: slab
]

{ #category : 'private' }
FzfAlgorithm >> fuzzyMatchV2Single: text byte: b caseSensitive: caseSensitive forward: forward withPositions: withPos [

	<llvmAot>
	<llvmAotType: #text as: #ByteString>
	<llvmAotType: #b as: #SmallInteger>
	<llvmBranchless>
	| len idx maxScore maxScorePos asciiClasses bonusMatrix initClass scoreMatch bonusMult bonusBoundary |
	len := text size.
	idx := 1.
	maxScore := 0.
	maxScorePos := 0.
	asciiClasses := scheme asciiCharClasses.
	bonusMatrix := scheme bonusMatrix.
	initClass := scheme initialCharClass.
	scoreMatch := FzfScheme scoreMatch.
	bonusMult := FzfScheme bonusFirstCharMultiplier.
	bonusBoundary := FzfScheme bonusBoundary.

	[ idx <= len ] whileTrue: [
		idx := self
			       indexOfAsciiByte: b
			       inByteString: text
			       startingAt: idx
			       caseSensitive: caseSensitive.
		idx = 0 ifTrue: [ idx := len + 1 ] ifFalse: [
			| class prevClass bonus sc |
			class := asciiClasses at: (text byteAt: idx) + 1.
			prevClass := idx > 1
				             ifTrue: [ asciiClasses at: (text byteAt: idx - 1) + 1 ]
				             ifFalse: [ initClass ].
			bonus := bonusMatrix at: (prevClass - 1) * 7 + class.
			sc := scoreMatch + (bonus * bonusMult).
			((forward and: [ sc > maxScore ]) or: [ forward not and: [ sc >= maxScore ] ])
				ifTrue: [
					maxScore := sc.
					maxScorePos := idx.
					(forward and: [ bonus >= bonusBoundary ]) ifTrue: [ idx := len ] ].
			idx := idx + 1 ] ].

	maxScorePos = 0 ifTrue: [ ^ FzfMatchResult noMatch ].
	^ FzfMatchResult
		  start: maxScorePos
		  end: maxScorePos
		  score: maxScore
		  positions: (withPos ifTrue: [ { maxScorePos } ] ifFalse: [ nil ])
]

{ #category : 'private' }
FzfAlgorithm >> fuzzyMatchV2Two: text byte0: pchar0 byte1: pchar1 firstIdx: firstIdx maxIdx: maxIdx caseSensitive: caseSensitive forward: forward withPositions: withPos slab: slab [
	"Fused two-character pure-ASCII fast path mirroring fuzzyMatchV2Two in algo.go."

	<llvmAot>
	<llvmAotType: #text as: #ByteString>
	<llvmAotType: #pchar0 as: #SmallInteger>
	<llvmAotType: #pchar1 as: #SmallInteger>
	<llvmBranchless>
	<llvmJit: #eager>
	| n h0 c0 h1 c1 maxScore maxScorePos prevClass f0 f1 h0Prev c0Prev bPrev inGap0 h1Prev inGap1 asciiClasses bonusMatrix |
	n := maxIdx - firstIdx + 1.
	withPos ifTrue: [
		h0 := slab h0ForSize: n.
		c0 := slab c0ForSize: n.
		h1 := slab h1ForSize: n.
		c1 := slab c1ForSize: n ].

	maxScore := 0.
	maxScorePos := 1.
	prevClass := scheme initialCharClass.
	f0 := 0.
	f1 := 0.
	h0Prev := 0.
	c0Prev := 0.
	bPrev := 0.
	inGap0 := false.
	h1Prev := 0.
	inGap1 := false.

	asciiClasses := scheme asciiCharClasses.
	bonusMatrix := scheme bonusMatrix.

	1 to: n do: [ :off |
		| bByte class lb bonus h0Cur c0Cur |
		bByte := text byteAt: firstIdx + off - 1.
		class := asciiClasses at: bByte + 1.
		lb := (caseSensitive not and: [ bByte >= 65 and: [ bByte <= 90 ] ])
			      ifTrue: [ bByte + 32 ]
			      ifFalse: [ bByte ].
		bonus := bonusMatrix at: (prevClass - 1) * 7 + class.
		prevClass := class.

		f0 = 0
			ifTrue: [ lb = pchar0 ifTrue: [ f0 := off ] ]
			ifFalse: [ (lb = pchar1 and: [ f1 = 0 ]) ifTrue: [ f1 := off ] ].

		lb = pchar0
			ifTrue: [
				h0Cur := 16 + (bonus * 2).
				c0Cur := 1.
				inGap0 := false ]
			ifFalse: [
				h0Cur := (inGap0 ifTrue: [ h0Prev - 1 ] ifFalse: [ h0Prev - 3 ]) max: 0.
				c0Cur := 0.
				inGap0 := true ].
		withPos ifTrue: [
			h0 at: off put: h0Cur.
			c0 at: off put: c0Cur ].

		(f1 > 0 and: [ off >= f1 ]) ifTrue: [
			| s1 s2 consecutive hleft sc |
			hleft := off = f1 ifTrue: [ 0 ] ifFalse: [ h1Prev ].
			s2 := inGap1 ifTrue: [ hleft - 1 ] ifFalse: [ hleft - 3 ].
			s1 := 0.
			consecutive := 0.
			lb = pchar1 ifTrue: [
				| bb |
				s1 := h0Prev + 16.
				bb := bonus.
				consecutive := c0Prev + 1.
				consecutive > 1 ifTrue: [
					(bb >= 8 and: [ bb > bPrev ])
						ifTrue: [ consecutive := 1 ]
						ifFalse: [ bb := (bb max: 4) max: bPrev ] ].
				s1 + bb < s2
					ifTrue: [
						s1 := s1 + bonus.
						consecutive := 0 ]
					ifFalse: [ s1 := s1 + bb ] ].
			inGap1 := s1 < s2.
			sc := (s1 max: s2) max: 0.
			((forward and: [ sc > maxScore ]) or: [ forward not and: [ sc >= maxScore ] ])
				ifTrue: [
					maxScore := sc.
					maxScorePos := off ].
			h1Prev := sc.
			withPos ifTrue: [
				h1 at: off put: sc.
				c1 at: off put: consecutive ] ].

		h0Prev := h0Cur.
		c0Prev := c0Cur.
		bPrev := bonus ].

	f1 = 0 ifTrue: [ ^ FzfMatchResult noMatch ].
	withPos ifFalse: [
		^ FzfMatchResult
			  start: firstIdx + f0 - 1
			  end: firstIdx + maxScorePos - 1
			  score: maxScore
			  positions: nil ].

	^ self
		  fuzzyMatchV2TwoBacktraceH0: h0
		  c0: c0
		  h1: h1
		  c1: c1
		  f0: f0
		  f1: f1
		  n: n
		  firstIdx: firstIdx
		  maxScore: maxScore
		  maxScorePos: maxScorePos
]

{ #category : 'private' }
FzfAlgorithm >> fuzzyMatchV2TwoBacktraceH0: h0 c0: c0 h1: h1 c1: c1 f0: f0 f1: f1 n: n firstIdx: firstIdx maxScore: maxScore maxScorePos: maxScorePos [

	<llvmAot>
	<llvmBranchless>
	| pos i j preferMatch |
	pos := Array new: 2.
	i := 2.
	j := maxScorePos.
	preferMatch := true.
	[ true ] whileTrue: [
		| s s1 s2 cCur row |
		i = 2
			ifTrue: [
				s := h1 at: j.
				cCur := c1 at: j.
				s1 := j >= f1 ifTrue: [ h0 at: j - 1 ] ifFalse: [ 0 ].
				s2 := j > f1 ifTrue: [ h1 at: j - 1 ] ifFalse: [ 0 ] ]
			ifFalse: [
				s := h0 at: j.
				cCur := c0 at: j.
				s1 := 0.
				s2 := j > f0 ifTrue: [ h0 at: j - 1 ] ifFalse: [ 0 ] ].
		row := i.
		(s > s1 and: [ s > s2 or: [ s = s2 and: [ preferMatch ] ] ]) ifTrue: [
			pos at: i put: firstIdx + j - 1.
			i = 1 ifTrue: [
				^ FzfMatchResult
					  start: firstIdx + j - 1
					  end: firstIdx + maxScorePos - 1
					  score: maxScore
					  positions: pos ].
			i := 1 ].
		preferMatch := cCur > 1 or: [
			               row = 1 and: [ j < n and: [ j + 1 >= f1 and: [ (c1 at: j + 1) > 0 ] ] ] ].
		j := j - 1 ]
]

{ #category : 'private' }
FzfAlgorithm >> indexAtZeroBased: zeroIndex max: maxLen forward: forward [

	^ forward
		  ifTrue: [ zeroIndex ]
		  ifFalse: [ maxLen - zeroIndex - 1 ]
]

{ #category : 'private' }
FzfAlgorithm >> indexOfAsciiByte: b inByteString: aByteString startingAt: startIdx caseSensitive: caseSensitive [

	| map |
	map := (self class mapsForCaseSensitive: caseSensitive normalize: false) at: b + 1.
	^ ByteString findFirstInString: aByteString inSet: map startingAt: startIdx
]

{ #category : 'initialization' }
FzfAlgorithm >> initialize [

	super initialize.
	scheme := FzfScheme default.
	disableSingle := false.
	disableTwo := false
]

{ #category : 'private' }
FzfAlgorithm >> isWhitespaceCodePoint: cp [

	cp <= 160 ifTrue: [
		^ cp = 32 or: [
			  (cp >= 9 and: [ cp <= 13 ]) or: [ cp = 133 or: [ cp = 160 ] ] ] ].
	^ (Character codePoint: cp) isSeparator
]

{ #category : 'private' }
FzfAlgorithm >> leadingWhitespacesOf: aString [

	1 to: aString size do: [ :i |
		(self isWhitespaceCodePoint: (aString at: i) codePoint) ifFalse: [ ^ i - 1 ] ].
	^ aString size
]

{ #category : 'private' }
FzfAlgorithm >> lowercaseCodePoint: cp [

	(cp >= 65 and: [ cp <= 90 ]) ifTrue: [ ^ cp + 32 ].
	cp <= 127 ifTrue: [ ^ cp ].
	^ (Character codePoint: cp) asLowercase codePoint
]

{ #category : 'matching' }
FzfAlgorithm >> matchUsing: algoSymbol text: text pattern: pattern caseSensitive: caseSensitive normalize: normalize forward: forward withPositions: withPos slab: slab [

	algoSymbol == #fuzzyV2 ifTrue: [
		^ self
			  fuzzyMatchV2: text
			  pattern: pattern
			  caseSensitive: caseSensitive
			  normalize: normalize
			  forward: forward
			  withPositions: withPos
			  slab: slab ].
	algoSymbol == #fuzzyV1 ifTrue: [
		^ self
			  fuzzyMatchV1: text
			  pattern: pattern
			  caseSensitive: caseSensitive
			  normalize: normalize
			  forward: forward
			  withPositions: withPos
			  slab: slab ].
	algoSymbol == #exact ifTrue: [
		^ self
			  exactMatchNaive: text
			  pattern: pattern
			  caseSensitive: caseSensitive
			  normalize: normalize
			  forward: forward
			  withPositions: withPos
			  slab: slab ].
	algoSymbol == #exactBoundary ifTrue: [
		^ self
			  exactMatchBoundary: text
			  pattern: pattern
			  caseSensitive: caseSensitive
			  normalize: normalize
			  forward: forward
			  withPositions: withPos
			  slab: slab ].
	algoSymbol == #prefix ifTrue: [
		^ self
			  prefixMatch: text
			  pattern: pattern
			  caseSensitive: caseSensitive
			  normalize: normalize
			  forward: forward
			  withPositions: withPos
			  slab: slab ].
	algoSymbol == #suffix ifTrue: [
		^ self
			  suffixMatch: text
			  pattern: pattern
			  caseSensitive: caseSensitive
			  normalize: normalize
			  forward: forward
			  withPositions: withPos
			  slab: slab ].
	algoSymbol == #equal ifTrue: [
		^ self
			  equalMatch: text
			  pattern: pattern
			  caseSensitive: caseSensitive
			  normalize: normalize
			  forward: forward
			  withPositions: withPos
			  slab: slab ].
	self error: 'Unknown fzf algorithm: ' , algoSymbol printString
]

{ #category : 'matching' }
FzfAlgorithm >> prefixMatch: text pattern: pattern caseSensitive: caseSensitive normalize: normalize forward: forward withPositions: withPos slab: slab [

	| m len trimmedLen scored |
	m := pattern size.
	m = 0 ifTrue: [ ^ FzfMatchResult emptyAtZeroBased: 0 withPositions: false ].
	len := text size.

	trimmedLen := (self isWhitespaceCodePoint: (pattern at: 1) codePoint)
		              ifTrue: [ 0 ]
		              ifFalse: [ self leadingWhitespacesOf: text ].
	len - trimmedLen < m ifTrue: [ ^ FzfMatchResult noMatch ].

	1 to: m do: [ :i |
		| cp |
		cp := (text at: trimmedLen + i) codePoint.
		caseSensitive ifFalse: [ cp := self lowercaseCodePoint: cp ].
		normalize ifTrue: [ cp := FzfNormalizer normalizeCodePoint: cp ].
		cp = (pattern at: i) codePoint ifFalse: [ ^ FzfMatchResult noMatch ] ].

	scored := self
		          calculateScore: text
		          pattern: pattern
		          start: trimmedLen + 1
		          end: trimmedLen + m
		          caseSensitive: caseSensitive
		          normalize: normalize
		          withPositions: false.
	^ FzfMatchResult start: trimmedLen + 1 end: trimmedLen + m score: scored first
]

{ #category : 'accessing' }
FzfAlgorithm >> scheme [

	^ scheme
]

{ #category : 'accessing' }
FzfAlgorithm >> scheme: aFzfScheme [

	scheme := aFzfScheme
]

{ #category : 'matching' }
FzfAlgorithm >> suffixMatch: text pattern: pattern caseSensitive: caseSensitive normalize: normalize forward: forward withPositions: withPos slab: slab [

	| m len trimmedLen diff sidx eidx scored |
	m := pattern size.
	len := text size.
	trimmedLen := len.
	(m = 0 or: [ (self isWhitespaceCodePoint: (pattern at: m) codePoint) not ])
		ifTrue: [ trimmedLen := trimmedLen - (self trailingWhitespacesOf: text) ].
	m = 0 ifTrue: [ ^ FzfMatchResult emptyAtZeroBased: trimmedLen withPositions: false ].

	diff := trimmedLen - m.
	diff < 0 ifTrue: [ ^ FzfMatchResult noMatch ].

	1 to: m do: [ :i |
		| cp |
		cp := (text at: diff + i) codePoint.
		caseSensitive ifFalse: [ cp := self lowercaseCodePoint: cp ].
		normalize ifTrue: [ cp := FzfNormalizer normalizeCodePoint: cp ].
		cp = (pattern at: i) codePoint ifFalse: [ ^ FzfMatchResult noMatch ] ].

	sidx := trimmedLen - m + 1.
	eidx := trimmedLen.
	scored := self
		          calculateScore: text
		          pattern: pattern
		          start: sidx
		          end: eidx
		          caseSensitive: caseSensitive
		          normalize: normalize
		          withPositions: false.
	^ FzfMatchResult start: sidx end: eidx score: scored first
]

{ #category : 'private' }
FzfAlgorithm >> trailingWhitespacesOf: aString [

	| count |
	count := 0.
	aString size to: 1 by: -1 do: [ :i |
		(self isWhitespaceCodePoint: (aString at: i) codePoint)
			ifTrue: [ count := count + 1 ]
			ifFalse: [ ^ count ] ].
	^ count
]
