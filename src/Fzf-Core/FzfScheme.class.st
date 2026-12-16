"
I represent a `junegunn/fzf` scoring scheme (`#default`, `#path`, or `#history`), encapsulating the immutable character-class lookup table, 7x7 transition bonus matrix, delimiter characters, initial character class, and default tiebreak criteria.
"
Class {
	#name : 'FzfScheme',
	#superclass : 'Object',
	#instVars : [
		'name',
		'bonusBoundaryWhite',
		'bonusBoundaryDelimiter',
		'delimiterChars',
		'initialCharClass',
		'asciiCharClasses',
		'bonusMatrix',
		'defaultTiebreak'
	],
	#classVars : [
		'DefaultScheme',
		'HistoryScheme',
		'PathScheme'
	],
	#category : 'Fzf-Core',
	#package : 'Fzf-Core'
}

{ #category : 'constants' }
FzfScheme class >> bonusBoundary [

	^ 8
]

{ #category : 'constants' }
FzfScheme class >> bonusCamel123 [

	^ 7
]

{ #category : 'constants' }
FzfScheme class >> bonusConsecutive [

	^ 4
]

{ #category : 'constants' }
FzfScheme class >> bonusFirstCharMultiplier [

	^ 2
]

{ #category : 'constants' }
FzfScheme class >> bonusNonWord [

	^ 8
]

{ #category : 'constants' }
FzfScheme class >> charDelimiter [

	^ 3
]

{ #category : 'constants' }
FzfScheme class >> charLetter [

	^ 6
]

{ #category : 'constants' }
FzfScheme class >> charLower [

	^ 4
]

{ #category : 'constants' }
FzfScheme class >> charNonWord [

	^ 2
]

{ #category : 'constants' }
FzfScheme class >> charNumber [

	^ 7
]

{ #category : 'constants' }
FzfScheme class >> charUpper [

	^ 5
]

{ #category : 'constants' }
FzfScheme class >> charWhite [

	^ 1
]

{ #category : 'instance creation' }
FzfScheme class >> default [

	^ DefaultScheme ifNil: [
		  DefaultScheme := self basicNew
			                   initializeName: #default
			                   bonusBoundaryWhite: self bonusBoundary + 2
			                   bonusBoundaryDelimiter: self bonusBoundary + 1
			                   delimiterChars: '/,:;|'
			                   initialCharClass: self charWhite
			                   defaultTiebreak: #( #score #length #index ) ]
]

{ #category : 'instance creation' }
FzfScheme class >> history [

	^ HistoryScheme ifNil: [
		  HistoryScheme := self basicNew
			                   initializeName: #history
			                   bonusBoundaryWhite: self bonusBoundary
			                   bonusBoundaryDelimiter: self bonusBoundary
			                   delimiterChars: '/,:;|'
			                   initialCharClass: self charWhite
			                   defaultTiebreak: #( #score #index ) ]
]

{ #category : 'initialization' }
FzfScheme class >> initialize [

	DefaultScheme := nil.
	PathScheme := nil.
	HistoryScheme := nil
]

{ #category : 'instance creation' }
FzfScheme class >> named: aSymbolOrString [

	| key |
	key := aSymbolOrString asSymbol.
	key == #default ifTrue: [ ^ self default ].
	key == #path ifTrue: [ ^ self path ].
	key == #history ifTrue: [ ^ self history ].
	self error: 'Unknown fzf scheme: ' , aSymbolOrString printString
]

{ #category : 'instance creation' }
FzfScheme class >> path [

	^ PathScheme ifNil: [
		  PathScheme := self basicNew
			                initializeName: #path
			                bonusBoundaryWhite: self bonusBoundary
			                bonusBoundaryDelimiter: self bonusBoundary + 1
			                delimiterChars: '/'
			                initialCharClass: self charDelimiter
			                defaultTiebreak: #( #score #pathname #length #index ) ]
]

{ #category : 'constants' }
FzfScheme class >> scoreGapExtension [

	^ -1
]

{ #category : 'constants' }
FzfScheme class >> scoreGapStart [

	^ -3
]

{ #category : 'constants' }
FzfScheme class >> scoreMatch [

	^ 16
]

{ #category : 'constants' }
FzfScheme class >> whiteCharCodes [
	"ASCII + Latin-1 whitespace matching junegunn/fzf whiteChars: space, \t, \n, \v, \f, \r, 0x85, 0xA0"

	^ #( 32 9 10 11 12 13 133 160 )
]

{ #category : 'accessing' }
FzfScheme >> asciiCharClasses [

	^ asciiCharClasses
]

{ #category : 'scoring' }
FzfScheme >> bonusAt: oneBasedIndex in: aString [

	| prevClass currClass |
	oneBasedIndex = 1 ifTrue: [ ^ bonusBoundaryWhite ].
	prevClass := self charClassOfCodePoint: (aString at: oneBasedIndex - 1) codePoint.
	currClass := self charClassOfCodePoint: (aString at: oneBasedIndex) codePoint.
	^ bonusMatrix at: (prevClass - 1) * 7 + currClass
]

{ #category : 'accessing' }
FzfScheme >> bonusBoundaryDelimiter [

	^ bonusBoundaryDelimiter
]

{ #category : 'accessing' }
FzfScheme >> bonusBoundaryWhite [

	^ bonusBoundaryWhite
]

{ #category : 'scoring' }
FzfScheme >> bonusForPrevClass: prevClass class: charClass [

	^ bonusMatrix at: (prevClass - 1) * 7 + charClass
]

{ #category : 'accessing' }
FzfScheme >> bonusMatrix [

	^ bonusMatrix
]

{ #category : 'classification' }
FzfScheme >> charClassOfCodePoint: codePoint [

	codePoint <= 127 ifTrue: [ ^ asciiCharClasses at: codePoint + 1 ].
	^ self charClassOfNonAsciiCodePoint: codePoint
]

{ #category : 'classification' }
FzfScheme >> charClassOfNonAsciiCodePoint: codePoint [

	| ch |
	(codePoint = 16r85 or: [ codePoint = 16rA0 ]) ifTrue: [ ^ self class charWhite ].
	ch := Character codePoint: codePoint.
	ch isLowercase ifTrue: [ ^ self class charLower ].
	ch isUppercase ifTrue: [ ^ self class charUpper ].
	ch isDigit ifTrue: [ ^ self class charNumber ].
	ch isLetter ifTrue: [ ^ self class charLetter ].
	ch isSeparator ifTrue: [ ^ self class charWhite ].
	(delimiterChars includes: ch) ifTrue: [ ^ self class charDelimiter ].
	^ self class charNonWord
]

{ #category : 'private' }
FzfScheme >> computeBonusForPrevClass: prevClass class: charClass [

	| cWhite cNonWord cDelim cLower cUpper cNum |
	cWhite := self class charWhite.
	cNonWord := self class charNonWord.
	cDelim := self class charDelimiter.
	cLower := self class charLower.
	cUpper := self class charUpper.
	cNum := self class charNumber.

	charClass >= cNonWord ifTrue: [
		prevClass = cWhite ifTrue: [ ^ bonusBoundaryWhite ].
		prevClass = cDelim ifTrue: [ ^ bonusBoundaryDelimiter ].
		prevClass = cNonWord ifTrue: [ ^ self class bonusBoundary ] ].

	((prevClass = cLower and: [ charClass = cUpper ]) or: [
		 prevClass ~= cNum and: [ charClass = cNum ] ]) ifTrue: [
		^ self class bonusCamel123 ].

	(charClass = cNonWord or: [ charClass = cDelim ]) ifTrue: [
		^ self class bonusNonWord ].
	charClass = cWhite ifTrue: [ ^ bonusBoundaryWhite ].
	^ 0
]

{ #category : 'accessing' }
FzfScheme >> defaultTiebreak [

	^ defaultTiebreak
]

{ #category : 'accessing' }
FzfScheme >> delimiterChars [

	^ delimiterChars
]

{ #category : 'accessing' }
FzfScheme >> initialCharClass [

	^ initialCharClass
]

{ #category : 'initialization' }
FzfScheme >> initializeName: aSymbol bonusBoundaryWhite: whiteBonus bonusBoundaryDelimiter: delimBonus delimiterChars: aDelimString initialCharClass: initClass defaultTiebreak: tiebreakArray [

	| whiteCodes |
	name := aSymbol.
	bonusBoundaryWhite := whiteBonus.
	bonusBoundaryDelimiter := delimBonus.
	delimiterChars := aDelimString.
	initialCharClass := initClass.
	defaultTiebreak := tiebreakArray.

	whiteCodes := self class whiteCharCodes.
	asciiCharClasses := ByteArray new: 128.
	0 to: 127 do: [ :cp |
		| c |
		c := self class charNonWord.
		(cp >= 97 and: [ cp <= 122 ])
			ifTrue: [ c := self class charLower ]
			ifFalse: [
				(cp >= 65 and: [ cp <= 90 ])
					ifTrue: [ c := self class charUpper ]
					ifFalse: [
						(cp >= 48 and: [ cp <= 57 ])
							ifTrue: [ c := self class charNumber ]
							ifFalse: [
								(whiteCodes includes: cp)
									ifTrue: [ c := self class charWhite ]
									ifFalse: [
										(delimiterChars includes: (Character value: cp)) ifTrue: [
											c := self class charDelimiter ] ] ] ] ].
		asciiCharClasses at: cp + 1 put: c ].

	bonusMatrix := ByteArray new: 49.
	1 to: 7 do: [ :prev |
		1 to: 7 do: [ :curr |
			bonusMatrix
				at: (prev - 1) * 7 + curr
				put: (self computeBonusForPrevClass: prev class: curr) ] ]
]

{ #category : 'accessing' }
FzfScheme >> name [

	^ name
]

{ #category : 'printing' }
FzfScheme >> printOn: aStream [

	super printOn: aStream.
	aStream
		nextPut: $(;
		nextPutAll: name asString;
		nextPut: $)
]
