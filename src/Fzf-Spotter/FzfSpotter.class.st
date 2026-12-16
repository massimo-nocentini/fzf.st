"
I am the facade and `ToolRegistry` entry point for `FzfSpotter`, an `fzf`-powered fuzzy finder replacing Pharo's Spotter (`StSpotter`) on demand:

```smalltalk
FzfSpotter open.                    ""Open FzfSpotter immediately""
FzfSpotter openWithText: 'ordcol'.  ""Open pre-filled with a query""
FzfSpotter openOn: UITheme current. ""Dive directly into any Pharo object""
FzfSpotter installAsSpotter.        ""Opt-in: bind Shift+Enter & World Menu Spotter to FzfSpotter""
FzfSpotter restoreDefaultSpotter.   ""Restore stock StSpotter cleanly""
```

Loading `BaselineOfFzf` keeps stock `StSpotter` active until `FzfSpotter installAsSpotter` (or the System Settings toggle under Tools -> Fzf Spotter) is activated.
"
Class {
	#name : 'FzfSpotter',
	#superclass : 'Object',
	#classInstVars : [
		'activePresenter',
		'previousSpotterTool',
		'previousPulseTool',
		'insertsSelection',
		'previewVisible'
	],
	#category : 'Fzf-Spotter',
	#package : 'Fzf-Spotter'
}

