# Tokamak Office: how it is made

A word processor (Writer), a spreadsheet (Calc) and presentations (Impress) in one Kirigami
application, on LibreOffice's engine through LibreOfficeKit (LOK). Drawing is left to Plasma Studio.

Look: the mockups in `~/kde/plasma-mockups/mockups/apps/office/` (pictures in
`~/kde/plasma-mockups/renders-tokamak-2x/apps/office/{writer,calc,impress}{,-dark}.png`), with
**Plasma Studio's** (`~/Projects/plasma-studio`) components, wording and behaviour wherever it has the
same thing: settings rows, joined buttons, draggable value boxes, colour picker, sections of a side
panel, document tabs, welcome screen, Settings window, keymap, notifications, question dialogs,
menus, tooltips, footer. Shared QML is copied from there under the same file name and kept as close to
the original as possible, so a fix can go both ways.

## Rules

- **Pages change in `Office.PageStack`**, the rows of the toolbar, the panels, the sheets and the documents too: never in a `SwipeView`, a `StackLayout`
  or with an animation of their own. It is a `StackView`, so the style moves them. What changes inside a page (a sheet, a view) goes through its `change()`.
- **What is empty says so with a `Kirigami.PlaceholderMessage`** with an icon; only in a popup, where nothing matches, without.
  A header is a `ToolBar`, and the window follows when it is dragged. All rules on one page: `~/kde/work/materials/RULES.md`.
- **The style draws everything.** On Tokamak that is Union (`org.kde.union`) with the `tokamak` theme, on others whatever is set;
  `tools/stage.sh` shows both. See "The style" below before making anything that has a surface, a border or a highlight.
