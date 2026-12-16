"
I fold Latin script diacritics, Vietnamese vowels, and Fullwidth ASCII forms to plain ASCII code points, faithfully porting `src/algo/normalize.go` from `junegunn/fzf`.
"
Class {
	#name : 'FzfNormalizer',
	#superclass : 'Object',
	#classVars : [
		'NormalizationMap'
	],
	#category : 'Fzf-Core',
	#package : 'Fzf-Core'
}

{ #category : 'private' }
FzfNormalizer class >> addPairs: anArray to: aDictionary [

	1 to: anArray size by: 2 do: [ :i |
		aDictionary at: (anArray at: i) put: (anArray at: i + 1) ]
]

{ #category : 'initialization' }
FzfNormalizer class >> buildNormalizationMap [

	| map | 
	map := IdentityDictionary new: 600.
	self addPairs: self normalizationPairsPart1 to: map.
	self addPairs: self normalizationPairsPart2 to: map.
	self addPairs: self normalizationPairsPart3 to: map.
	self addPairs: self normalizationPairsPart4 to: map.
	^ map
]

{ #category : 'initialization' }
FzfNormalizer class >> initialize [

	NormalizationMap := self buildNormalizationMap
]

{ #category : 'testing' }
FzfNormalizer class >> isPureAscii: aString [
	"Return true iff every character in aString has codePoint < 128. Note that Pharo ByteStrings can contain Latin-1 bytes 128..255."

	<llvmAot>
	<llvmAotType: #aString as: #ByteString>
	<llvmAotUnroll: 4>
	aString isByteString ifTrue: [
		1 to: aString size do: [ :i |
			(aString byteAt: i) >= 128 ifTrue: [ ^ false ] ].
		^ true ].
	1 to: aString size do: [ :i |
		(aString at: i) codePoint >= 128 ifTrue: [ ^ false ] ].
	^ true
]

{ #category : 'testing' }
FzfNormalizer class >> mayFoldToAscii: codePoint [

	(codePoint < 16r00C0 or: [ codePoint > 16rFF61 ]) ifTrue: [ ^ false ].
	^ self normalizationMap includesKey: codePoint
]

{ #category : 'accessing' }
FzfNormalizer class >> normalizationMap [

	^ NormalizationMap ifNil: [ NormalizationMap := self buildNormalizationMap ]
]

{ #category : 'private' }
FzfNormalizer class >> normalizationPairsPart1 [

	^ #(
		16r00E1 97 16r0103 97 16r01CE 97 16r00E2 97 16r00E4 97 16r0227 97 16r1EA1 97 16r0201 97
		16r00E0 97 16r1EA3 97 16r0203 97 16r0101 97 16r0105 97 16r1E9A 97 16r00E5 97 16r1E01 97
		16r00E3 97 16r0363 97 16r0250 97 16r1E03 98 16r1E05 98 16r0253 98 16r1E07 98 16r0180 98
		16r0183 98 16r0107 99 16r010D 99 16r00E7 99 16r0109 99 16r0255 99 16r010B 99 16r0188 99
		16r023C 99 16r0368 99 16r0297 99 16r2184 99 16r010F 100 16r1E11 100 16r1E13 100 16r0221 100
		16r1E0B 100 16r1E0D 100 16r0257 100 16r1E0F 100 16r0111 100 16r0256 100 16r018C 100 16r0369 100
		16r00E9 101 16r0115 101 16r011B 101 16r0229 101 16r1E19 101 16r00EA 101 16r00EB 101 16r0117 101
		16r1EB9 101 16r0205 101 16r00E8 101 16r1EBB 101 16r025D 101 16r0207 101 16r0113 101 16r0119 101
		16r0247 101 16r1E1B 101 16r1EBD 101 16r0364 101 16r029A 101 16r025E 101 16r025B 101 16r0258 101
		16r025C 101 16r01DD 101 16r1D08 101 16r1E1F 102 16r0192 102 16r01F5 103 16r011F 103 16r01E7 103
		16r0123 103 16r011D 103 16r0121 103 16r0260 103 16r1E21 103 16r01E5 103 16r0261 103 16r1E2B 104
		16r021F 104 16r1E29 104 16r0125 104 16r1E27 104 16r1E23 104 16r1E25 104 16r02AE 104 16r0266 104
		16r1E96 104 16r0127 104 16r036A 104 16r0265 104 16r2095 104 16r00ED 105 16r012D 105 16r01D0 105
		16r00EE 105 16r00EF 105 16r1ECB 105 16r0209 105 16r00EC 105 16r1EC9 105 16r020B 105 16r012B 105
		16r012F 105 16r0268 105 16r1E2D 105 16r0129 105 16r0365 105 16r0131 105 16r1D09 105 16r1D62 105
		16r2071 105 16r01F0 106 16r0135 106 16r029D 106 16r0249 106 16r025F 106 16r0237 106 16r1E31 107
		16r01E9 107 16r0137 107 16r1E33 107 16r0199 107 16r1E35 107 16r029E 107 16r2096 107 16r013A 108
		16r019A 108 16r026C 108 16r013E 108 16r013C 108 16r1E3D 108 16r0234 108 16r1E37 108 16r1E3B 108
		16r0140 108 16r026B 108 16r026D 108 16r0142 108 16r2097 108 16r1E3F 109 16r1E41 109 16r1E43 109
		16r0271 109 16r0270 109 16r036B 109 16r1D1F 109 16r026F 109 16r2098 109 16r0144 110 16r0148 110
	)
]

{ #category : 'private' }
FzfNormalizer class >> normalizationPairsPart2 [

	^ #(
		16r0146 110 16r1E4B 110 16r0235 110 16r1E45 110 16r1E47 110 16r01F9 110 16r0272 110 16r1E49 110
		16r019E 110 16r0273 110 16r00F1 110 16r2099 110 16r00F3 111 16r014F 111 16r01D2 111 16r00F4 111
		16r00F6 111 16r022F 111 16r1ECD 111 16r0151 111 16r020D 111 16r00F2 111 16r1ECF 111 16r01A1 111
		16r020F 111 16r014D 111 16r01EB 111 16r00F8 111 16r1D13 111 16r00F5 111 16r0366 111 16r0275 111
		16r1D17 111 16r0254 111 16r1D11 111 16r1D12 111 16r1D16 111 16r1E55 112 16r1E57 112 16r01A5 112
		16r209A 112 16r024B 113 16r02A0 113 16r0155 114 16r0159 114 16r0157 114 16r1E59 114 16r1E5B 114
		16r0211 114 16r027E 114 16r027F 114 16r027B 114 16r0213 114 16r1E5F 114 16r027C 114 16r027A 114
		16r024D 114 16r027D 114 16r036C 114 16r0279 114 16r1D63 114 16r015B 115 16r0161 115 16r015F 115
		16r015D 115 16r0219 115 16r1E61 115 16r1E9B 115 16r1E63 115 16r0282 115 16r023F 115 16r017F 115
		16r00DF 115 16r209B 115 16r0165 116 16r0163 116 16r1E71 116 16r021B 116 16r0236 116 16r1E97 116
		16r1E6B 116 16r1E6D 116 16r01AD 116 16r1E6F 116 16r01AB 116 16r0288 116 16r0167 116 16r036D 116
		16r0287 116 16r209C 116 16r0289 117 16r00FA 117 16r016D 117 16r01D4 117 16r1E77 117 16r00FB 117
		16r1E73 117 16r00FC 117 16r1EE5 117 16r0171 117 16r0215 117 16r00F9 117 16r1EE7 117 16r01B0 117
		16r0217 117 16r016B 117 16r0173 117 16r016F 117 16r1E75 117 16r0169 117 16r0367 117 16r1D1D 117
		16r1D1E 117 16r1D64 117 16r1E7F 118 16r028B 118 16r1E7D 118 16r036E 118 16r028C 118 16r1D65 118
		16r1E83 119 16r0175 119 16r1E85 119 16r1E87 119 16r1E89 119 16r1E81 119 16r1E98 119 16r028D 119
		16r1E8D 120 16r1E8B 120 16r036F 120 16r00FD 121 16r0177 121 16r00FF 121 16r1E8F 121 16r1EF5 121
		16r1EF3 121 16r1EF7 121 16r01B4 121 16r0233 121 16r1E99 121 16r024F 121 16r1EF9 121 16r028E 121
		16r017A 122 16r017E 122 16r1E91 122 16r0291 122 16r017C 122 16r1E93 122 16r0225 122 16r1E95 122
		16r0290 122 16r01B6 122 16r0240 122 16r0251 97 16r00C1 65 16r00C2 65 16r00C4 65 16r00C0 65
	)
]

{ #category : 'private' }
FzfNormalizer class >> normalizationPairsPart3 [

	^ #(
		16r00C5 65 16r023A 65 16r00C3 65 16r1D00 65 16r0181 66 16r0243 66 16r0299 66 16r1D03 66
		16r00C7 67 16r023B 67 16r1D04 67 16r018A 68 16r0189 68 16r1D05 68 16r00C9 69 16r00CA 69
		16r00CB 69 16r00C8 69 16r0246 69 16r0190 69 16r018E 69 16r1D07 69 16r0193 71 16r029B 71
		16r0262 71 16r029C 72 16r00CD 73 16r00CE 73 16r00CF 73 16r0130 73 16r00CC 73 16r0197 73
		16r026A 73 16r0248 74 16r1D0A 74 16r1D0B 75 16r023D 76 16r1D0C 76 16r029F 76 16r019C 77
		16r1D0D 77 16r019D 78 16r0220 78 16r00D1 78 16r0274 78 16r1D0E 78 16r00D3 79 16r00D4 79
		16r00D6 79 16r00D2 79 16r019F 79 16r00D8 79 16r00D5 79 16r0186 79 16r1D0F 79 16r1D10 79
		16r1D18 80 16r024A 81 16r024C 82 16r0280 82 16r0281 82 16r1D19 82 16r1D1A 82 16r023E 84
		16r01AE 84 16r1D1B 84 16r0244 85 16r00DA 85 16r00DB 85 16r00DC 85 16r00D9 85 16r1D1C 85
		16r01B2 86 16r0245 86 16r1D20 86 16r1D21 87 16r00DD 89 16r0178 89 16r024E 89 16r028F 89
		16r1D22 90 16r1EAE 65 16r1EA4 65 16r1EB0 65 16r1EA6 65 16r1EB2 65 16r1EA8 65 16r1EB4 65
		16r1EAA 65 16r1EB6 65 16r1EAC 65 16r1EAF 97 16r1EA5 97 16r1EB1 97 16r1EA7 97 16r1EB3 97
		16r1EA9 97 16r1EB5 97 16r1EAB 97 16r1EB7 97 16r1EAD 97 16r1EBE 69 16r1EC0 69 16r1EC2 69
		16r1EC4 69 16r1EC6 69 16r1EBF 101 16r1EC1 101 16r1EC3 101 16r1EC5 101 16r1EC7 101 16r1ED0 79
		16r1EDA 79 16r1ED2 79 16r1EDC 79 16r1ED4 79 16r1EDE 79 16r1ED6 79 16r1EE0 79 16r1ED8 79
		16r1EE2 79 16r1ED1 111 16r1EDB 111 16r1ED3 111 16r1EDD 111 16r1ED5 111 16r1EDF 111 16r1ED7 111
		16r1EE1 111 16r1ED9 111 16r1EE3 111 16r1EE8 85 16r1EEA 85 16r1EEC 85 16r1EEE 85 16r1EF0 85
		16r1EE9 117 16r1EEB 117 16r1EED 117 16r1EEF 117 16r1EF1 117 16rFF01 33 16rFF02 34 16rFF03 35
		16rFF04 36 16rFF05 37 16rFF06 38 16rFF07 39 16rFF08 40 16rFF09 41 16rFF0A 42 16rFF0B 43
		16rFF0C 44 16rFF0D 45 16rFF0E 46 16rFF0F 47 16rFF10 48 16rFF11 49 16rFF12 50 16rFF13 51
	)
]

{ #category : 'private' }
FzfNormalizer class >> normalizationPairsPart4 [

	^ #(
		16rFF14 52 16rFF15 53 16rFF16 54 16rFF17 55 16rFF18 56 16rFF19 57 16rFF1A 58 16rFF1B 59
		16rFF1C 60 16rFF1D 61 16rFF1E 62 16rFF1F 63 16rFF20 64 16rFF21 65 16rFF22 66 16rFF23 67
		16rFF24 68 16rFF25 69 16rFF26 70 16rFF27 71 16rFF28 72 16rFF29 73 16rFF2A 74 16rFF2B 75
		16rFF2C 76 16rFF2D 77 16rFF2E 78 16rFF2F 79 16rFF30 80 16rFF31 81 16rFF32 82 16rFF33 83
		16rFF34 84 16rFF35 85 16rFF36 86 16rFF37 87 16rFF38 88 16rFF39 89 16rFF3A 90 16rFF3B 91
		16rFF3C 92 16rFF3D 93 16rFF3E 94 16rFF3F 95 16rFF40 96 16rFF41 97 16rFF42 98 16rFF43 99
		16rFF44 100 16rFF45 101 16rFF46 102 16rFF47 103 16rFF48 104 16rFF49 105 16rFF4A 106 16rFF4B 107
		16rFF4C 108 16rFF4D 109 16rFF4E 110 16rFF4F 111 16rFF50 112 16rFF51 113 16rFF52 114 16rFF53 115
		16rFF54 116 16rFF55 117 16rFF56 118 16rFF57 119 16rFF58 120 16rFF59 121 16rFF5A 122 16rFF5B 123
		16rFF5C 124 16rFF5D 125 16rFF5E 126 16rFF61 46
	)
]

{ #category : 'normalizing' }
FzfNormalizer class >> normalizeCharacter: aCharacter [

	| cp norm |
	cp := aCharacter codePoint.
	norm := self normalizeCodePoint: cp.
	^ norm = cp ifTrue: [ aCharacter ] ifFalse: [ Character codePoint: norm ]
]

{ #category : 'normalizing' }
FzfNormalizer class >> normalizeCodePoint: codePoint [
	"Fold Latin/Vietnamese/Fullwidth code point to ASCII code point if mapped; otherwise return codePoint unchanged."

	(codePoint < 16r00C0 or: [ codePoint > 16rFF61 ]) ifTrue: [ ^ codePoint ].
	^ self normalizationMap at: codePoint ifAbsent: [ codePoint ]
]

{ #category : 'normalizing' }
FzfNormalizer class >> normalizeString: aString [

	| map out changed |
	map := self normalizationMap.
	changed := false.
	out := WideString new: aString size.
	1 to: aString size do: [ :i |
		| ch cp norm |
		ch := aString at: i.
		cp := ch codePoint.
		norm := (cp < 16r00C0 or: [ cp > 16rFF61 ])
			ifTrue: [ cp ]
			ifFalse: [ map at: cp ifAbsent: [ cp ] ].
		norm = cp
			ifTrue: [ out at: i put: ch ]
			ifFalse: [
				changed := true.
				out at: i put: (Character codePoint: norm) ] ].
	changed ifFalse: [ ^ aString ].
	^ out asString
]

{ #category : 'testing' }
FzfNormalizer class >> stringMayFoldToAscii: aString [

	| map |
	map := self normalizationMap.
	aString isByteString ifTrue: [
		1 to: aString size do: [ :i |
			| b |
			b := aString byteAt: i.
			(b >= 16r00C0 and: [ map includesKey: b ]) ifTrue: [ ^ true ] ].
		^ false ].
	1 to: aString size do: [ :i |
		| cp |
		cp := (aString at: i) codePoint.
		(cp >= 16r00C0 and: [ cp <= 16rFF61 and: [ map includesKey: cp ] ]) ifTrue: [ ^ true ] ].
	^ false
]
