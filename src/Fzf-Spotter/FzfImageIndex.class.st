"
I maintain a fast, cached, `SystemAnnouncer`-synchronized search index over all Pharo image system entities (Classes & Traits, CompiledMethods, Packages, Pragmas, Globals, Settings, Open Windows, World Menu commands, Files, and History), plus opt-in live object instance scanning (`#obj` / `@ClassName`).

Buckets are lazily populated and individually invalidated when classes, methods, or packages change, so normal coding incurs zero rebuild overhead.
"
Class {
	#name : 'FzfImageIndex',
	#superclass : 'Object',
	#instVars : [
		'classesCache',
		'methodsCache',
		'packagesCache',
		'pragmasCache',
		'globalsCache',
		'settingsCache',
		'menuCache',
		'classesDirty',
		'methodsDirty',
		'packagesDirty',
		'pragmasDirty',
		'globalsDirty',
		'history',
		'buildLock'
	],
	#classVars : [
		'UniqueInstance'
	],
	#category : 'Fzf-Spotter',
	#package : 'Fzf-Spotter'
}

{ #category : 'initialization' }
FzfImageIndex class >> initialize [

	UniqueInstance := nil
]

{ #category : 'accessing' }
FzfImageIndex class >> reset [

	UniqueInstance ifNotNil: [ :inst | inst unsubscribe ].
	UniqueInstance := nil
]

{ #category : 'accessing' }
FzfImageIndex class >> uniqueInstance [

	^ UniqueInstance ifNil: [
		  UniqueInstance := self new
			                    subscribeToSystemAnnouncements;
			                    yourself ]
]

{ #category : 'buckets' }
FzfImageIndex >> buildClassesBucket [

	^ buildLock critical: [
		  | list |
		  (classesDirty or: [ classesCache isNil ]) ifFalse: [ ^ classesCache ].
		  classesDirty := false.
		  list := OrderedCollection new: 12000.
		  Smalltalk allClassesAndTraitsDo: [ :cls |
			  | pkgName icon |
			  pkgName := [ cls package name asString ]
				             on: Error
				             do: [ :e | '' ].
			  icon := cls isTrait
				          ifTrue: [ #trait ]
				          ifFalse: [
					          [ cls systemIconName ]
						          on: Error
						          do: [ :e | #class ] ].
			  list add: (FzfCandidate
					   object: cls
					   display: cls name asString
					   category: #class
					   label: (cls isTrait ifTrue: [ 'Trait' ] ifFalse: [ 'Class' ])
					   icon: icon
					   detail: pkgName) ].
		  classesCache := list asArray ]
]

{ #category : 'buckets' }
FzfImageIndex >> buildGlobalsBucket [

	^ buildLock critical: [
		  | list |
		  (globalsDirty or: [ globalsCache isNil ]) ifFalse: [ ^ globalsCache ].
		  globalsDirty := false.
		  list := OrderedCollection new: 128.
		  Smalltalk globals associationsDo: [ :assoc |
			  assoc value isBehavior ifFalse: [
				  list add: (FzfCandidate
						   object: assoc
						   display: assoc key asString
						   category: #global
						   label: 'Global'
						   icon: #smallObjects
						   detail: assoc value class name) ] ].
		  globalsCache := list asArray ]
]

{ #category : 'buckets' }
FzfImageIndex >> buildMenuBucket [

	| list builder |
	list := OrderedCollection new.
	[
	builder := PragmaMenuBuilder pragmaKeyword: #worldMenu model: nil.
	self collectMenuItemsFrom: builder itemList prefix: '' into: list ]
		on: Error
		do: [ :e |  ].
	menuCache := list asArray.
	^ menuCache
]

{ #category : 'buckets' }
FzfImageIndex >> buildMethodsBucket [

	^ buildLock critical: [
		  | list |
		  (methodsDirty or: [ methodsCache isNil ]) ifFalse: [ ^ methodsCache ].
		  methodsDirty := false.
		  list := OrderedCollection new: 150000.
		  Smalltalk allClassesAndTraitsDo: [ :cls |
			  | clsName clsSideName |
			  clsName := cls name asString.
			  cls methodsDo: [ :m |
				  list add: (FzfCandidate
						   object: m
						   display: clsName , '>>#' , m selector asString
						   category: #method
						   label: 'Method'
						   icon: #scriptManager
						   detail: clsName) ].
			  clsSideName := clsName , ' class'.
			  cls classSide methodsDo: [ :m |
				  list add: (FzfCandidate
						   object: m
						   display: clsSideName , '>>#' , m selector asString
						   category: #method
						   label: 'Method'
						   icon: #scriptManager
						   detail: clsSideName) ] ].
		  methodsCache := list asArray ]
]

{ #category : 'buckets' }
FzfImageIndex >> buildPackagesBucket [

	^ buildLock critical: [
		  | org list |
		  (packagesDirty or: [ packagesCache isNil ]) ifFalse: [ ^ packagesCache ].
		  packagesDirty := false.
		  org := (Smalltalk globals at: #PackageOrganizer ifAbsent: [
			          Smalltalk globals at: #RPackageOrganizer ifAbsent: [ nil ] ])
			         ifNotNil: [ :c | c default ].
		  org ifNil: [
			  packagesCache := #(  ).
			  ^ packagesCache ].
		  list := OrderedCollection new: 600.
		  org packages do: [ :pkg |
			  list add: (FzfCandidate
					   object: pkg
					   display: pkg name asString
					   category: #package
					   label: 'Pkg'
					   icon: #package
					   detail: pkg name asString) ].
		  packagesCache := list asArray ]
]

{ #category : 'buckets' }
FzfImageIndex >> buildPragmasBucket [

	^ buildLock critical: [
		  | seen list |
		  (pragmasDirty or: [ pragmasCache isNil ]) ifFalse: [ ^ pragmasCache ].
		  pragmasDirty := false.
		  seen := IdentitySet new.
		  list := OrderedCollection new: 256.
		  Pragma all do: [ :p |
			  (seen includes: p selector) ifFalse: [
				  seen add: p selector.
				  list add: (FzfCandidate
						   object: p
						   display: '<' , p selector asString , '>'
						   category: #pragma
						   label: 'Pragma'
						   icon: #smallFind
						   detail: p method printString) ] ].
		  pragmasCache := list asArray ]
]

{ #category : 'buckets' }
FzfImageIndex >> buildSettingsBucket [

	| list treeClass tree |
	list := OrderedCollection new.
	treeClass := Smalltalk globals at: #SettingTree ifAbsent: [ nil ].
	treeClass ifNotNil: [
		[
		tree := treeClass new.
		self collectSettingsFrom: tree nodeList prefix: '' into: list ]
			on: Error
			do: [ :e |  ] ].
	settingsCache := list asArray.
	^ settingsCache
]

{ #category : 'accessing' }
FzfImageIndex >> candidatesForScope: scopeSymbol targetClassName: targetClassNameOrNil [
	"Return an Array of buckets (each bucket is an Array of FzfCandidate) ordered fastest-first
	 so interactive background search renders Classes/Packages/Windows/History in <15ms before scanning ~140k Methods."

	scopeSymbol == #class ifTrue: [ ^ { self classesBucket } ].
	scopeSymbol == #method ifTrue: [ ^ { self methodsBucket } ].
	scopeSymbol == #package ifTrue: [ ^ { self packagesBucket } ].
	scopeSymbol == #pragma ifTrue: [ ^ { self pragmasBucket } ].
	scopeSymbol == #global ifTrue: [ ^ { self globalsBucket } ].
	scopeSymbol == #window ifTrue: [ ^ { self windowsBucket } ].
	scopeSymbol == #menu ifTrue: [ ^ { self menuBucket } ].
	scopeSymbol == #setting ifTrue: [ ^ { self settingsBucket } ].
	scopeSymbol == #file ifTrue: [ ^ { self filesBucket } ].
	scopeSymbol == #history ifTrue: [ ^ { self historyBucket } ].
	scopeSymbol == #object ifTrue: [ ^ { self liveObjectsBucketForClassName: targetClassNameOrNil } ].

	"Default #all unified scope: fast buckets first, then full methods bucket"
	^ {
		  self historyBucket.
		  self windowsBucket.
		  self packagesBucket.
		  self classesBucket.
		  self globalsBucket.
		  self pragmasBucket.
		  self menuBucket.
		  self settingsBucket.
		  self filesBucket.
		  self methodsBucket }
]

{ #category : 'buckets' }
FzfImageIndex >> classesBucket [

	(classesDirty or: [ classesCache isNil ]) ifTrue: [ self buildClassesBucket ].
	^ classesCache
]

{ #category : 'private' }
FzfImageIndex >> collectMenuItemsFrom: items prefix: prefix into: aCollection [

	items ifNil: [ ^ self ].
	items do: [ :item |
		| lbl fullLabel cand |
		lbl := [ item label asString ]
			       on: Error
			       do: [ :e | '' ].
		fullLabel := prefix isEmpty ifTrue: [ lbl ] ifFalse: [ prefix , ' > ' , lbl ].
		(item action notNil and: [ lbl isNotEmpty ]) ifTrue: [
			cand := FzfCandidate
				        object: item
				        display: fullLabel
				        category: #menu
				        label: 'Menu'
				        icon: ([ item iconName ] on: Error do: [ :e | #smallDoIt ])
				        detail: ([ item help asString ] on: Error do: [ :e | '' ]).
			cand actionBlock: [ :menuItem | [ menuItem action value ] on: Error do: [ :e | e inspect ] ].
			aCollection add: cand ].
		(item respondsTo: #itemList) ifTrue: [
			self collectMenuItemsFrom: item itemList prefix: fullLabel into: aCollection ] ]
]

{ #category : 'private' }
FzfImageIndex >> collectSettingsFrom: nodes prefix: prefix into: aCollection [

	nodes ifNil: [ ^ self ].
	nodes do: [ :node |
		| item lbl fullLabel cand |
		item := [ node item ] on: Error do: [ :e | nil ].
		lbl := [ item label asString ] on: Error do: [ :e | '' ].
		fullLabel := prefix isEmpty ifTrue: [ lbl ] ifFalse: [ prefix , ' > ' , lbl ].
		lbl isNotEmpty ifTrue: [
			cand := FzfCandidate
				        object: node
				        display: fullLabel
				        category: #setting
				        label: 'Setting'
				        icon: #smallConfiguration
				        detail: ([ item description asString ] on: Error do: [ :e | '' ]).
			cand actionBlock: [ :settingNode |
				(Smalltalk globals at: #SettingBrowser ifAbsent: [ nil ])
					ifNotNil: [ :sb | [ sb open ] on: Error do: [ :e | settingNode inspect ] ]
					ifNil: [ settingNode inspect ] ].
			aCollection add: cand ].
		(node respondsTo: #contents) ifTrue: [
			self collectSettingsFrom: node contents prefix: fullLabel into: aCollection ] ]
]

{ #category : 'buckets' }
FzfImageIndex >> evalCandidateFor: expressionString [

	| expr |
	expr := expressionString trimBoth.
	expr isEmpty ifTrue: [ ^ #(  ) ].
	^ {
		  (FzfCandidate
			   object: expr
			   display: '= ' , expr
			   category: #eval
			   label: 'Eval'
			   icon: #smallDoIt
			   detail: 'Evaluate & inspect expression') }
]

{ #category : 'buckets' }
FzfImageIndex >> filesBucket [

	| list dirs seen |
	list := OrderedCollection new.
	seen := Set new.
	dirs := { FileSystem workingDirectory. FileLocator imageDirectory }.
	dirs do: [ :dir |
		[
		dir exists ifTrue: [
			dir children do: [ :ref |
				(seen includes: ref fullName) ifFalse: [
					seen add: ref fullName.
					list add: (FzfCandidate
							 object: ref
							 display: ref basename
							 category: #file
							 label: (ref isDirectory ifTrue: [ 'Dir' ] ifFalse: [ 'File' ])
							 icon: (ref isDirectory ifTrue: [ #open ] ifFalse: [ #page ])
							 detail: ref fullName) ] ] ] ]
			on: Error
			do: [ :e |  ] ].
	^ list asArray
]

{ #category : 'buckets' }
FzfImageIndex >> globalsBucket [

	(globalsDirty or: [ globalsCache isNil ]) ifTrue: [ self buildGlobalsBucket ].
	^ globalsCache
]

{ #category : 'history' }
FzfImageIndex >> historyBucket [
	"Prune closed windows before returning recent history."

	history removeAllSuchThat: [ :entry |
		(entry object isKindOf: SystemWindow) and: [ entry object world isNil ] ].
	^ history asArray
]

{ #category : 'initialization' }
FzfImageIndex >> initialize [

	super initialize.
	buildLock := Mutex new.
	classesDirty := true.
	methodsDirty := true.
	packagesDirty := true.
	pragmasDirty := true.
	globalsDirty := true.
	history := OrderedCollection new
]

{ #category : 'invalidation' }
FzfImageIndex >> invalidateAll [

	classesDirty := true.
	methodsDirty := true.
	packagesDirty := true.
	pragmasDirty := true.
	globalsDirty := true.
	settingsCache := nil.
	menuCache := nil
]

{ #category : 'buckets' }
FzfImageIndex >> collectSubInstancesOf: aClass limit: perClassCap totalCap: cap deadline: deadline into: list [

	| count |
	count := 0.
	[
	aClass withAllSubclassesDo: [ :sub |
		sub allInstancesDo: [ :inst |
			(count >= perClassCap or: [ list size >= cap or: [ list notEmpty and: [ Time millisecondClockValue > deadline ] ] ])
				ifTrue: [ ^ self ].
			count := count + 1.
			list add: (FzfCandidate
					 object: inst
					 display: inst class name , ' -> ' , ([ inst printStringLimitedTo: 90 ] on: Error do: [ :e | '<object>' ])
					 category: #object
					 label: 'Obj'
					 icon: #smallObjects
					 detail: inst class name) ] ] ]
		on: Error
		do: [ :e |  ]
]

{ #category : 'buckets' }
FzfImageIndex >> liveObjectsBucketForClassName: classNameOrNil [
	"Opt-in live object instance scan (#obj or @ClassName), budgeted to stay responsive: once the time is over it ends, but not before it has found an object, for a slow or busy machine."

	| list cap deadline |
	list := OrderedCollection new.
	cap := 2000.
	deadline := Time millisecondClockValue + 180.

	(classNameOrNil notNil and: [ classNameOrNil isNotEmpty ]) ifTrue: [
		| exactCls matchingClasses |
		exactCls := Smalltalk globals at: classNameOrNil asSymbol ifAbsent: [ nil ].
		matchingClasses := (exactCls notNil and: [ exactCls isBehavior ])
			                   ifTrue: [ { exactCls } ]
			                   ifFalse: [
				                   | low matched |
				                   low := classNameOrNil asLowercase.
				                   matched := Smalltalk allClasses select: [ :c |
					                              c name asLowercase includesSubstring: low ].
				                   matched first: (10 min: matched size) ].
		matchingClasses do: [ :cls |
			[
			cls allInstancesDo: [ :inst |
				(list size >= cap or: [ list notEmpty and: [ Time millisecondClockValue > deadline ] ]) ifTrue: [ ^ list asArray ].
				list add: (FzfCandidate
						 object: inst
						 display: cls name , ' -> ' , ([ inst printStringLimitedTo: 100 ] on: Error do: [ :e | '<unprintable>' ])
						 category: #object
						 label: 'Obj'
						 icon: #smallObjects
						 detail: cls name) ] ]
				on: Error
				do: [ :e |  ] ].
		^ list asArray ].

	"General #obj scan: sample live instances of key interactive & user-facing classes with early exit"
	#( SystemWindow SpPresenter Process Semaphore Dictionary OrderedCollection ) do: [ :clsName |
		(list size >= cap or: [ list notEmpty and: [ Time millisecondClockValue > deadline ] ]) ifTrue: [ ^ list asArray ].
		(Smalltalk globals at: clsName ifAbsent: [ nil ]) ifNotNil: [ :cls |
			self
				collectSubInstancesOf: cls
				limit: 250
				totalCap: cap
				deadline: deadline
				into: list ] ].
	^ list asArray
]

{ #category : 'buckets' }
FzfImageIndex >> menuBucket [

	menuCache ifNil: [ self buildMenuBucket ].
	^ menuCache
]

{ #category : 'buckets' }
FzfImageIndex >> methodsBucket [

	(methodsDirty or: [ methodsCache isNil ]) ifTrue: [ self buildMethodsBucket ].
	^ methodsCache
]

{ #category : 'announcements' }
FzfImageIndex >> onClassChanged: anAnnouncement [

	classesDirty := true.
	globalsDirty := true.
	methodsDirty := true
]

{ #category : 'announcements' }
FzfImageIndex >> onMethodChanged: anAnnouncement [

	methodsDirty := true.
	pragmasDirty := true
]

{ #category : 'announcements' }
FzfImageIndex >> onPackageChanged: anAnnouncement [

	packagesDirty := true
]

{ #category : 'buckets' }
FzfImageIndex >> packagesBucket [

	(packagesDirty or: [ packagesCache isNil ]) ifTrue: [ self buildPackagesBucket ].
	^ packagesCache
]

{ #category : 'buckets' }
FzfImageIndex >> pragmasBucket [

	(pragmasDirty or: [ pragmasCache isNil ]) ifTrue: [ self buildPragmasBucket ].
	^ pragmasCache
]

{ #category : 'history' }
FzfImageIndex >> recordHistory: aCandidate [

	| entry |
	aCandidate ifNil: [ ^ self ].
	(aCandidate category == #eval or: [ aCandidate category == #object ]) ifTrue: [ ^ self ].
	history removeAllSuchThat: [ :each |
		each object == aCandidate object and: [ each displayString = aCandidate displayString ] ].
	entry := FzfCandidate
		         object: aCandidate object
		         display: aCandidate displayString
		         category: #history
		         label: 'Recent'
		         icon: aCandidate iconName
		         detail: aCandidate detailString.
	entry actionBlock: aCandidate actionBlock.
	history addFirst: entry.
	[ history size > 30 ] whileTrue: [ history removeLast ]
]

{ #category : 'history' }
FzfImageIndex >> resetHistory [

	history := OrderedCollection new
]

{ #category : 'buckets' }
FzfImageIndex >> settingsBucket [

	settingsCache ifNil: [ self buildSettingsBucket ].
	^ settingsCache
]

{ #category : 'announcements' }
FzfImageIndex >> subscribeToSystemAnnouncements [

	| ann |
	ann := SystemAnnouncer uniqueInstance.
	ann unsubscribe: self.
	#( #ClassAdded #ClassRemoved #ClassRenamed ) do: [ :sym |
		(Smalltalk globals at: sym ifAbsent: [ nil ]) ifNotNil: [ :cls |
			ann weak when: cls send: #onClassChanged: to: self ] ].
	#( #MethodAdded #MethodRemoved #MethodModified ) do: [ :sym |
		(Smalltalk globals at: sym ifAbsent: [ nil ]) ifNotNil: [ :cls |
			ann weak when: cls send: #onMethodChanged: to: self ] ].
	#( #PackageAdded #PackageRemoved #RPackageRegistered #RPackageUnregistered ) do: [ :sym |
		(Smalltalk globals at: sym ifAbsent: [ nil ]) ifNotNil: [ :cls |
			ann weak when: cls send: #onPackageChanged: to: self ] ]
]

{ #category : 'announcements' }
FzfImageIndex >> unsubscribe [

	SystemAnnouncer uniqueInstance unsubscribe: self
]

{ #category : 'buckets' }
FzfImageIndex >> windowsBucket [

	| list world |
	list := OrderedCollection new.
	world := [ Smalltalk ui currentWorld ]
		         on: Error
		         do: [ :e | nil ].
	world ifNil: [ ^ #(  ) ].
	world submorphs do: [ :m |
		m isSystemWindow ifTrue: [
			list add: (FzfCandidate
					 object: m
					 display: (m label ifNil: [ m class name ]) asString
					 category: #window
					 label: 'Window'
					 icon: #window
					 detail: m class name) ] ].
	^ list asArray
]