- Menu bar: none. The command tabs replace it. Everything LibreOffice can do that has no button is
  still reachable from **Find a command** (all of LibreOffice's commands, by their own names).
- Texts in `i18n()`, KDE HIG capitalisation (Title Case for buttons, menus and tabs; sentence case for labels).
- Plain words. No "coming soon", no notes about what is missing, no jokes.
- C++17, 4 spaces, comments only where they say why. QML ids and names as in Plasma Studio.
- REUSE headers: `SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>`, GPL-2.0-or-later.
- No mention of AI anywhere in the repository or in commits. Nothing is pushed.

## The style

The materials are the style's, and it gives them only to its own elements: frost to the title bar with the header and the
footer that touch it (one stretch) and to popups, pastel to the body, wells to fields and frames, light under the pointer
to what can be pressed, the veil around a popup that has the focus. So:

- Never a `Rectangle` for a surface, a border, a highlight or a separator. `Frame`, `Pane`, `ItemDelegate { highlighted }`,
  `ToolButton { checked }`, `Kirigami.Separator`, `Kirigami.ListSectionHeader`, `Kirigami.Badge`, `Switch`, `SpinBox`, `ComboBox`.
  What is drawn by hand is content: a paper, a swatch, a chart, a sheet's cells.
- Never a `background:` of your own on a control, nor a `Page` with one: the window's is behind. A popup keeps the style's
  `background`, `enter` and `exit`, or it is no window and has neither frost nor veil.
- Paddings and heights are the style's. Never set `leftPadding` or a height to make things line up: find out what is off.
  What is placed by us is spaced with `Kirigami.Units.smallSpacing` (4) and `largeSpacing` (8), panels with `SettingStyle.panelMargin` (12).
- Text on a highlighted row is a `Label`, which takes the right colour; what is less important has `opacity: 0.7`. Muted labels are `MutedLabel`.
- What floats over the document (find bar, comments) is a `FloatingSurface`. The area behind a document is a `Pane` of the View set, as in `DocumentArea`.
- **A popup is a window of its own.** Its items are not `visible` while it is shut: never bind a size to that. It has no size before `opened`.
  It takes the keyboard on Wayland: a list for a field that is typed in has `focus: false` and the keys come back to the field
  (see `CommandPopup`), whose `activeFocus` is false meanwhile. Closing gives the focus back to the field: move it on in `onClosed`.
- A list that goes on while its field is typed in, input method too, is a `ToolTip`: its window takes no keyboard (`CompletionPopup`,
  which has its keys given to it by the field). Qt gives the focus back to the page as one closes: `HintFocus` in `app/main.cpp` keeps that from happening.
- A `Kirigami.SearchField` takes Ctrl+F by itself: `focusSequences: []`.
- Something wrong in the style is mended in the style (`~/kde/work/materials/src/union`), not worked around here.

## Processes

    tokamak-office (Qt Quick)  ──socket──►  tokamak-office-engine (one per document, QtCore + LOK)
                              ◄─shared memory: tiles─

- One engine process per document, plus one spare kept started, so a document opens at once. An engine
  that crashes takes only its document: the window offers it again from its autosave.
- The window never calls LOK, so it never waits for it. Everything is a message; answers come back.
- `shared/Protocol.h` has the messages (CBOR arrays, length first). `engine/` runs them: a reader thread
  queues them, the main thread runs them, input and commands before tiles. LOK runs its own main loop thread
  and calls back from it.
- Every engine has a profile folder of its own, thrown away with it; the user's dictionary lives in
  the application's data folder and is linked into it.

## Where things are

| Folder | What |
|---|---|
| `engine/`, `shared/Protocol.h` | The process LibreOffice runs in, and the messages. |
| `helpers/` | C++, one folder a subject. Every type with `QML_ELEMENT` is in the QML module `Office`. |
| `helpers/engine/` | `OfficeDocument` (one open document: load, save, states, parts, comments), `OfficeCommand` (one `.uno:` command: `enabled`, `checked`, `value`, `trigger(args)`), `CommandCatalog` (every command LibreOffice has: label, tip, key), `FileFormats`, `ClipboardBridge`. |
| `helpers/view/` | `DocumentView`: tiles, scrolling, zoom, pointer, keys, input method, selection, drops. |
| `views/App/` | The window: document tabs, welcome screen, File menu, finding a command. |
| `views/Editor/` | One document: `DocumentEditor` → `EditorHeader` + the row of the current tab + the editor of its kind + its footer. `DocumentArea` is the view with what moves over it. |
| `views/Commands/` | The controls of the rows and menus. |
| `views/Writer/`, `views/Calc/`, `views/Impress/` | The editor of each kind, its rows of commands, its panels. |
| `helpers/impress/show/`, `views/Slideshow/` | The slide show: see "What moves on a slide". |
| `helpers/calc/` | `SheetGeometry` (where columns and rows are), `SheetHeader` (their names, groups and sizes). |
| `views/Objects/` | Rows of commands for a selected table, picture, shape: shared by the kinds. |
| `views/Dialogs/` | LibreOffice's dialogs, drawn with our controls. |
| `views/Common/`, `views/Controls/` | From Plasma Studio, plus `PanelSection` and `SidePanel`. |
| `tests/` | `test_NAME.cpp`, each one a test; `Bench.h` helps. |

CMake finds the files by itself. In QML everything of ours is `import Office as Office` and
`Office.Name`, whatever the folder; file names are unique across folders.

## What is shared

- **`Office.Editing.document` / `.view` / `.editor`** give, to any item inside an editor (its menus and
  popups too), the document, its `DocumentView` and its `DocumentEditor`. Pass none of them down.
- **`Office.CommandButton { command: "Bold" }`** is all a button needs: icon (`CommandIcons`), label,
  tooltip with key, enabled, checked come from the command. `labelled: true` shows the words, `arguments`
  goes with the command, `run: () => …` does something else. `CommandEntry` is the same in a `Menu`,
  `CommandMenuButton { popup: Component }` opens something under it (`split: true`: a button and an arrow).
  `CommandRow` lays a tab out and puts what does not fit behind a button; `CommandSeparator` between groups.
  `state(command)` as an object: a bare `Office.OfficeCommand { document: Office.Editing.document; name: "FontHeight" }`.
- Also in `views/Commands/`: `FontNameBox`, `FontSizeBox`, `ColorCommandButton { command; noneText }` (split, its icon wears the last colour),
  `ColorPalette`, `TablePicker`, `CommandMenu { commands: ["A", "", "B"] }`. In `views/Objects/` the rows of what may be
  selected in any kind of document: `TableRow`, `ImageRow`, `ShapeRow`. In `views/Editor/`: `EditorFooter` with `FooterStatus`
  and views, `ZoomControl`, `CommentThreads`/`CommentCard`/`CommentField`, `FindBar`. In panels, lengths are `LengthField` (1/100 mm in, the user's unit shown).
  A formula of LibreOffice Math is written in `FormulaRow`, with the `script` that finds it (`writer`, `math`).
- What the kind's editor does itself instead of LibreOffice is in its `own: ({ InsertAnnotation: () => … })`, wherever the command is given.
- The kind's editor has `tabs: [{ id, text, row: Component }]`, `contextTabs` (of what is selected),
  `footer`, `trailing` (end of the header), `view`, `panels`.
- **Its body is an `Office.EditorPanels`**: the document in the middle, panels at either side that open and close from the
  toggles in the footer, as Plasma Studio's do. Never give a panel a close button of its own, nor put one there by hand.
  `readonly property alias panels: frame` and `EditorPanels { id: frame; name: "writer"; leftPanels: [Office.EditorPanel { name: "outline"; text: i18n("Outline"); icon: "view-list-tree"; description: i18n("…"); OutlinePanel {} }]; rightPanels: […]; Office.DocumentArea {…} }`
  `Office.EditorFooter` makes the toggles by itself. What is open and how wide is remembered.
  `panels.show(name)` opens one. One panel a side shows at a time. The settings panel at the right is `name: "format"; text: i18n("Format"); icon: "configure"`.
- `Office.FooterTabs { model: [{ text, icon, tip }]; current; onActivated }`: tabs in the footer that join the body (sheets, views).
- `Office.SidePanel { Office.PanelSection { title; name; Office.SettingRow { label; control } } }`.
- `SwitchSetting` (words left, switch right), `ChoiceControl` (joined buttons, a combo box where they don't fit), `OptionsCombo`,
  `DraggableValueBox` (a `SpinBox` that can be dragged, with its unit), `JoinedButtons`, `SearchPopup` (a list with a search field,
  below a combo box), `CompletionPopup`, `Popover`, `MiniButton`, `MenuEntry` and `CommandEntry` (their keys where the style has them).
- Keys of an editor: `EditorKey { action: "edit.find"; onTriggered: … }`, with the action in the `Keymap`.
- `PagesFrame` is a window of pages (the welcome screen, Settings). A page with pictures that keep their shape scrolls in a `SteadyScrollView`:
  in a plain one the bar comes and goes without end. `FormDialog` (a form, Return takes `lead`), `QuestionDialog` (answers as buttons),
  `ConfirmDialog` and `SaveNameDialog` are the dialogs of the window, made when asked for by a `DialogLoader`.
- Messages (`NotificationArea`) make room for themselves over the document, never on it: at most two, the older ones folded into one.
- A list of thousands gets its `model` only once its page is shown: without a height it would make every row.
- What LibreOfficeKit writes wrongly (values with options, a password in Office's formats) goes through `files.store` in `engine/scripts/`.
- Requests to the engine keep their order: a command sees what was typed before it, a question what the command did.
- Lengths and places are in twips (1440 an inch) in `OfficeDocument`; `DocumentView.toView()` and `toDocument()` convert.

## LibreOffice's own objects

What LibreOfficeKit has no word for is a function in `engine/scripts/*.mjs`: JavaScript that runs in the engine and
sees LibreOffice's API (UNO) as its macros do. `import { document, controller, undoable, read, struct, service, dispatch } from "uno.mjs"`,
then `controller().ViewCursor.ParaTopMargin = 200`, `for (const sheet of document().Sheets)`, `sheet.getCellRangeByName("A1:B2").Formula`…;
enumeration values are names, structs plain objects, lengths there 1/100 mm. What it returns goes back as JSON.

    Office.Editing.document.call("writer.setParagraph", { ParaTopMargin: 200 }, answer => …)
    Office.OfficeQuery { document: Office.Editing.document; script: "writer.paragraph" }   // .value, kept fresh

Wrap changes in `undoable(title, () => …)`. Keep them short: the document waits for them. What LibreOffice keeps no step
of Undo for takes `leaveStep(title, () => …, () => …)`, whose functions find their objects anew, or `step` with calls to objects.
Not all it says it undoes comes back: `undoPutsEverythingBack` in `tests/test_calc.cpp` has a line for each change.
`build/bin/ask FILE '@writer.paragraph {…}'` tries one. API reference: api.libreoffice.org.

## A sheet

- `DocumentView` draws the cells LibreOffice paints, and over them the cursor, the selection, what is copied, the cells of the formula being
  written and the fill handle. `SheetGrid` puts the `SheetHeader`s around it, and gives LibreOffice the colors of the window (`calc.setColors`).
- A sheet from right to left comes as in a mirror: `view.sheet.mirrored` turns it, and every place in it, the right way round.
- The formula line (`FormulaBar`) holds no text of its own: keys go to LibreOffice, which says what it then has. `FormulaHelp` has the list of
  functions and the arguments of the one being written.
- A press on the fill handle reaches LibreOffice only once the pointer moves; before that it would fill from where it filled last.
- `PageBreaks` shows and moves the pages over the cells, from `pages.breaks`; `CellComments` the comments; `SheetTabs` the sheets.
- `calc.mjs` has cells and sheets, `rules.mjs` conditional formatting, `pages.mjs` printing, `borders.mjs` lines, `scenarios.mjs`, `math.mjs`.

## What moves on a slide

LibreOffice says what a slide is made of and what moves on it; all of it is drawn by us, on the graphics card.

- `ShowDeck` asks for a slide (`show.mjs`, and LibreOffice's `RenderSlide` for its layers) and keeps it as a `ShowSlide`:
  a picture for each thing that moves, and its `Timeline`. A text that goes word by word or letter by letter is cut up by `Letters`.
- `Timeline` keeps no time: asked for so many steps and seconds, it always says the same. `SlidePlay` is a slide at a step and a time,
  `SlideCanvas` paints it, `SlideShow` is the whole show: which slide comes, what a click does, when it goes on by itself.
- `Presenter.qml` has the windows of a show and what each key does; `ShowSurface` is the slide with the pointer, the pen and the laser,
  `PresenterConsole` what the one who presents sees. `ShowMedia` plays the videos and sounds: the engine has no screen, nor sound.
- The editor plays effects and transitions on the slide with the same parts (`SlidePreviewer`, `TransitionPreview`).
- Transitions are the shaders in `resources/shaders/`; `TransitionLook` says which one draws which of LibreOffice's.
- `animations.mjs` reads and changes the effects, `SlideAnimations.qml` is what the tab, the panel and the marks on the slide share.

## Trying it

    tools/build.sh                     compiles, printing only what went wrong
    tools/test.sh [-R name]            the tests
    tools/stage.sh start               a headless screen of its own (STAGE=name for another one)
    tools/try.sh PICTURE.png --writer  builds, runs there, takes a picture
    tools/stage.sh do click 300 200    pointer and keys; `stage.sh` alone says what there is
    build/bin/ask writer '?.uno:StyleApply' '.uno:Bold' '=.uno:Bold'    what LibreOffice answers (tests/ask.cpp)
    TRACE=1 tools/stage.sh run FILE    prints everything LibreOffice says (`stage.sh log 200`)

## Dialogs

LibreOffice describes its dialogs as JSON (LOK "JSDialog"): `views/Dialogs/` draws them with our own
controls, so Paragraph, Character, Page Style, Format Cells, Functions and the rest are all there and look like
the application. A dialog with no such description comes as a picture and takes pointer and key events.
A list LibreOffice opens from one (what a filter does, the choices of a menu) is `DialogChoices` in an `OfficePopup`, a window beside its command.

- `helpers/dialogs/`: `DialogModel` has a `DialogWindow` for each that is open (dialog, question, popup, menu, picture) with its tree of
  `DialogControl`s, which take LibreOffice's updates and tell it what is done; `DialogPictures` puts what it draws itself in the desktop's colours.
  `DialogHost` shows them, `DialogItem` picks the control for each. LibreOffice says something back of all it is told, often late: a field keeps
  what is typed until that is over. Of a set of radio buttons the one that goes off is told first, as some dialogs only have one of them in hand.
- What it cannot ask through LibreOfficeKit it asks us: for files `FilePicker` (engine) and `DocumentFiles`, for a colour of any kind `ColorAnswer`.
  Functions of its own that LibreOfficeKit has no word for are found with `officeFunction` (`engine/OfficeLibrary.h`); with one of them dialogs
  open from dialogs, which LibreOfficeKit otherwise cancels in slides.
- Where its dialog is missing or no good there is ours: an `AnswerWindow` (`HeadingNumbering`, `ColorWindow`) with a function of `engine/scripts/`,
  opened from `own`. A colour command run by name asks for its colour (`ofColor` in `DocumentEditor`).
- Find a Command lists what LibreOffice says it would take now (`settings.commandStates`), the rest last, and not what is of no use here at all:
  `isLeftOut` in `CommandFinder.cpp`, by name and with the reason. A command with an entry in `own` is always there.
- `build/bin/hands text|FILE` (`tests/hands.cpp`) opens a document with its editor and does what lines of text say: commands, clicks and keys in
  dialogs, pictures of them, what they are made of. `LIVE=1` takes the QML from `views/` as it is, without building.
