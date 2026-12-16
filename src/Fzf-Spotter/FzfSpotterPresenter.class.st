"
I am the Spec2 hybrid `fzf` + Spotter presenter for `FzfSpotter`:

- Top search bar (`#c`, `#m`, `#p`, `#pr`, `#g`, `#s`, `#w`, `#menu`, `#f`, `#h`, `#obj`, `@ClassName`, `= expr`, plus full `junegunn/fzf` extended syntax: `'exact`, `'word'`, `^prefix`, `suffix$`, `!neg`, `| or`);
- Quick-filter scope buttons & interactive breadcrumb bar when diving into any Pharo object (`→` dive in, `←` pop back);
- Unified ranked table with per-character match highlighting, category badges, icons, and `fzf -m` style multi-select (`Tab`);
- Live right-hand preview pane (Shout-highlighted method/class source, file preview, package listing, or live object slot dump; toggle with `Cmd+P`);
- Non-blocking cancellable background search via `FzfSearchEngine`.
"
Class {
	#name : 'FzfSpotterPresenter',
	#superclass : 'SpPresenter',
	#instVars : [
		'engine',
		'searchInput',
		'statsLabel',
		'breadcrumbLabel',
		'scopeButtons',
		'resultsTable',
		'previewHeaderLabel',
		'previewCode',
		'footerLabel',
		'diveStack',
		'selectedSet',
		'previewVisible',
		'currentMatches',
		'panedLayout',
		'suppressTextChange',
		'acted'
	],
	#category : 'Fzf-Spotter',
	#package : 'Fzf-Spotter'
}

