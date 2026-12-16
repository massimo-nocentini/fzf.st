"
I parse a user's `FzfSpotter` input string into an optional scope filter (`#all`, `#class`, `#method`, `#package`, `#pragma`, `#global`, `#setting`, `#window`, `#menu`, `#file`, `#history`, `#object`, `#eval`), an optional target class name (when using `@ClassName` or `#obj ClassName`), and the remaining `fzfQuery` passed verbatim to `FzfPattern`.

Examples:
- `'ordcol'`              -> scope `#all`, fzfQuery `'ordcol'`
- `'#c ^Modern !Test'`    -> scope `#class`, fzfQuery `'^Modern !Test'`
- `'#m addLast:'`         -> scope `#method`, fzfQuery `'addLast:'`
- `'#obj Ordered'`        -> scope `#object`, fzfQuery `'Ordered'`
- `'@OrderedCollection'`  -> scope `#object`, targetClassName `'OrderedCollection'`, fzfQuery `''`
- `'= 3 + 4'`             -> scope `#eval`, fzfQuery `'3 + 4'`
"
Class {
	#name : 'FzfQuerySpec',
	#superclass : 'Object',
	#instVars : [
		'rawQuery',
		'scope',
		'targetClassName',
		'fzfQuery'
	],
	#category : 'Fzf-Spotter',
	#package : 'Fzf-Spotter'
}

{ #category : 'parsing' }
FzfQuerySpec class >> parse: aString [

	^ self new
		  initializeFrom: (aString ifNil: [ '' ]);
		  yourself
]

{ #category : 'constants' }
FzfQuerySpec class >> scopeAliases [

	^ Dictionary new
		  at: '#c' put: #class;
		  at: '#class' put: #class;
		  at: '#classes' put: #class;
		  at: '#m' put: #method;
		  at: '#method' put: #method;
		  at: '#methods' put: #method;
		  at: '#imp' put: #method;
		  at: '#p' put: #package;
		  at: '#pkg' put: #package;
		  at: '#package' put: #package;
		  at: '#packages' put: #package;
		  at: '#pr' put: #pragma;
		  at: '#pragma' put: #pragma;
		  at: '#pragmas' put: #pragma;
		  at: '#g' put: #global;
		  at: '#global' put: #global;
		  at: '#globals' put: #global;
		  at: '#s' put: #setting;
		  at: '#set' put: #setting;
		  at: '#settings' put: #setting;
		  at: '#w' put: #window;
		  at: '#win' put: #window;
		  at: '#windows' put: #window;
		  at: '#menu' put: #menu;
		  at: '#f' put: #file;
		  at: '#file' put: #file;
		  at: '#files' put: #file;
		  at: '#h' put: #history;
		  at: '#hist' put: #history;
		  at: '#history' put: #history;
		  at: '#obj' put: #object;
		  at: '#o' put: #object;
		  at: '#instances' put: #object;
		  yourself
]

{ #category : 'accessing' }
FzfQuerySpec >> fzfQuery [

	^ fzfQuery
]

{ #category : 'initialization' }
FzfQuerySpec >> initializeFrom: aString [

	| trimmed spaceIdx firstToken rest mapped |
	rawQuery := aString.
	scope := #all.
	targetClassName := nil.
	fzfQuery := aString.

	trimmed := aString trimLeft.
	trimmed isEmpty ifTrue: [ ^ self ].

	(trimmed beginsWith: '=') ifTrue: [
		scope := #eval.
		fzfQuery := trimmed allButFirst trimBoth.
		^ self ].

	(trimmed beginsWith: '@') ifTrue: [
		scope := #object.
		spaceIdx := trimmed indexOf: Character space.
		spaceIdx = 0
			ifTrue: [
				targetClassName := trimmed allButFirst.
				fzfQuery := '' ]
			ifFalse: [
				targetClassName := (trimmed copyFrom: 2 to: spaceIdx - 1).
				fzfQuery := (trimmed copyFrom: spaceIdx + 1 to: trimmed size) trimLeft ].
		^ self ].

	(trimmed beginsWith: '#') ifTrue: [
		spaceIdx := trimmed indexOf: Character space.
		spaceIdx = 0
			ifTrue: [
				firstToken := trimmed asLowercase.
				rest := '' ]
			ifFalse: [
				firstToken := (trimmed copyFrom: 1 to: spaceIdx - 1) asLowercase.
				rest := (trimmed copyFrom: spaceIdx + 1 to: trimmed size) trimLeft ].
		mapped := self class scopeAliases at: firstToken ifAbsent: [ nil ].
		mapped ifNotNil: [
			scope := mapped.
			fzfQuery := rest ] ]
]

{ #category : 'testing' }
FzfQuerySpec >> isEval [

	^ scope == #eval
]

{ #category : 'testing' }
FzfQuerySpec >> isObjectScan [

	^ scope == #object
]

{ #category : 'accessing' }
FzfQuerySpec >> rawQuery [

	^ rawQuery
]

{ #category : 'accessing' }
FzfQuerySpec >> scope [

	^ scope
]

{ #category : 'accessing' }
FzfQuerySpec >> targetClassName [

	^ targetClassName
]