{ #category : 'pulse protocol' }
FzfSpotter class >> activated [
	"StPulse protocol compatibility so Pharo 15's Shift+Enter (openPulseEnvironment) routes to FzfSpotter when registered as #pulse."

	^ true
]

{ #category : 'settings' }
FzfSpotter class >> insertsSelection [

	^ insertsSelection ifNil: [ insertsSelection := false ]
]

{ #category : 'settings' }
FzfSpotter class >> insertsSelection: aBoolean [

	insertsSelection := aBoolean
]

{ #category : 'installing' }
FzfSpotter class >> installAsSpotter [
	"Opt-in: register FzfSpotter as Smalltalk tools #spotter AND #pulse (when present in Pharo 15+)
	 so Shift+Enter, Ctrl/Cmd+Shift+Enter, Alt+Shift+Enter, and Searching -> Spotter all open FzfSpotter."

	<script>
	| currentSpotter currentPulse |
	currentSpotter := [ Smalltalk tools toolNamed: #spotter ]
		                  on: Error
		                  do: [ :e | nil ].
	(currentSpotter notNil and: [ currentSpotter ~~ self ]) ifTrue: [
		previousSpotterTool := currentSpotter ].
	Smalltalk tools register: self as: #spotter.

	currentPulse := [ Smalltalk tools toolNamed: #pulse ]
		                on: Error
		                do: [ :e | nil ].
	currentPulse ifNotNil: [
		currentPulse ~~ self ifTrue: [ previousPulseTool := currentPulse ].
		Smalltalk tools register: self as: #pulse ].
	^ self
]

{ #category : 'testing' }
FzfSpotter class >> isInstalledAsSpotter [

	^ [ (Smalltalk tools toolNamed: #spotter) == self ]
		  on: Error
		  do: [ :e | false ]
]

{ #category : 'settings' }
FzfSpotter class >> isInstalledAsSpotter: aBoolean [

	aBoolean
		ifTrue: [ self installAsSpotter ]
		ifFalse: [ self restoreDefaultSpotter ]
]

{ #category : 'world menu' }
FzfSpotter class >> menuCommandOn: aBuilder [

	<worldMenu>
	(aBuilder item: #FzfSpotter)
		action: [ self open ];
		order: 1.5;
		parent: #Searching;
		label: 'Fzf Spotter';
		help: 'Fuzzy search across all Pharo objects powered by junegunn/fzf algorithm.';
		iconName: #smallFind
]

{ #category : 'opening' }
FzfSpotter class >> open [

	<script>
	^ self openWithText: ''
]

{ #category : 'opening' }
FzfSpotter class >> openOn: anObject [
	"Open FzfSpotter diving directly into anObject."

	| presenter |
	self reset.
	presenter := FzfSpotterPresenter new.
	activePresenter := presenter.
	presenter open.
	presenter diveIntoObject: anObject label: ([ anObject printStringLimitedTo: 60 ] on: Error do: [ :e | anObject class name ]).
	^ presenter
]

{ #category : 'opening' }
FzfSpotter class >> openWithText: aString [
	"Match StSpotter's Shift+Enter convention: pressing Shift+Enter while already open switches to Finder."

	| presenter |
	(activePresenter notNil and: [
		 activePresenter window notNil and: [ activePresenter window isOpen ] ]) ifTrue: [
		^ activePresenter switchToFinder ].
	self reset.
	presenter := FzfSpotterPresenter new.
	activePresenter := presenter.
	presenter open.
	presenter queryText: (aString ifNil: [ '' ]).
	^ presenter
]

{ #category : 'pulse protocol' }
FzfSpotter class >> openWithTextOnCommands: aString [

	^ self openWithText: (self prefixedQuery: '#menu' with: aString)
]

{ #category : 'pulse protocol' }
FzfSpotter class >> openWithTextOnEnvironment: aString [

	^ self openWithText: aString
]

{ #category : 'pulse protocol' }
FzfSpotter class >> openWithTextOnWindows: aString [

	^ self openWithText: (self prefixedQuery: '#w' with: aString)
]

{ #category : 'private' }
FzfSpotter class >> prefixedQuery: prefixString with: aString [

	| trimmed |
	trimmed := (aString ifNil: [ '' ]) trimBoth.
	trimmed isEmpty ifTrue: [ ^ prefixString , ' ' ].
	^ prefixString , ' ' , trimmed
]

{ #category : 'settings' }
FzfSpotter class >> previewVisible [

	^ previewVisible ifNil: [ previewVisible := true ]
]

{ #category : 'settings' }
FzfSpotter class >> previewVisible: aBoolean [

	previewVisible := aBoolean
]

{ #category : 'tool registration' }
FzfSpotter class >> registerToolsOn: registry [
	"Manual helper; intentionally does NOT auto-register on load (use #installAsSpotter)."

	registry register: self as: #spotter
]

{ #category : 'cleanup' }
FzfSpotter class >> reset [

	activePresenter ifNotNil: [ :p |
		[ p closeWindow ]
			on: Error
			do: [ :e |  ] ].
	activePresenter := nil
]

{ #category : 'installing' }
FzfSpotter class >> restoreDefaultSpotter [
	"Restore the previous #spotter tool (typically StSpotter) and previous #pulse tool (StPulse on Pharo 15+)."

	<script>
	| fallbackSpotter fallbackPulse |
	fallbackSpotter := previousSpotterTool ifNil: [
		                   Smalltalk globals at: #StSpotter ifAbsent: [ nil ] ].
	fallbackSpotter ifNotNil: [ Smalltalk tools register: fallbackSpotter as: #spotter ].
	previousSpotterTool := nil.

	fallbackPulse := previousPulseTool ifNil: [
		                 Smalltalk globals at: #StPulse ifAbsent: [ nil ] ].
	(fallbackPulse notNil and: [
		 ([ Smalltalk tools toolNamed: #pulse ] on: Error do: [ :e | nil ]) notNil ]) ifTrue: [
		Smalltalk tools register: fallbackPulse as: #pulse ].
	previousPulseTool := nil
]

{ #category : 'settings' }
FzfSpotter class >> setDefault: aValue onSetting: aSetting [

	(aSetting respondsTo: #defaultValue:)
		ifTrue: [ aSetting defaultValue: aValue ]
		ifFalse: [ aSetting default: aValue ]
]

{ #category : 'settings' }
FzfSpotter class >> setParent: aSymbol onSetting: aSetting [

	(aSetting respondsTo: #parentName:)
		ifTrue: [ aSetting parentName: aSymbol ]
		ifFalse: [ aSetting parent: aSymbol ]
]

{ #category : 'settings' }
FzfSpotter class >> settingsOn: aBuilder [

	<systemsettings>
	| group replaceSetting insertSetting previewSetting |
	group := aBuilder group: #fzfSpotter.
	self setParent: #tools onSetting: group.
	group
		label: 'Fzf Spotter';
		description: 'Fuzzy search across all Pharo objects powered by the vanilla Smalltalk port of junegunn/fzf';
		with: [
			replaceSetting := aBuilder setting: #isInstalledAsSpotter.
			replaceSetting target: self.
			self setDefault: false onSetting: replaceSetting.
			replaceSetting
				label: 'Use FzfSpotter as default Spotter (Shift+Enter)';
				description: 'Register FzfSpotter as Smalltalk tools #spotter instead of StSpotter'.
			insertSetting := aBuilder setting: #insertsSelection.
			insertSetting target: self.
			self setDefault: false onSetting: insertSetting.
			insertSetting
				label: 'Pre-fill query from current editor selection';
				description: 'When opening FzfSpotter via Shift+Enter, populate the search field with the selected text'.
			previewSetting := aBuilder setting: #previewVisible.
			previewSetting target: self.
			self setDefault: true onSetting: previewSetting.
			previewSetting
				label: 'Show live preview pane';
				description: 'Display right-hand live preview for code, classes, files, and live objects' ]
]

{ #category : 'cleanup' }
FzfSpotter class >> windowClosed [

	activePresenter := nil
]
