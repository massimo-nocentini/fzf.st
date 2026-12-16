"
I represent a single searchable candidate in `FzfSpotter`, wrapping any live Pharo object (`object`), its searchable `displayString`, category metadata (`category`, `categoryLabel`, `iconName`, `detailString`), and optional custom `actionBlock` and `previewBlock`.
"
Class {
	#name : 'FzfCandidate',
	#superclass : 'Object',
	#instVars : [
		'object',
		'displayString',
		'category',
		'categoryLabel',
		'iconName',
		'detailString',
		'actionBlock',
		'previewBlock'
	],
	#category : 'Fzf-Spotter',
	#package : 'Fzf-Spotter'
}

{ #category : 'instance creation' }
FzfCandidate class >> object: anObject display: aString category: catSymbol label: labelString icon: iconSymbol detail: detailStr [

	^ self new
		  object: anObject;
		  displayString: aString;
		  category: catSymbol;
		  categoryLabel: labelString;
		  iconName: iconSymbol;
		  detailString: detailStr;
		  yourself
]

{ #category : 'actions' }
FzfCandidate >> act [
	"Perform the default or custom action on the wrapped Pharo object."

	actionBlock ifNotNil: [ ^ actionBlock cull: object ].
	object ifNil: [ ^ nil ].
	category == #eval ifTrue: [
		^ [ (Smalltalk compiler evaluate: object) inspect ]
			  on: Error
			  do: [ :e | e inspect ] ].
	(object isKindOf: CompiledMethod) ifTrue: [
		^ Smalltalk tools browser openOnMethod: object ].
	(object isBehavior) ifTrue: [
		^ Smalltalk tools browser openOnClass: object ].
	(object class name = #Package or: [ object class name = #RPackage ]) ifTrue: [
		^ Smalltalk tools browser openOnPackage: object ].
	(object isKindOf: SystemWindow) ifTrue: [
		object isMinimized ifTrue: [ object restore ].
		^ object activate ].
	(object isKindOf: AbstractFileReference) ifTrue: [
		^ object inspect ].
	(object isKindOf: Association) ifTrue: [
		| val |
		val := object value.
		val isBehavior ifTrue: [ ^ Smalltalk tools browser openOnClass: val ].
		^ val inspect ].
	^ object inspect
]

{ #category : 'accessing' }
FzfCandidate >> actionBlock [

	^ actionBlock
]

{ #category : 'accessing' }
FzfCandidate >> actionBlock: aBlock [

	actionBlock := aBlock
]

{ #category : 'accessing' }
FzfCandidate >> category [

	^ category
]

{ #category : 'accessing' }
FzfCandidate >> category: aSymbol [

	category := aSymbol
]

{ #category : 'accessing' }
FzfCandidate >> categoryLabel [

	^ categoryLabel ifNil: [ category ifNil: [ 'Object' ] ifNotNil: [ category asString capitalized ] ]
]

{ #category : 'accessing' }
FzfCandidate >> categoryLabel: aString [

	categoryLabel := aString
]

{ #category : 'accessing' }
FzfCandidate >> detailString [

	^ detailString ifNil: [ '' ]
]

{ #category : 'accessing' }
FzfCandidate >> detailString: aString [

	detailString := aString
]

{ #category : 'accessing' }
FzfCandidate >> displayString [

	^ displayString
]

{ #category : 'accessing' }
FzfCandidate >> displayString: aString [

	displayString := aString
]

{ #category : 'accessing' }
FzfCandidate >> iconName [

	^ iconName ifNil: [ #smallObjects ]
]

{ #category : 'accessing' }
FzfCandidate >> iconName: aSymbol [

	iconName := aSymbol
]

{ #category : 'actions' }
FzfCandidate >> inspectTarget [

	| target |
	target := self targetObject.
	^ target inspect
]

{ #category : 'accessing' }
FzfCandidate >> object [

	^ object
]

{ #category : 'accessing' }
FzfCandidate >> object: anObject [

	object := anObject
]

{ #category : 'accessing' }
FzfCandidate >> previewBlock [

	^ previewBlock
]

{ #category : 'accessing' }
FzfCandidate >> previewBlock: aBlock [

	previewBlock := aBlock
]

{ #category : 'preview' }
FzfCandidate >> previewInfo [
	"Answer a Dictionary describing the preview for this candidate:
	 #isCode -> Boolean, #text -> String, #behavior -> BehaviorOrNil, #header -> String."

	previewBlock ifNotNil: [
		^ [ previewBlock cull: object ]
			  on: Error
			  do: [ :e |
				  Dictionary new
					  at: #isCode put: false;
					  at: #header put: displayString;
					  at: #text put: e messageText;
					  yourself ] ].

	object ifNil: [
		^ Dictionary new
			  at: #isCode put: false;
			  at: #header put: displayString;
			  at: #text put: 'nil';
			  yourself ].

	category == #eval ifTrue: [
		^ Dictionary new
			  at: #isCode put: true;
			  at: #header put: 'Evaluate Smalltalk expression (Enter to evaluate & inspect)';
			  at: #text put: object asString;
			  at: #behavior put: nil;
			  yourself ].

	(object isKindOf: CompiledMethod) ifTrue: [
		^ Dictionary new
			  at: #isCode put: true;
			  at: #header put: object methodClass name , ' >> #' , object selector , '   [' , (self protocolNameOf: object) , ']';
			  at: #text put: object sourceCode;
			  at: #behavior put: object methodClass;
			  yourself ].

	object isBehavior ifTrue: [
		| def comment |
		def := [ object definitionString ]
			       on: Error
			       do: [ :e | object printString ].
		comment := [ object comment ]
			           on: Error
			           do: [ :e | '' ].
		^ Dictionary new
			  at: #isCode put: true;
			  at: #header put: object name , '  (' , object methods size asString , ' methods, ' , object subclasses size asString , ' subclasses)';
			  at: #text put: (comment isEmpty
					   ifTrue: [ def ]
					   ifFalse: [ '"' , (comment copyReplaceAll: '"' with: '""') , '"' , String cr , String cr , def ]);
			  at: #behavior put: object;
			  yourself ].

	(object isKindOf: AbstractFileReference) ifTrue: [
		| txt |
		txt := object isDirectory
			       ifTrue: [
				       String streamContents: [ :s |
					       s
						       nextPutAll: 'Directory: ';
						       nextPutAll: object fullName;
						       cr;
						       cr.
					       [
					       (object children first: (50 min: object children size)) do: [ :ch |
						       s
							       nextPutAll: (ch isDirectory ifTrue: [ '[dir]  ' ] ifFalse: [ '       ' ]);
							       nextPutAll: ch basename;
							       cr ] ]
						       on: Error
						       do: [ :e | s nextPutAll: e messageText ] ] ]
			       ifFalse: [
				       [
				       | raw |
				       raw := object readStreamDo: [ :rs | rs next: 4096 ].
				       raw asString ]
					       on: Error
					       do: [ :e | 'Binary or unreadable file: ' , object fullName ] ].
		^ Dictionary new
			  at: #isCode put: false;
			  at: #header put: object fullName;
			  at: #text put: txt;
			  yourself ].

	(object class name = #Package or: [ object class name = #RPackage ]) ifTrue: [
		| classes |
		classes := [ object definedClasses sorted: [ :a :b | a name < b name ] ]
			           on: Error
			           do: [ #(  ) ].
		^ Dictionary new
			  at: #isCode put: false;
			  at: #header put: 'Package ' , object name , ' (' , classes size asString , ' classes)';
			  at: #text put: (String streamContents: [ :s |
					   classes do: [ :c |
						   s
							   nextPutAll: c name;
							   cr ] ]);
			  yourself ].

	^ Dictionary new
		  at: #isCode put: false;
		  at: #header put: object class name , ' — ' , displayString;
		  at: #text put: (self slotSummaryOf: object);
		  yourself
]

{ #category : 'printing' }
FzfCandidate >> printOn: aStream [

	super printOn: aStream.
	aStream
		nextPut: $(;
		nextPutAll: self categoryLabel;
		nextPutAll: ': ';
		print: displayString;
		nextPut: $)
]

{ #category : 'private' }
FzfCandidate >> protocolNameOf: aMethod [

	^ [
	  | proto |
	  proto := aMethod protocol.
	  proto isString
		  ifTrue: [ proto ]
		  ifFalse: [
			  proto
				  ifNil: [ 'as yet unclassified' ]
				  ifNotNil: [ proto name asString ] ] ]
		  on: Error
		  do: [ :e | 'as yet unclassified' ]
]

{ #category : 'private' }
FzfCandidate >> slotSummaryOf: anObject [

	^ String streamContents: [ :s |
		  s
			  nextPutAll: 'Class: ';
			  nextPutAll: anObject class name;
			  cr;
			  nextPutAll: 'Print: ';
			  nextPutAll: ([ anObject printStringLimitedTo: 300 ]
					   on: Error
					   do: [ :e | '<print error>' ]);
			  cr;
			  cr.
		  [
		  | ivars |
		  ivars := anObject class allInstVarNames.
		  ivars isNotEmpty ifTrue: [
			  s
				  nextPutAll: 'Instance Variables:';
				  cr.
			  ivars withIndexDo: [ :iv :idx |
				  | val |
				  val := [ (anObject instVarAt: idx) printStringLimitedTo: 120 ]
					         on: Error
					         do: [ :e | '<error>' ].
				  s
					  nextPutAll: '  ';
					  nextPutAll: iv;
					  nextPutAll: ': ';
					  nextPutAll: val;
					  cr ] ] ]
			  on: Error
			  do: [ :e |  ] ]
]

{ #category : 'accessing' }
FzfCandidate >> targetObject [

	(object isKindOf: Association) ifTrue: [ ^ object value ].
	^ object
]