{ #category : 'layout' }
FzfSpotterPresenter class >> defaultExtent [

	^ 980 @ 620
]

{ #category : 'actions' }
FzfSpotterPresenter >> actOnSelection [
	"Act on all Tab-marked multi-selected candidates, or the currently highlighted candidate (idempotent)."

	| targets |
	acted == true ifTrue: [ ^ self ].
	targets := self activeCandidates.
	targets isEmpty ifTrue: [ ^ self ].
	acted := true.
	targets do: [ :cand | engine index recordHistory: cand ].
	self closeWindow.
	targets size = 1
		ifTrue: [ targets first act ]
		ifFalse: [ (targets collect: #targetObject) inspect ]
]

{ #category : 'private' }
FzfSpotterPresenter >> activeCandidates [

	| list sel |
	selectedSet isNotEmpty ifTrue: [
		list := OrderedCollection new.
		currentMatches do: [ :rm |
			(selectedSet includes: rm item) ifTrue: [ list add: rm item ] ].
		list isNotEmpty ifTrue: [ ^ list asArray ] ].
	sel := self selectedRankedMatch.
	sel ifNil: [ ^ #(  ) ].
	^ { sel item }
]

{ #category : 'scope' }
FzfSpotterPresenter >> applyScopePrefix: prefixString [

	| current spec newText |
	current := searchInput text asString.
	spec := FzfQuerySpec parse: current.
	newText := prefixString isEmpty
		           ifTrue: [ spec fzfQuery ]
		           ifFalse: [
			           spec fzfQuery isEmpty
				           ifTrue: [ prefixString , ' ' ]
				           ifFalse: [ prefixString , ' ' , spec fzfQuery ] ].
	self setSearchTextSilently: newText.
	self triggerSearchFor: newText
]

{ #category : 'private' }
FzfSpotterPresenter >> accentHighlightColor [
	"Pick a high-contrast foreground accent color for matched characters on both Modern and stock Pharo Light/Dark themes."

	| theme candidate isDark |
	theme := UITheme current.
	isDark := theme backgroundColor luminance < 0.5.
	candidate := (theme respondsTo: #baseSelectionColor)
		             ifTrue: [ theme baseSelectionColor ]
		             ifFalse: [ nil ].
	isDark
		ifTrue: [
			(candidate notNil and: [ candidate brightness >= 0.65 ]) ifTrue: [ ^ candidate ].
			^ Color fromHexString: '7AA2F7' ]
		ifFalse: [
			(candidate notNil and: [ candidate brightness <= 0.65 ]) ifTrue: [ ^ candidate ].
			^ Color fromHexString: '0969DA' ]
]

{ #category : 'private' }
FzfSpotterPresenter >> bindKeymaps [

	{ searchInput. resultsTable } do: [ :widget |
		widget
			bindKeyCombination: Character arrowDown asKeyCombination
			toAction: [ self moveSelectionBy: 1 ];
			bindKeyCombination: Character arrowUp asKeyCombination
			toAction: [ self moveSelectionBy: -1 ];
			bindKeyCombination: Character cr asKeyCombination
			toAction: [ self actOnSelection ];
			bindKeyCombination: Character escape asKeyCombination
			toAction: [ self closeWindow ];
			bindKeyCombination: Character tab asKeyCombination
			toAction: [ self toggleMultiSelectCurrent ];
			bindKeyCombination: Character arrowRight meta
			toAction: [ self diveIntoSelection ];
			bindKeyCombination: Character arrowLeft meta
			toAction: [ self diveOut ];
			bindKeyCombination: $i meta
			toAction: [ self inspectSelection ];
			bindKeyCombination: $p meta
			toAction: [ self togglePreview ];
			bindKeyCombination: Character cr shift
			toAction: [ self switchToFinder ] ].
	resultsTable
		bindKeyCombination: Character arrowRight asKeyCombination
		toAction: [ self diveIntoSelection ];
		bindKeyCombination: Character arrowLeft asKeyCombination
		toAction: [ self diveOut ]
]

{ #category : 'actions' }
FzfSpotterPresenter >> closeWindow [

	engine cancel.
	self window ifNotNil: [ :w | w close ]
]

{ #category : 'initialization' }
FzfSpotterPresenter >> connectPresenters [

	searchInput whenTextChangedDo: [ :newText |
		suppressTextChange == true ifFalse: [
			self triggerSearchFor: newText asString ] ].
	searchInput whenSubmitDo: [ :text | self actOnSelection ].
	resultsTable whenSelectionChangedDo: [ :selection |
		self updatePreviewFor: selection selectedItem ].
	resultsTable whenActivatedDo: [ :selection |
		self actOnSelection ].
	self bindKeymaps
]

{ #category : 'accessing' }
FzfSpotterPresenter >> currentMatches [

	^ currentMatches
]

{ #category : 'layout' }
FzfSpotterPresenter >> defaultLayout [

	| scopeRow topBox bodyLayout |
	scopeRow := SpBoxLayout newLeftToRight
		            spacing: 4;
		            yourself.
	scopeButtons do: [ :btn | scopeRow add: btn expand: false ].
	scopeRow
		addLast: statsLabel expand: false.

	topBox := SpBoxLayout newTopToBottom
		          spacing: 6;
		          add: breadcrumbLabel expand: false;
		          add: searchInput expand: false;
		          add: scopeRow expand: false;
		          yourself.

	panedLayout := SpPanedLayout newLeftToRight
		               positionOfSlider: 56 percent;
		               add: resultsTable;
		               add: (SpBoxLayout newTopToBottom
				                spacing: 4;
				                add: previewHeaderLabel expand: false;
				                add: previewCode;
				                yourself);
		               yourself.

	bodyLayout := previewVisible
		              ifTrue: [ panedLayout ]
		              ifFalse: [
			              SpBoxLayout newTopToBottom
				              add: resultsTable;
				              yourself ].

	^ SpBoxLayout newTopToBottom
		  borderWidth: 8;
		  spacing: 6;
		  add: topBox expand: false;
		  add: bodyLayout;
		  add: footerLabel expand: false;
		  yourself
]

{ #category : 'dive-in' }
FzfSpotterPresenter >> diveIntoObject: anObject label: aLabelString [
	"Push anObject onto the dive-in stack and fuzzy-search its Spotter extensions, slots, and items."

	| candidates |
	anObject ifNil: [ ^ self ].
	candidates := FzfDiveInProvider candidatesFor: anObject.
	diveStack addLast: (Dictionary new
			 at: #object put: anObject;
			 at: #label put: aLabelString;
			 at: #candidates put: candidates;
			 at: #previousQuery put: searchInput text asString;
			 yourself).
	selectedSet := IdentitySet new.
	self updateBreadcrumbLabel.
	self setSearchTextSilently: ''.
	self triggerSearchFor: ''
]

{ #category : 'dive-in' }
FzfSpotterPresenter >> diveIntoSelection [

	| rm target |
	rm := self selectedRankedMatch.
	rm ifNil: [ ^ self ].
	target := rm item targetObject.
	target ifNil: [ ^ self ].
	self diveIntoObject: target label: rm item displayString
]

{ #category : 'dive-in' }
FzfSpotterPresenter >> diveOut [

	| popped prevQuery |
	diveStack isEmpty ifTrue: [ ^ self ].
	popped := diveStack removeLast.
	selectedSet := IdentitySet new.
	prevQuery := popped at: #previousQuery ifAbsent: [ '' ].
	self updateBreadcrumbLabel.
	self setSearchTextSilently: prevQuery.
	self triggerSearchFor: prevQuery
]

{ #category : 'accessing' }
FzfSpotterPresenter >> diveStack [

	^ diveStack
]

{ #category : 'accessing' }
FzfSpotterPresenter >> engine [

	^ engine
]

{ #category : 'private' }
FzfSpotterPresenter >> highlightedCellFor: aRankedMatch [

	^ FzfHighlightedCellMorph onText: (self highlightedTextFor: aRankedMatch)
]

{ #category : 'private' }
FzfSpotterPresenter >> highlightedTextFor: aRankedMatch [

	| rawText isMarked prefix offset txt accentColor baseColor listFont |
	rawText := aRankedMatch text.
	isMarked := selectedSet includes: aRankedMatch item.
	prefix := isMarked ifTrue: [ '● ' ] ifFalse: [ '' ].
	offset := prefix size.
	txt := (prefix , rawText) asText.
	baseColor := UITheme current textColor.
	listFont := StandardFonts listFont.
	txt isNotEmpty ifTrue: [
		txt addAttribute: (TextFontReference toFont: listFont) from: 1 to: txt size.
		txt addAttribute: (TextColor color: baseColor) from: 1 to: txt size ].
	accentColor := self accentHighlightColor.
	isMarked ifTrue: [
		txt addAttribute: (TextColor color: accentColor) from: 1 to: 1.
		txt addAttribute: TextEmphasis bold from: 1 to: 1 ].
	aRankedMatch positions ifNotNil: [ :posArray |
		posArray do: [ :p |
			| idx |
			idx := p + offset.
			(idx >= 1 and: [ idx <= txt size ]) ifTrue: [
				txt addAttribute: TextEmphasis bold from: idx to: idx.
				txt addAttribute: (TextColor color: accentColor) from: idx to: idx ] ] ].
	^ txt
]

{ #category : 'private' }
FzfSpotterPresenter >> iconForCandidate: aCandidate [

	^ [ Smalltalk ui icons iconNamed: aCandidate iconName ]
		  on: Error
		  do: [ :e | Smalltalk ui icons iconNamed: #smallObjects ]
]

{ #category : 'initialization' }
FzfSpotterPresenter >> initialize [

	engine := FzfSearchEngine new.
	diveStack := OrderedCollection new.
	selectedSet := IdentitySet new.
	currentMatches := #(  ).
	previewVisible := FzfSpotter previewVisible.
	suppressTextChange := false.
	acted := false.
	super initialize
]

{ #category : 'initialization' }
FzfSpotterPresenter >> initializePresenters [

	| scopeDefs nameColumn |
	breadcrumbLabel := self newLabel.
	breadcrumbLabel label: 'Scope: Pharo Image'.

	searchInput := self newTextInput.
	searchInput placeholder: 'Fuzzy search Pharo (#c #m #p #pr #g #s #w #f #obj, ''exact, ^pre, suf$, !neg, | or, = expr)'.

	statsLabel := self newLabel.
	statsLabel label: 'Ready'.

	scopeDefs := {
		             ('All' -> '').
		             ('Classes' -> '#c').
		             ('Methods' -> '#m').
		             ('Packages' -> '#p').
		             ('Windows' -> '#w').
		             ('Files' -> '#f').
		             ('Objects' -> '#obj') }.
	scopeButtons := scopeDefs collect: [ :assoc |
		                self newButton
			                label: assoc key;
			                action: [ self applyScopePrefix: assoc value ];
			                yourself ].

	nameColumn := SpStringTableColumn evaluated: [ :rm | self highlightedCellFor: rm ].
	(nameColumn respondsTo: #beNotEllipsized) ifTrue: [ nameColumn beNotEllipsized ].

	resultsTable := self newTable.
	resultsTable
		hideColumnHeaders;
		beResizable;
		addColumn: ((SpImageTableColumn evaluated: [ :rm | self iconForCandidate: rm item ])
				 width: 24;
				 yourself);
		addColumn: nameColumn;
		addColumn: ((SpStringTableColumn evaluated: [ :rm | rm item categoryLabel ])
				 width: 112;
				 yourself);
		addColumn: ((SpStringTableColumn evaluated: [ :rm | rm item detailString ])
				 width: 140;
				 yourself).

	previewHeaderLabel := self newLabel.
	previewHeaderLabel label: 'Preview'.

	previewCode := self newCode.
	previewCode
		beNotEditable;
		withoutLineNumbers.

	footerLabel := self newLabel.
	footerLabel label: 'Up/Down Move  |  Enter Open  |  Right Dive in  |  Left Back  |  Tab Multi-select  |  Cmd+I Inspect  |  Cmd+P Preview  |  Shift+Enter Finder  |  Esc Close'
]

{ #category : 'initialization' }
FzfSpotterPresenter >> initializeWindow: aWindowPresenter [

	super initializeWindow: aWindowPresenter.
	aWindowPresenter
		title: 'Fzf Spotter';
		initialExtent: self class defaultExtent;
		centered;
		whenClosedDo: [
			engine cancel.
			FzfSpotter windowClosed ]
]

{ #category : 'actions' }
FzfSpotterPresenter >> inspectSelection [

	| targets |
	targets := self activeCandidates.
	targets isEmpty ifTrue: [ ^ self ].
	self closeWindow.
	targets size = 1
		ifTrue: [ targets first inspectTarget ]
		ifFalse: [ (targets collect: #targetObject) inspect ]
]

{ #category : 'navigation' }
FzfSpotterPresenter >> moveSelectionBy: delta [

	| count currentIdx nextIdx |
	count := currentMatches size.
	count = 0 ifTrue: [ ^ self ].
	currentIdx := resultsTable selection selectedIndex.
	currentIdx = 0 ifTrue: [ currentIdx := 1 ].
	nextIdx := ((currentIdx + delta - 1) \\ count) + 1.
	resultsTable selectIndex: nextIdx scrollToSelection: true
]

{ #category : 'accessing' }
FzfSpotterPresenter >> previewCode [

	^ previewCode
]

{ #category : 'accessing' }
FzfSpotterPresenter >> previewHeaderLabel [

	^ previewHeaderLabel
]

{ #category : 'accessing' }
FzfSpotterPresenter >> queryText: aString [

	self setSearchTextSilently: (aString ifNil: [ '' ]).
	self triggerSearchFor: searchInput text asString
]

{ #category : 'accessing' }
FzfSpotterPresenter >> resultsTable [

	^ resultsTable
]

{ #category : 'accessing' }
FzfSpotterPresenter >> searchInput [

	^ searchInput
]

{ #category : 'searching' }
FzfSpotterPresenter >> searchSynchronouslyFor: queryString [
	"Deterministic synchronous search helper (used by tests and headless rendering)."

	| diveCands res |
	engine cancel.
	self setSearchTextSilently: queryString.
	diveCands := diveStack isEmpty
		             ifTrue: [ nil ]
		             ifFalse: [ diveStack last at: #candidates ].
	res := engine searchSync: queryString diveCandidates: diveCands.
	self
		updateResults: (res at: #matches)
		matched: (res at: #matchedCount)
		total: (res at: #totalCount)
		elapsedMs: (res at: #elapsedMs)
		finished: true.
	^ res
]

{ #category : 'private' }
FzfSpotterPresenter >> setSearchTextSilently: aString [

	suppressTextChange := true.
	[ searchInput text: aString ] ensure: [ suppressTextChange := false ]
]

{ #category : 'accessing' }
FzfSpotterPresenter >> selectedRankedMatch [

	^ resultsTable selection selectedItem
]

{ #category : 'accessing' }
FzfSpotterPresenter >> selectedSet [

	^ selectedSet
]

{ #category : 'actions' }
FzfSpotterPresenter >> switchToFinder [

	| query |
	query := searchInput text asString.
	self closeWindow.
	(Smalltalk globals at: #StFinderPresenter ifAbsent: [ nil ]) ifNotNil: [ :finder |
		(finder respondsTo: #openWithText:)
			ifTrue: [ finder openWithText: query ]
			ifFalse: [ finder open ] ]
]

{ #category : 'actions' }
FzfSpotterPresenter >> toggleMultiSelectCurrent [

	| rm |
	rm := self selectedRankedMatch.
	rm ifNil: [ ^ self ].
	(selectedSet includes: rm item)
		ifTrue: [ selectedSet remove: rm item ]
		ifFalse: [ selectedSet add: rm item ].
	resultsTable refresh.
	self moveSelectionBy: 1
]

{ #category : 'actions' }
FzfSpotterPresenter >> togglePreview [

	previewVisible := previewVisible not.
	FzfSpotter previewVisible: previewVisible.
	self layout: self defaultLayout
]

{ #category : 'searching' }
FzfSpotterPresenter >> triggerSearchFor: queryString [

	| diveCands |
	diveCands := diveStack isEmpty
		             ifTrue: [ nil ]
		             ifFalse: [ diveStack last at: #candidates ].
	engine
		searchAsync: queryString
		diveCandidates: diveCands
		onProgress: [ :matches :matched :total :ms |
			self updateResults: matches matched: matched total: total elapsedMs: ms finished: false ]
		onComplete: [ :matches :matched :total :ms |
			self updateResults: matches matched: matched total: total elapsedMs: ms finished: true ]
]

{ #category : 'private' }
FzfSpotterPresenter >> updateBreadcrumbLabel [

	diveStack isEmpty ifTrue: [
		breadcrumbLabel label: 'Scope: Pharo Image'.
		^ self ].
	breadcrumbLabel label: (String streamContents: [ :s |
		s nextPutAll: 'Pharo Image'.
		diveStack do: [ :frame |
			s
				nextPutAll: '  >  ';
				nextPutAll: (frame at: #label) ] ])
]

{ #category : 'private' }
FzfSpotterPresenter >> updatePreviewFor: aRankedMatch [

	| info previewText |
	aRankedMatch ifNil: [
		previewHeaderLabel label: 'Preview'.
		previewCode
			withoutSyntaxHighlight;
			text: ' '.
		^ self ].
	info := aRankedMatch item previewInfo.
	previewText := info at: #text ifAbsent: [ '' ].
	previewText isEmpty ifTrue: [ previewText := ' ' ].
	previewHeaderLabel label: (info at: #header ifAbsent: [ aRankedMatch text ]).
	(info at: #isCode ifAbsent: [ false ])
		ifTrue: [
			(info at: #behavior ifAbsent: [ nil ])
				ifNotNil: [ :beh | previewCode beForBehavior: beh ]
				ifNil: [ previewCode beForScripting ].
			previewCode withSyntaxHighlight ]
		ifFalse: [ previewCode withoutSyntaxHighlight ].
	previewCode text: previewText.
	[ previewCode selectionInterval: (1 to: 0) ]
		on: Error
		do: [ :e |  ]
]

{ #category : 'private' }
FzfSpotterPresenter >> updateResults: matches matched: matchedCount total: totalCount elapsedMs: elapsedMs finished: isDone [

	| prevSelectedItem targetIdx selSuffix status |
	prevSelectedItem := self selectedRankedMatch ifNotNil: [ :rm | rm item ].
	currentMatches := matches.
	resultsTable items: matches.
	matches isNotEmpty
		ifTrue: [
			targetIdx := 1.
			prevSelectedItem ifNotNil: [
				1 to: matches size do: [ :i |
					(matches at: i) item == prevSelectedItem ifTrue: [ targetIdx := i ] ] ].
			resultsTable selectIndex: targetIdx.
			self updatePreviewFor: (matches at: targetIdx) ]
		ifFalse: [ self updatePreviewFor: nil ].
	selSuffix := selectedSet isEmpty
		             ifTrue: [ '' ]
		             ifFalse: [ '  |  ' , selectedSet size asString , ' marked' ].
	status := matchedCount asString , ' / ' , totalCount asString , '  (' , elapsedMs asString , ' ms' , (isDone ifTrue: [ '' ] ifFalse: [ '...' ]) , ')' , selSuffix.
	statsLabel label: status
]
