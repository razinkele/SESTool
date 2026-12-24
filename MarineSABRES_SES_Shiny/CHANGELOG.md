# Changelog

All notable changes to the MarineSABRES SES Toolbox will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [1.37.24] - 2026-12-24

### Fixed
- **Reports show the picture of the causal loop diagram in HTML, PDF and Word.** Since 1.37.21 the live app wrote the diagram's heading and description but left the picture out (user report 2026-12-22). The PowerPoint report already had it.
- **Projects made with the AI assistant's template before its links were fixed get those links back when loaded.** Links the assistant had saved under the older matrix names are rebuilt in the diagram, and a message says how many were restored. Projects from ISA Data Entry are not changed by this.

## [1.37.23] - 2026-12-23

### Fixed
- **Loading an older project (or the bundled example) keeps all its links.** Matrices stored in the older layout (under the reverse name, keyed by element names) are converted when the project loads. Before, saving an exercise after loading such a project kept only one link per element, and loops through the others were no longer found. The converted matrix is the truth: each element's "Linked to" lists exactly its links, and the example opens without a sign dialog.
- **Exercise 6 keeps Goods & Benefits → Drivers links made in the matrix table.** Saving Exercise 6 rebuilt that matrix from the loop list alone. A sign or strength you changed in the table now stays; a pair cleared there and added again in Exercise 6 is saved.
- **Sign dialog: the strength choice fits its text at large browser font sizes,** and the row wraps instead of running past the dialog.

## [1.37.22] - 2026-12-22

### Fixed
- **ISA Data Entry: the Adjacency Matrix Review table shows a matrix from an older project as it was stored.** Since 1.37.21 such a matrix could be shown with empty rows first, and editing a cell there could hide links in the diagram.
- **Sign dialog: the chosen strength is shown in full.** In 1.37.21 its text could be cut off.

## [1.37.21] - 2026-12-21

### Added
- **ISA Data Entry and Import Data: choose the strength of a link when you approve its sign.** The "choose the sign" dialog has a Weak / Medium / Strong choice on every row (user suggestion 2026-12-21).
- **Reports now include the case information from ISA Data Entry, Exercise 0**: case study name, description, geographic and temporal scope, welfare impacts and key stakeholders, as far as they were filled in. HTML, PDF and Word reports show it in the Project Overview; the PowerPoint report gets a Case Study slide (user suggestion 2026-12-21).

### Changed
- **ISA Data Entry: the element tables say where links are edited**, and the Adjacency Matrix Review table explains how to edit a cell. That table now has a cell for every pair of elements, so a first link between two categories can be entered there, and a link added or removed in it also shows in the element's link column (user report 2026-12-21).

### Fixed
- **Loop Detection, Leverage Points and Decision Lens now always analyse the model as it is now.** After a connection was added or changed in the SES Visualization editor, they could still work on the model from before the edit. A new Goods & Benefits → Drivers link, for example, was not seen, and Loop Detection said "No feedback loops detected" (user feedback 2026-12-21).
- **Loop Detection no longer reports "No feedback loops" when it could not search the whole model.** A large, densely linked group of elements is left out of the search to keep it from hanging; the page now says the search is incomplete instead.
- **SES Visualization: an element renamed in ISA Data Entry is now renamed in the diagram every time.** The diagram could keep the old name, most often from the second rename on. A renamed or newly added Response now also reaches the diagram (user feedback 2026-12-21).
- **Saving an exercise no longer resets link strengths to Medium.** A link keeps the strength it has, whether chosen in the dialog or loaded from a template or a file.
- **Reports: the Causal Loop Diagram section now shows a picture of the diagram** (HTML, PDF and Word). Before, it listed only the numbers of elements and links. The picture is the layered diagram that the PowerPoint report already had (user feedback 2026-12-21).
- **Reports: a project without a causal loop diagram no longer stops the HTML, PDF and Word report** with "object 'nodes' not found".
- **Reports: special characters in element names and other user text are shown as typed** in HTML, PDF and Word reports (for example `*`, `_` and `#` were read as formatting).
- **PowerPoint report: the summary slide shows the project's name** instead of "Unnamed Project".

## [1.37.20] - 2026-12-21

### Fixed
- **Export page: Excel and CSV data export works again when the CLD is included.** It stopped with "default method not implemented for type 'list'". Columns that hold several values per connection, such as the dash pattern of delayed links, are now written as text, for example `10, 5` (user feedback 2026-12-21).
- **Export page: the network can be downloaded as PNG, SVG or PDF again.** It stopped with "Bad vertex shapes: triangle, dot, diamond, hexagon, image, triangleDown". In these image files the elements are drawn as circles, or squares for Ecosystem Services, and the element types are told apart by colour; the app and the HTML export keep the usual shapes (user feedback 2026-12-21).

## [1.37.19] - 2026-12-21

### Changed
- **Release notes: the 1.37.17 entry on the network highlight is corrected.** The CLD, the graphical SES view, the leverage network and the HTML exports highlight on hover; the loop and simplification networks highlight on click.
- **Deploys now wait until nobody is using the app.** A deploy restarts the app, and a page that was open then could no longer save or download (user feedback 2026-12-17). The deploy script now checks for open sessions first.

## [1.37.18] - 2026-12-18

### Fixed
- **Loop Detection: an empty "Max loop length" or "Max cycles" box no longer stops detection with an error.** The default (8 or 500) is used instead, and typed values outside the allowed range are brought back into it.
- **Loop Detection: when no loops are found, the page says which links close a loop**, for example Goods & Benefits → Drivers (Exercise 6) or Goods & Benefits → Responses. Links from Responses only to Activities or Pressures do not close one (user feedback 2026-12-16).
- **Loop Detection: a search that finds no loops clears the results of the previous search.** Before, the loop table, charts and loop list kept showing the earlier loops while the status said none were found.
- **Analysis pages: tables, charts and network diagrams with nothing to show yet stay blank instead of showing an empty red "Error:" box** (Loop Detection, Leverage Points and Network Metrics). The error boxes now appear only for real errors.

## [1.37.17] - 2026-12-17

### Fixed
- **Network views: hovering an element highlights exactly what it is connected to.** The elements that affect it and the ones it affects are highlighted, one step each way, and every connection to a greyed-out element is greyed too. Before, arrows from a neighbour to unrelated elements stayed coloured and some unrelated elements kept their labels, so the highlight looked inconsistent (user feedback 2026-12-10). On hover in the CLD, the graphical SES view, the leverage network and the HTML network exports; on click in the loop and simplification networks, which highlight on click only. Elements that are greyed out no longer show their labels while the highlight is on.
- **ISA Data Entry: Exercise 0 shows the loaded project's case information.** After loading a saved project the case study name, description, scope and stakeholders were kept but the form showed empty fields, so it looked as if nothing had been saved. The form now shows the saved values, or the project's own name and site when Exercise 0 was never filled in (user feedback 2026-12-14).
- **ISA Data Entry, Exercise 6: the loop-closure diagram is drawn.** It showed only a placeholder. It now shows the links from Goods & Benefits back to Drivers, coloured by effect (+/-) and drawn thicker for stronger links (user feedback 2026-12-16).
- **Network views: Drivers keep their octagon shape when another element is highlighted.** Greyed-out Drivers turned into squares; they now stay octagons and are drawn faded (user feedback 2026-12-16).
- **Network views: scrolling over the legend no longer zooms it.** The mouse wheel over the legend enlarged it instead of the network (user feedback 2026-12-16).
- **CLD, hierarchical layout: element labels no longer run into each other.** Elements on the same level are spaced further apart. Large networks therefore start a little more zoomed out (user feedback 2026-12-16).

### Added
- **ISA Data Entry: elements loaded from a project or an Excel file can be edited and deleted.** Double-click a cell in a "Current ..." table to correct a name, type or description, then click outside the cell to save; select rows and use "Delete selected" to remove elements together with their connections. ID and link columns stay fixed: links are changed in the forms or the connection matrix (user feedback 2026-12-10, 2026-12-14).
- **Connections can be marked context-dependent.** In the CLD edit-connection dialog, tick 'Context-dependent sign' for a link whose effect may reverse with the situation. The link keeps its + or - sign for all analyses; its label shows `+*` or `-*`, and a selected loop that runs through it says so (user feedback 2026-12-14).

## [1.37.16] - 2026-12-08

### Fixed
- **New Project no longer ends the session.** Confirming New Project closed the user's session: the BOT (behaviour over time) page tried to count rows in the new project's BOT data, which is not a table, and the error stopped the session.
- BOT page, "Use ISA data": switching to a project without BOT data now clears a series that came from the previous project. Points added by hand or from a CSV are kept.
- BOT page: a possible endless loop on BOT data with years out of order is removed. No in-app path was found that could trigger it.

## [1.37.15] - 2026-12-07

### Changed
- **Intervention analysis, Quick compare: the comparison now treats each intervention as a lasting measure** (WP3 tool review #23). The page shows the change each element settles at while the measure stays in place, compared with no measure, labelled Increase, Decrease or No measurable change. Before, it compared the end of a one-off pulse, whose values faded towards 0 or grew until the simulation stopped, so the table could show 0 for every element.
- For each affected element you now choose whether the measure increases or decreases it, and how strongly (weak, medium or strong, the same scale as links). The result is the same on every run.
- **Removed:** the indicator, effect-range and iterations inputs. They have no role in the new calculation.
- Models whose values would grow without limit (most real project models) are first scaled down by one factor, and the page says so. An element whose direction changes with that factor is marked "Depends on link strengths".
- **Results differ from 1.37.14**, by design.

## [1.37.14] - 2026-12-07

### Added
- Intervention analysis: an (i) icon next to each of the 5 design inputs explains it. Hover to see it, or click, tap or press Enter to show it under the label (WP3 tool review #22).
- After "Add Intervention", a note names each saved intervention that is not in the results yet and says to click "Run Comparison" (WP3 #23, partly).

### Fixed
- Running a comparison no longer clears the design form.
- When one intervention fails and another succeeds, the error message now stays next to the results.

### Known issue
- WP3 #23 is only partly addressed. For most models the comparison's values fade towards 0 or grow until the simulation stops, so the table can show 0 for every element. A change to how the comparison works is being prepared.

## [1.37.13] - 2026-12-07

### Fixed
- Boolean analysis, Stability summary: the card's explanation was missing in every language (it showed a raw key). It now says in one plain sentence what the result means and what to look at (WP3 tool review: "What is Laplacian stability and what do I do with it?").
- The sentence is based on a new **structural connectivity** value (all links counted once, ignoring direction and sign), shown on the card. The previous Fiedler-based reading changed with the direction and confidence options for the same model.
- **"Connected Components" now counts the separate parts of the network.** It used to show the number of zero Laplacian eigenvalues, which is higher for directed, signed models: the Fisheries template showed 4 but is one connected network, and now shows 1. Existing models may show a smaller number than before.

## [1.37.12] - 2026-12-06

### Fixed
- Reports: for projects built from a template or imported from Excel, the "DAPSI(W)R(M) Elements" section said "No elements have been entered yet" although the summary counted the elements. It now lists them (the section only recognised the lower-case "name" column).
- AI assistant: at the default (beginner) level, the Getting Started pre-selection could fill the whole limit of 3 elements, so the first suggestion the user picked was refused. It now leaves one slot free.

## [1.37.11] - 2026-12-06

### Added
- Getting Started answers (role, needs, sectors, risks, topics) are saved in the project and restored when it is opened; Start over removes them.
- AI assistant: suggestions that match your Getting Started answers are shown first and pre-selected on the main issue, Drivers and Activities steps (once, and only when the step is still empty). A notice offers "Clear pre-selection" (WP3 tool review: the same information was entered twice).
- Reports: the Executive Summary opens with an "About this report" paragraph explaining the report, naming only the sections it contains (WP3 tool review).

### Fixed
- Create SES page: the three "Need help choosing?" tips were half English in every other language (e.g. "Πρότυπα to jumpstart your analysis"). They are now fully translated.

### Changed
- Internal: removed the unused Word report builder (no visible change).
- Correction to 1.37.10: its Word report line described a fix users could not see; see that entry.

## [1.37.10] - 2026-12-06

### Fixed
- ~~Word report loop count~~ — correction (1.37.11): this entry was wrong. The Word button has used the same builder as the HTML and PDF reports since October 2026, and its loop count was already correct; the change touched an unused function, removed in 1.37.11.
- PIMS Stakeholders: four drop-down options showed unrelated text in every language. "Multiple" (Primary Sector) read "Select all that apply…", which suggested a multi-select; "Inform" read "How often a node lies on the shortest path…"; "Workshop" and "Industry" had similar mistakes. They now show their own labels (WP3 tool review).
- Getting Started: the steps read Role, Need, Context, Topic instead of "EP0: Role"…"EP4: Topic", the headings drop "Entry Point N:", and the button reads "Continue" instead of "Continue to EP1". The Standard Entry Activities form and the stakeholder grid label a sector "Sector", not "EP2: Activity Sectors" (WP3 tool review).
- Getting Started: choosing two or more roles stopped the tool recommendations with an error, and educators/researchers and eNGO workers never got the tools meant for them. Both are fixed.
- Data export: the "responses" component was always empty. It now exports the response measures, impacts and milestones.
- Greek: 86 strings that were half English (for example "Απέτυχε to save to local folder") or copied from English are translated.
- Lithuanian: Drivers is "Veiksniai" everywhere (it was also "Varikliai", "Varomosios jėgos", and "Vairuotojai", meaning car drivers), in the interface and the ISA guide.

### Changed
- PIMS: the empty "Resources & Risks", "Data management" and "Evaluation" pages are hidden from the menu until they have content (WP3 tool review). The complete user guide lists the four PIMS pages.

## [1.37.9] - 2026-12-06

### Fixed
- Standard Entry, Exercise 6: the form now shows the Goods & Benefits box before the Driver box, so it reads in the direction the link is saved and drawn (Goods & Benefits → Driver). Links already saved are unchanged.
- Exercise 6 heading, purpose, instruction and help, the Responses purpose and the ISA guide (all 9 languages), and the complete user guide, describe the link as Goods & Benefits → Drivers. The Greek purpose, sub-heading and instruction were half English and are now fully translated.

### Changed
- Internal: removed an unused "Approve all" handler from the AI assistant (no visible change).

## [1.37.8] - 2026-12-06

### Fixed
- AI assistant: in the connection review, links from a template, a reopened project or an earlier review are shown as approved (the panel listed them as pending, with "0 Approved", though they were already counted and saved as approved).

## [1.37.7] - 2026-12-06

### Fixed
- Standard Entry, Exercise 6: the loop connections table shows each link as Goods & Benefits → Driver, the direction it is saved in and drawn in the diagram (it read Driver → Goods & Benefits).

## [1.37.6] - 2026-12-05

### Fixed
- AI assistant: adding an element and going through the connection review again cleared every approved connection, so the next Save deleted the project's links (for a Standard Entry project, every link not approved again). Approved connections whose two elements remain are now kept, matched by name, and the warning says how many were kept; only new suggestions wait for review.
- AI assistant: after loading a template or reopening a project, Back and Finish with nothing changed no longer suggest the connections again.
- AI assistant: the "Approved connections" list shows the element names of links that came from a template (they were blank).

## [1.37.5] - 2026-12-05

### Added
- Sign dialog (Standard Entry and Import Data): each link has a "Remove this link" box. A removed link is left out and unticked from its Linked-to list (feedback P42).
- Standard Entry: Exercise 0 has a line under its heading explaining that it sets the context (feedback P31).

### Fixed
- AI assistant: Save merges the assistant's changes into the project instead of rewriting it. Elements are matched by name; Stakeholder, Importance, Trend, Type, Mechanism, IDs and links made in Standard Entry are kept, and only what changed in the assistant is written. This fixes the known issue of 1.37.3 and 1.37.4. The first Save of a model built in the assistant, and the first Save after Start over, still write the whole model. Renaming an element in the assistant counts as removing it and adding a new one.
- AI assistant: saving part-way no longer jumps to the last step, suggestions still waiting for review survive a Save, and responses saved by the assistant get IDs (Standard Entry no longer reports "IDs repaired" for them).
- Connection review: when the list of suggested connections changes, the last Approve or Reject click is no longer replayed onto whichever connection now has that row number.
- Model simplification: no stray "NULL" under the "no simplification yet" text.

## [1.37.4] - 2026-12-05

### Added
- Standard Entry, loop connections table: rows show element codes with names ("D001: Food security -> GB001: Fish catch") and translated effect, strength and confidence, and selected connections can be deleted (feedback P43, P44).
- Network metrics: each centrality metric states its score range, and the table shades scores by size. Each network simplification method has a plain explanation, with a glossary on the removed-elements tab (feedback P47, P48).
- Standard Entry: the Mechanism fields of Exercises 2a and 2b say what to write (feedback P34).

### Changed
- Standard Entry: exercise instructions are written in plain words instead of references to Excel columns (feedback P35, P40).
- Standard Entry: each exercise's Add button sits below its entry boxes (feedback P36).

### Fixed
- Network diagram PNG downloads are sharp and include the element labels (feedback P49).
- Standard Entry: the loop table's Effect column was headed "Climate change effects on marine ecosystems" (feedback P45).
- AI assistant: an assistant with no changes of its own now reloads the project when Standard Entry saves, so a later Save in the assistant no longer writes its old copy over that work.
- Feedback: reports record the page the user was on; every report so far logged "TRUE" or "FALSE".

### Known issue
- After a change in the AI assistant, its Save still rewrites the element tables in the assistant's format (Stakeholder, Importance, Trend, Type and Mechanism are lost). Save in Standard Entry when you work there.

## [1.37.3] - 2026-12-05

### Fixed
- AI assistant: the assistant runs in every session, opened or not, and copies a project with elements into itself. That copy triggered its one-time auto-save, which rewrote every element table in the assistant's format and rebuilt the connection matrices. The first Standard Entry save of a session, and every reload of an existing project, lost Stakeholder, Importance, Trend, the chosen Type and the Exercise 2a Mechanism, and the matrices were re-keyed by element name. A project the assistant only loaded is no longer saved back (feedback P33).
- AI assistant: pressing Save right after the assistant loaded a project, with nothing changed there, did the same rewrite. Save now writes nothing in that case and says so. Once anything changes in the assistant, Save saves as before.

### Known issue
- After a change in the AI assistant, its Save still rewrites the element tables in the assistant's format, and it writes the copy the assistant took when it loaded the project, so Standard Entry work done since then is replaced. Save in Standard Entry instead when you work there.

## [1.37.2] - 2026-12-05

### Added
- SES Models library: the Martinique DA model (27 elements, 31 connections), with its source workbook and the script that builds it (`scripts/build_martinique_model.R`).
- AI assistant: the connection review step has a Back button. Coming back with the same elements keeps the suggested connections, their amendments and the approvals (D6.2 #16).

### Fixed
- Standard Entry: auto-save stored only Exercise 1 (Goods & Benefits). Later exercises reached the project but never triggered a save, so a recovered or reloaded session came back with Goods & Benefits only. Every save now triggers the auto-save (feedback P46, P38).
- Standard Entry: open "Linked to" fields kept their old choices when the exercise they point at changed. A renamed element kept its old name there, and a Pressure added before Exercise 2b was saved offered no MPFs. The fields now refresh, and ticks follow the element under its new name (feedback P41, P37).
- AI assistant: when the elements changed after the connection review, old approvals could point at different connections in the regenerated list. They are now cleared with the list, and the assistant says so. Back also closes an open "Other" text box that hid the step's buttons (D6.2 #16).
- CLD: links stored in a reverse-named adjacency matrix were left out of the diagram (3 of the Martinique model's 31 links).
- SES Models library: the load confirmation dialog sat under the page backdrop and could not be clicked; it is now a standard dialog.
- AI assistant: auto-saving a model loaded from the SES Models library rebuilt its connections from the assistant's own link types and dropped the rest (the Martinique model went from 31 links to 13). Library models now keep their connections, as Excel imports already did.
- CI: the test runner installs libwebp, which the `ragg` package needs to build; without it the docx/pptx report tests could not run.

## [1.37.1] - 2026-11-20

### Changed
- User manual PDFs (English and French) regenerated, so they now include the "Companion tools" section with links to the DA Viewer and the HG&OG tool. They are printed from the HTML manuals with a browser, so their layout differs from the earlier LaTeX-built PDFs (issue #162).

## [1.37.0] - 2026-11-20

### Added
- Dashboard: a "Related Marine SABRES tools" box links to the Demonstration Area Viewer (https://laguna.ku.lt/DA/) and to the LifeWatch ERIC HG&OG tool, the horrendograms & organigrams knowledge graph (https://marinesabres.lifewatch.eu/marine-sabres-graph/), with a short version of LifeWatch's own description of the tool. Each link opens in a new tab and has a short "When to use it" help text, in all 9 languages; the translations are first-pass and should be reviewed by native speakers. The addresses are defined once in `constants.R` (`DSS_COMPANION_TOOLS`) (issue #162).
- The same two tools are linked where users need them: the DA Viewer next to the demonstration-area selector in PIMS project setup and in the Getting Started recommendations; the HG&OG tool in the Governance context (D5.4) tab of Response Measures and in the country step of the AI assistant. The About box lists both (issue #162).
- Guidebook (all 9 languages) and user manual (English and French, Markdown and HTML): a "Companion tools" section describes the DA Viewer and the HG&OG tool and how the HG&OG tool relates to the Toolbox's own governance features (issue #162). The manual PDFs still need to be regenerated.

### Fixed
- README: the Marine-SABRES grant number is 101058956 (it showed 101059482).

## [1.36.3] - 2026-11-18

### Fixed
- CLD: dragging a node saved only that node's position, and because any saved position switched the layout off, a reloaded project placed every other node at random. A drag now saves the position of every node, and saved positions are used only when every node has one; otherwise (for example in projects saved before this version) the selected layout arranges the diagram.
- Leverage analysis: calculating leverage points replaced the project's CLD with the full network, which discarded a simplification saved to the project and every saved node position. The scores are now added to the CLD as it is.
- SES Models library: signed connections that could not be placed in the model (an element type the toolbox does not recognise, two element types that do not form a DAPSIWRM link, or a repeated row) were left out without a message; the Arctic DA model, for example, loaded 20 of its 51 signed connections. A warning now says how many were left out and suggests checking the element types in the model file.

All three were present before 1.36.0.

## [1.36.2] - 2026-11-18

### Fixed
- Templates: loading a template replaced the model but kept the previous CLD (changes made in the CLD editor, a saved simplification). After CLD edits, a reload of the same template could still show the edited diagram, or keep the name of an element added in the editor in place of the template's own. Loading a template, directly or after review, now always rebuilds the CLD from that template, as Import and the SES Models library already did. Present before 1.36.0.

## [1.36.1] - 2026-11-18

### Fixed
- Standard Entry: when a CLD delete removed every element of a type (for example all drivers), Standard Entry kept its old copy of them, and the next Standard Entry save (even of an unrelated exercise) wrote the deleted elements back into the project without their links. The connection matrices then no longer matched the element lists, which showed as a "connection matrix problem" warning. Deleting only some elements of a type was not affected. Present before 1.36.0.

## [1.36.0] - 2026-11-17

### Changed
- Evidenced polarity: a connection's sign (+/-) is now filled in only from evidence; otherwise you choose it before the connection is accepted. This follows the expert review of the framework rules (Gemma Smith, 12 November 2026) and DAPSIWRM framework rules v1.2 ("How Polarity Is Assigned"). Evidence is an exact knowledge-base match that has a source (shown as "from: <citation>"), a sign in a shipped template, a `+`/`-` in an imported file, or your own earlier choice. Synonym matches, keyword heuristics, the rule table's defaults and ML predictions are no longer treated as evidence, and no "typical sign" is suggested. The rule table now decides only which transitions are valid.
  - AI assistant review: a suggestion without evidence shows a two-button sign picker and cannot be approved until you pick one; "Approve all" counts and approves only signed connections; evidenced signs show "from: <citation>" and can be changed.
  - Import (Excel, Kumu, matrices): a sign written at the start of the Label (or of a matrix cell) is kept; other rows must be signed in the import review, and "Direct import" is blocked, with a message pointing to the review, while any row lacks a sign. A sign you change in the review is now kept (it was discarded before). Links that a Standard Entry workbook carries only in its Linked columns have no sign, so a "choose signs" dialog opens after loading and the links are added once signed.
  - Standard Entry dialog: saving new links opens a dialog listing them with a sign picker; Cancel leaves them out and unticks them.
  - Graphical creator: ghost suggestions carry an evidenced sign or none; accepting one without a sign asks for it first.
  - CLD editor: an edge you draw asks for its sign before it is added. Saving, editing or deleting in the editor now updates the diagram in place, so Edit Mode (the Add Node / Add Edge toolbar) stays on, including after a layout change, and an edited sign is shown at once with the same styling and tooltip as a loaded link. After an element is deleted, links no longer attach to the wrong element, or to the deleted one, when the diagram is redrawn. Loading a template again after deleting or adding elements in the editor now shows the loaded template instead of the edited diagram, and a simplification saved to the project is kept when the project is saved and loaded again.
  - SES Models library: a model whose connections partly lack a sign (Label "directed" or empty, as in three of the shipped models) loads only its signed connections. The success message counts those, and a warning says how many connections without a sign were left out and that they can be added in CLD Visualization (Edit Mode) or Standard Entry by choosing a sign. A model with no signed connection is not loaded, and the project stays as it was.
  - Review: picks, approvals and swaps belong to the connection set under review. A new set (another file, another template, regenerated suggestions) starts with nothing picked, so a sign chosen for one connection is never carried over to another.
  - Templates: every connection in every shipped template already carries an explicit sign (checked by a test), so the silent `+` fallback in the template loader was removed; a template connection without a sign is now a load error logged with the template name.
  - Saved projects never hold an unsigned connection. Existing saved projects are unchanged and load as before.
  - The Standard Entry import notice "links rebuilt with default values (positive, medium strength)" can no longer occur and was removed with its translations.
  - DAPSIWRM_FRAMEWORK_RULES.md and the user guide now describe this behaviour; the rules document's "being implemented" note is gone.

### Fixed
- Network simplification: "Restore Original Network" no longer disconnects the session, and saving a simplification to the project no longer reports an error after it has succeeded.

### Known limitations
- CLD editor, hierarchical layout: the first link saved in place, or deleting an element in the top row, can re-arrange the diagram, and a node you dragged may move back. Earlier versions redrew the whole diagram after every save, which re-arranged it as well.
- Running Leverage Point Analysis replaces a simplification saved to the project with the full network (as in earlier versions).

## [1.35.6] - 2026-11-13

### Added
- PowerPoint report: graphs. The "CLD Visualization" section, which the PowerPoint report ignored, now adds a network diagram (one row per DAPSI(W)R(M) group, coloured as in the CLD, links coloured by polarity). The loops section adds the Loop Strength, Loop Types and Element Participation charts, and the leverage section adds a top-10 leverage score chart (user suggestion 2026-11-12 "Graphs in the powerpoint report").

### Fixed
- PowerPoint report: the loop slide always said "Total Loops: 2" with 0 reinforcing and 0 balancing (it counted the two parts of the stored loop result); it now counts the detected loops. The executive summaries of the Word and PowerPoint reports had the same miscount ("Feedback Loops: 2"); they now count the detected loops too, and a project with zero detected loops gets its loop slide again.

## [1.35.5] - 2026-11-12

### Fixed
- Card headers: titles in the blue card headers (Dashboard boxes, FAQ, analysis cards) were dark blue on blue; they now take the header's white text (user suggestion 2026-11-12 "Colours of the headlines").
- Loop analysis, Loop Strength chart: the axis stopped at the tick below the longest bar, so the top bars ran past it; it now ends on the first tick above. The legend moved above the chart instead of covering the bottom bar, each bar shows its score, and the Y axis is labelled. The Element Participation chart gets the same axis fix, and the dominance table shows scores to one decimal (33.3, not 33.33333) (user report 2026-11-12 "Table of Loop Strength Analysis").
- Loop analysis, Export: the loop report button said "(PDF)" but downloads a Word document; it now says "(Word)" in all 9 languages (user report 2026-11-12 "Feedback Loop report download").

## [1.35.4] - 2026-11-12

### Fixed
- Knowledge base: second part of the expert's category rulings, following their fuller answers of 2026-11-12, which are recorded in DAPSIWRM_FRAMEWORK_RULES.md.
  - A "Water Framework Directive compliance pressure" Driver that duplicated the WFD Response was removed; a directive belongs to the management framework.
  - "Invasive species monitoring and removal programmes" became "Invasive species removal programmes", because monitoring is not a measure.
  - The link "Overfishing of Eastern Baltic cod → deep-water hypoxia" was removed; its own rationale says the causal direction is the reverse.
  - 1183 connections, all valid DAPSI(W)R(M) transitions.

## [1.35.3] - 2026-11-12

### Fixed
- Loop analysis: the dominance score was described as "based on the centrality of its elements" and loops as "ranked by length, centrality, and element importance", but the score is 100 divided by the number of elements in the loop (user suggestion 2026-11-11 "Not intuitive"). The page and its help now say so, with examples (4 elements = 25, 10 elements = 10), and that the score only ranks loops within one model. "Loop Strength Analysis" now explains its chart.
- Knowledge base and AI-assisted suggestions: first part of a reclassification following a marine-science expert's rulings on the categories questioned in the AI wording feedback (recorded in DAPSIWRM_FRAMEWORK_RULES.md, "Classification Rulings"). Climate change (3 elements) and hypoxia and coastal erosion (3) are now Pressures; 3 policies are Responses instead of Drivers, and a fourth driver that duplicated an existing response was merged into it; a monitoring programme is an Activity; 7 pressures named after the act of discharging now name what is discharged (e.g. "Hypersaline brine from desalination"). The fallback suggestion lists follow the same rules: monitoring is offered under Activities, not Responses or Drivers, and "Hypoxic zones expansion" is no longer offered as a State. All 1185 KB connections are still valid DAPSI(W)R(M) transitions.

### Added
- Dashboard: a "Terms used in this tool" box explains CLD, ISA, PIMS, DAPSI(W)R(M) and leverage point (user suggestion 2026-11-11 "Legend, terminology").
- Leverage analysis: "About Leverage Points" explains in-degree and out-degree (user suggestion 2026-11-11 "About leverage points").
- Connection review: after "Approve all", the page scrolls to the next-category button, or on the last category to the completion message, instead of leaving the user to scroll past every card (user suggestion 2026-11-11 "Automatic scroll-down").

## [1.35.2] - 2026-11-11

### Fixed
- Analysis next steps: the Leverage page's "Response Measures" card did nothing when clicked (user feedback 2026-11-11 "Response measures"). It pointed at Standard Entry instead of Response Measures, and for beginners neither page is in the sidebar, so the app had nothing to switch to; the Loops page's "Network Metrics" card was dead for beginners the same way. The card now opens Response Measures, and next-step cards for pages that are not in the user's sidebar are hidden.
- Connection review (templates, import): at the end it said "click 'Finish & Continue' below", but only the AI assistant has that button (user feedback 2026-11-11 "No button"). It now says "Use the button below to save your model and continue." in all 9 languages.
- AI-assisted SES building: biased and misplaced suggestions (user feedback 2026-10-13 "Ai - assisted SES building problem with some wording", workshop participant).
  - Step 3 asked for the "main issues" and offered activities such as Shipping or Tourism as issues. It now asks which topics or sectors the study is about, in all 9 languages. The reply no longer claims to focus the suggestions.
  - Choosing a fishing topic added fixed, mostly negative lists to later steps (Trawling, Purse seining, Livelihood loss, Fisher income loss…), whatever the habitat. Shipping, energy and mining topics added nothing. These lists are removed, so the chosen topics no longer change the suggestions.
  - Every session showed activities as Drivers ("Maritime transport", "Beach tourism", "Shipping routes"…), and "Marine debris disposal" as an Activity. Both are removed.
  - Similar labels were merged by keeping the shorter one, which replaced specific knowledge-base labels with generic ones. Knowledge-base labels are now always kept.
  - Knowledge-base label wording ("Overfishing of X" pressures and similar) is left for review by a domain expert.
- Browser console: every page opened in a language other than the default logged "Unexpected input value mode: '[object Object]'" (seen since at least April 2026). It came from `shiny.i18n::update_lang()`: the package's language input passes a jQuery event where newer Shiny expects a priority value. The call had no effect in this app (no element used it, and a language switch reloads the page in the new language), so it was removed from the page start and from the language dialog.

## [1.35.1] - 2026-11-10

### Added
- Getting Started: the steps in the "Your Progress" strip are now clickable once reached (user suggestion 2026-11-10 "Interactive buttons"). Clicking Role, Need, Context or Topic goes straight to that step with every answer kept; ticks on the step being left are saved, as with Back. Steps not reached yet stay inactive. Works with the keyboard (Tab, then Enter or Space).

## [1.35.0] - 2026-11-10

### Fixed
- Language switch: every fixed heading, help text and form on the pages (dashboard, PIMS, AI assistant, analysis, export, report, WP5 pages, ...) stayed in English after choosing another language; only the sidebar, Getting Started and pop-ups changed (user feedback 2026-10-13 "German translation incomplete"). The page layout was built once, in English, when the app started. It is now built in the chosen language (the `?language=` the switch reloads with) the first time that language is requested, and kept in memory. The layout is always built outside Shiny's bookmark-restore step, as before, so a bookmark link cannot replay button clicks or leak one visitor's values into the shared layout; bookmarks keep restoring their saved state through the server.

### Changed
- Faster page loads: each module's UI re-sent the whole translation table to the page builder and threw the result away. Removing those calls cuts building a page layout from about 11 s to 3 s (about 17 s to 9 s for the first page after the app starts). Contributor rule changed accordingly: module UI functions must not call `shiny.i18n::usei18n()`; `app.R` includes it once (CLAUDE.md, CONTRIBUTING.md, enforced by `test-i18n-enforcement.R`).

## [1.34.2] - 2026-10-23

### Fixed
- Template page (Review connections): approving a connection still rebuilt the whole review in 1.34.1, so the tabs and cards were replaced and the approved card lost its green state. The header above the review re-read the connection list, which every approval updates (user feedback 2026-10-21 "Bug when approving connections", found in the 1.34.1 live check).

## [1.34.1] - 2026-10-22

### Fixed
- Connection review (AI assistant, templates, import): approving or rejecting a connection rebuilt every category tab and card list, so the list jumped back to the top, the page moved, and a tab clicked during the rebuild could switch back (user feedback 2026-10-21 "Bug when approving connections"). Approving now only updates the card, the counts and the tab badge, and scrolls within the list to the next card. Tooltips on these pages raised a JavaScript error on every update (Bootstrap 4 has no `Tooltip.getInstance`); fixed.
- PIMS project setup: the demonstration-area selector offered only the three DAs (user feedback 2026-10-21 "Only three DA's"). It now lists every case study grouped under its DA: Tuscan Archipelago; Iceland, Greenland and Faroe Islands (Arctic Northeast Atlantic); Azores, Madeira and Canary Islands (Macaronesia). The DA itself stays selectable, so saved projects keep their value, and WP5 governance profiles map each case study to its DA.

## [1.34.0] - 2026-10-21

### Fixed
- Getting Started: the answer options (roles and their typical tasks, basic needs, activity sectors, risks, knowledge topics) stayed in English in every other language, although the headings were translated (user feedback 2026-10-13 "Language error", French and Italian). They are now translated in all 9 languages; the role tooltip also shows its tasks as one line.
- Export Data: the component checkboxes showed raw ids (`metadata`, `pims`, ...), none was ticked by default, and the downloaded file contained no components whatever was ticked, because the labels and values were swapped. Labels are now the translated names and the export includes the ticked components.
- Standard Entry (ISA): the Back/Next buttons did nothing in languages other than English, because they looked tabs up by their English title. Tabs now have fixed ids; the breadcrumb and the Next/Finish button are translated too.
- Dropdown and checkbox options that were written in English in the code are now translated (user feedback 2026-10-13 "German translation incomplete"): Kumu export options, validation steps, behaviour-over-time element types, loop effect and strength, CLD connection polarity, strength, confidence, layout and direction, the loop selector, network-metric choices, report types, and the AI assistant's step title. Options on pages built when the app starts (CLD, network metrics, Export) still show in English until the page itself is built per language.
- German: 79 buttons and labels capitalised the verb as in English ("Daten Exportieren", "Projekt Speichern", "Bericht Vorbereiten"); German lowercases it ("Daten exportieren"). Nominalised verbs keep the capital ("zum Speichern", "automatisches Speichern"). Wording is unchanged except "Von Lokal Laden", now "Lokal laden". A test guards against the pattern returning.

## [1.33.0] - 2026-10-19

### Fixed (AI assistant templates)
- A model started from an AI-assistant template (overfishing, pollution, tourism, climate) had no links in the diagram, however many connections were approved. The templates stored their connections under old matrix names (`a_d`, `p_a`, ...) next to empty current ones, and the diagram reads only the current ones. Connections between two element types now always go to the current matrix, and the templates use the current names. Projects saved before this fix are repaired when they are opened: their links are rebuilt from the AI assistant's saved connection list, and a message says how many were restored.
- AI assistant connection review: "Swap direction" stored the reversed link where the diagram showed it in the original direction or not at all. The reverse of every link type the assistant suggests (e.g. Activity → Driver) is not a valid DAPSIWRM link, so such a swap now leaves the connection out, and the user is told which ones; the correct link can be added in Standard Entry.

### Added (reports and plots)
- Prepare Report: the HTML, PDF and Word reports now contain only the sections ticked under "Include sections" (stakeholder analysis is always included). Two sections are new to these formats: the DAPSI(W)R(M) elements per category, and a summary of the causal loop diagram. Reports from Export & Reports are unchanged.
- "Download PNG" for the Decision Lens factor plot and the simplification impact chart, and a PNG export button on the network views (loop, leverage, simplification). Labels at the top of these two plots are no longer cut off.

### Added
- AI assistant country step (Caribbean): Martinique, Guadeloupe and Saint-Martin, as EU members (EU outermost regions, so EU governance elements apply), and Honduras, Nicaragua and Guatemala (user feedback 2026-10-13 "Martinique not in country selection").

### Fixed
- Reports: an HTML report opens through a link that only works while the session is open, so it later showed "not found", and the HTML could not be kept (user feedback 2026-06-15 "HTML report"). Both report pages now show a dialog with a Download button and a note that the link is temporary and the report must be generated again to include later changes.
- Reports: the Word report (Prepare Report) was built separately and had much less content than the HTML report; it also always reported "Detected 2 feedback loops" (user feedback 2026-10-18 "Word vs html report"). It now has the same content as the HTML and PDF reports.
- Loop analysis: the "Loop Strength Analysis" plot and the reinforcing/balancing distribution plots were always blank; they now show each loop's dominance score and the loop lengths per type. Element names in the participation plot are no longer cut off, and the type, strength and participation plots can be downloaded as PNG (user feedback 2026-10-13, final meeting).
- Scenario Builder: creating a scenario on a project with connections ended the session ("kicked off the server"; user feedback 2026-10-13). The saved CLD has no edge id or from/to labels, and building the link list failed with "attempt to set an attribute on NULL" (the unlocated production error noted in 1.25.0). Baseline links now get a stable `from->to` id and their labels from the nodes, so links can also be listed, removed and shown as removed. The dialog's Create button read "Create CLD networks and run analysis tools"; it now reads "Create".
- Changing the user (expertise) level reloads the page, and the reload cleared the whole project (user feedback 2026-06-05 "The reload"). The project is now kept across the reload, as it already was for a language change; if it cannot be stored, the level is not changed and an error is shown. The message after the reload now says "restored after the page reload" instead of "after language change".
- Getting Started (entry points 2–4): ticking several checkboxes made them flicker and some ticks were lost (user feedback 2026-10-13, twice). Each tick re-rendered the whole guided screen; the ticks are now stored only when you leave the step (Back, Continue, Get recommendations). Skip clears the step's ticks, as on entry points 0 and 1.
- AI assistant: "Save" did nothing once the automatic save had run (on entering connection review), and the preview window's "Save" never saved at all. Approvals, rejections and edits made after that point never reached the project, so the diagram did not change and the dashboard kept the old connection count (user feedback 2026-06-03 "where is isa entry data" and 2026-06-05 "85 vs 90 connections"). Both buttons now save the current state. The button reads "Save to project", and the message after saving points to "SES Visualization" instead of an "ISA Data Entry" page that does not exist.
- AI assistant: a connection whose direction was swapped created its reverse matrix filled with `0`, which turned every empty cell into "0" and made the dashboard count each one as a connection.

## [1.32.4] - 2026-10-19

### Fixed
- Feedback list (sidebar "Feedback") showed "no feedback" for everyone once any entry had been marked addressed. Marking an entry rewrote its empty `github_url` as `{}` instead of `null`, and one such line made the whole log fail to load. The loader now tolerates `{}`, `[]` and list values in any field, and marking an entry addressed or duplicate keeps `null` as `null`. The existing live log loads unchanged (21 entries, 13 open).
- Feedback triage skill: also pulls, triages and marks the fallback log the app writes when `data/` is not writable (4 June entries had never been triaged). Its marker keeps `null` fields and the log's group and mode, so the app can still append afterwards.

## [1.32.3] - 2026-10-18

### Fixed (WS-10 follow-ups, part 3)
- Workshop export: the tenet summary's point columns read "1 = Completely disagree" … "5 = Completely agree" (in the user's language) instead of bare 1-5.
- Lithuanian "Label" column header in the workshop and readiness xlsx files ("Etiketė", was the same word as "Name").

### Tests
- Exporting an empty workshop (no measures, no participants) still gives a valid template and export.

## [1.32.2] - 2026-10-18

### Fixed (WS-10 follow-ups, part 2)
- Workshop and governance-readiness xlsx files (templates and exports): column headers, setup fields, criteria, tenet names and entry sources are in the user's language. The answers sheets keep their code headers so filled templates and exports can still be imported.
- Response register title corrected in German, Lithuanian, Norwegian and Greek (it read "answer register" or was untranslated); the workshop page uses the same terms.
- Workshop participants with an unknown entry source (hand-edited files) get an empty source instead of a missing-label code.

### Tests
- New end-to-end test: the real Response register module and the real workshop page on one project; apply and undo survive later register edits.

## [1.32.1] - 2026-10-18

### Fixed (WS-10 follow-ups)
- Response register: tenet levels outside the allowed values, and "intermediate" on any tenet other than ecological effectiveness, are cleared on load and logged; case and spacing are tidied first, so a hand-edited "Full " is kept.
- Workshop participants with duplicate ids (hand-edited files) are renumbered and kept, so "Delete selected" never removes two participants at once.
- Workshop apply records survive removing a measure from the workshop's list; Undo still works when the measure is put back.
- Workshop page: translated Yes/No on a locked set-up and a translated "n" in the heat-table tooltip; no space before colons; an import refused for foreign columns names the file's own headers.

## [1.32.0] - 2026-10-18

### Added (WP5 workshop elicitation — spec 2026-10-18 WS-10)
- PIMS "Workshop elicitation (D5.2)" page: several workshops per project; anonymous participants enter answers through a form or an xlsx/csv template.
- Ranking poll on a -5 to +5 or 1-4 scale for importance, feasibility or long-term impact.
- 11-tenet rating with the D5.2 Annex 4 guiding questions, verified against the deliverable.
- Workshop results view and xlsx export.
- Per-measure write-back of the tenet results into the Response register, with Undo and a `TenetSource` note.

### Notes
- Write-back mapping: median >= 4 gives full, 3 to 4 gives intermediate for ecological effectiveness and minimal otherwise, below 3 gives minimal; at least 3 ratings are required.
- Poll results are not written to the register.
- No names or free text are collected.
- The Response register gains a `TenetSource` column.
- Projects with workshops need app 1.32.0.

## [1.31.0] - 2026-10-17

### Added (WP5 governance-readiness check — spec 2026-10-17 WS-9b)
- PIMS "Governance readiness (D5.4)" page: anonymous respondents enter answers through a form or an xlsx/csv template.
- Per-dimension toolbox readiness indicator, item distributions and the Annex 7 priority ranking.
- Role breakdown from 5 respondents and xlsx export of the results.
- Item bank verified against D5.4 Annexes 5 and 7.

### Notes
- The indicator is a toolbox construct, not a WP5 score.
- Only current-state questions are scored; attitudes and priorities are shown separately.
- Cross-sectoral coordination has no D5.4 question.
- Yes/no answers score +1/-1.
- No names or free text are collected.
- Projects with readiness answers need app 1.31.0.

## [1.30.0] - 2026-10-17

### Added (WP5 governance profiles — spec 2026-10-17 WS-9a)
- "Governance context (D5.4)" tab in the Response module: barrier and enabler cards from D5.4 Tables 5-7 per demonstration area, and recommendation cards with "Add to register".
- "Load DA actor list" and a D5.4 roles column (Newton & Elliott typology) in PIMS stakeholders.
- Optional Policy_Target column on indicators.
- Greenland, Faroe Islands and seven regional bodies (NEAFC, ICES, GFCM, ACCOBAMS, Pelagos, MedPAN, Nordic Council) in the country database.
- Curated data file `data/wp5_governance_profiles.json`, verified word for word against deliverable D5.4.

### Fixed
- Adding a second stakeholder, engagement, communication or response measure created duplicate rows (since 1.16.5).
- Projects that already hold duplicated rows from the old bug are not repaired automatically.

### Notes
- Findings are qualitative; power/interest grids are shown only where published (Tuscany, Madeira).
- The readiness questionnaire follows in WS-9b.
- The stakeholder Type field still stores translated labels.
- Projects that use the new fields need app 1.30.0.

## [1.29.0] - 2026-10-17

### Added (WP5 scenario x worldview library — spec 2026-10-16 WS-8)
- "WP5 scenarios (D5.1)" tab in the Scenario Builder, readable without a CLD: scenario cards (SSP1-2.6, SSP2-4.5, SSP3-7.0, SSP5-8.5), a heat map of where transformation is needed per worldview x scenario, and a PESTLE drill-down with the worldview's and the scenario's English source text, strategies and source notes.
- Reproducible build script `scripts/build_wp5_scenarios.py` with pytest tests, and the data files `data/wp5_scenarios_ssp.json` and `data/wp5_worldview_matrix.json`.
- PESTLE tag (multi-select) on Response register measures, and a link from a heat-map cell to the project's responses tagged with the elements needing area-level transformation.

### Notes
- Results are generic for Europe.
- Two Hierarchy x SSP3 cells differ between the working spreadsheet and the published D5.1 tables; the app follows D5.1.
- Applying a scenario to the CLD and the worldview self-assessment wait on WP5 partner input (Q5).

## [1.28.0] - 2026-10-16

### Added (WP5 intervention designer — spec 2026-10-15 WS-7b)
- Mode C in the Designer: re-weight existing links with the sign fixed and the strength set to weak, medium or strong (levels are sign x {0.25, 0.5, 1} within the chosen range, never 0 and never the opposite sign). Can be combined with a new node and new edges in the same design.
- Link ranking by dominant-eigenvalue sensitivity, to choose which links to vary.
- "What success depends on" table: the links that decide whether combinations succeed (shown once at least 30 combinations succeed).
- "Compare structure": loops gained, lost and changed, leverage top 10 and Boolean attractors, before and after a design, run as a background job.
- "Apply to project": writes a Scenario Builder scenario with `ops` records and `links_modified` (matched by link endpoints, not edge id). Scenario Builder shows modified links and their impact.

### Fixed
- Scenario Builder `predict_impacts()` crashed on scenarios that remove a link.
- Added links failed to bind to baseline edges that carry extra columns.
- Designer (1.27.0): the Run button could stay greyed out with no reason shown after the network's node set changed, even for a valid design.
- Designer: a structure comparison still running when another top configuration was selected was shown under the new selection.
- Designer: after loading another project (or starting a new one), Compare and Apply still used the previous run; they are now disabled until the design is run again on the current network.
- Designer: Apply records the intervention type and EBM codes the run used (not the type picked afterwards), and its pre-filled description states whether the grid was exhaustive or sampled.
- Designer: re-weighted links show their fixed sign, (+) or (−), in the edges table.
- Projects with a Designer scenario that re-weights links are stamped "requires 1.28.0", so older versions warn instead of silently dropping the re-weights.

### Notes
- The per-component participation ratio depends on the eigen-solver mode order (spec section 3.4); open item for DTU and the D5.3 authors.

## [1.27.0] - 2026-10-15

### Added (WP5 intervention designer — spec 2026-10-14 WS-7a)
- Intervention page gets a "Designer (D5.3)" tab next to "Quick compare". It adds a new intervention node (mode A), new edges between existing nodes including a biological self-loop helper (mode B), or both, and tests every combination of ordinal levels (−1 … 1) on those edges, or a seeded sample of 65,536 above that size (D5.3's 50,176-combination Tuscany grid stays exhaustive).
- Results follow D5.3: share of combinations whose objective nodes stay positive over the last 100 of 1,000 steps, also-sustain nodes (default all Goods & Benefits), stability (all Laplacian eigenvalues real; checked first for combinations that pass both (a) and (b), and stopped at 70% of the 10-minute job limit, in which case the page says that only part of the combinations was checked) and the number of intervention edges used; top 20 combinations with a final-state comparison computed with the run's own initial state and steps.
- Boolean pre-check reports "topology change needed" when no attractor keeps the objectives on (skipped above 20 nodes); its result is shown above the progress bar while the grid runs.
- Picking an intervention type shows the operations the D5.3 matrix and the EBM framework list for it (provisional, advisory) and pre-fills default ranges from the evidence priors (toolbox extension).
- Grids run in a background R process (callr), so other users of the server are not blocked; Cancel stops a run. The worker runs single-threaded BLAS/OpenMP at lower priority, and designs with more than 4.5 × 10^15 combinations are refused with a message instead of an error.

### Dependencies
- `callr` and `Matrix` added to the required packages (both already installed on laguna).

## [1.26.1] - 2026-10-14

### Performance
- Batch graph-feature extraction for ML connection suggestions (`extract_graph_features_batch`) now computes shortest-path hops, neighbour sets, degrees and betweenness once per call instead of calling igraph for every pair. Each unreachable pair also no longer raises an igraph warning, which had been the dominant cost on sparse networks. Output is unchanged, and a new test checks it against the single-pair extractor, including unreachable pairs, unknown IDs, self-loops, edgeless and weighted graphs. Measured speedups: 100 pairs on 7 nodes 2.0 s to 0.2 s; 2000 pairs on 200 nodes 35 s to 0.2 s. This also removes the laptop-only failure of the 2-second timing test in `test-ml-graph-features.R`.

## [1.26.0] - 2026-10-14

### Added (WP5 impact assessment — spec 2026-10-11 WS-6c)
- Step 6 "Draft from the matrix": a deterministic, templated trade-off narrative built from the criterion × scenario matrix (per-scenario direction/magnitude/timing clauses, trade-offs and synergies between criteria, low-confidence cells with their uncertainty drivers, the displacement flag, unassessed-cell count). Available in all 9 languages, stored with the assessment, badged and labelled as a toolbox extension (not WP5 text). No free-generated prose.
- Step 7 "Download Word report" / "Download Excel report": the full assessment following the seven D5.2 §1.4 steps, with Appendix A (linked financial mechanisms with provenance and source references) and Appendix B (provenance: every copied WP5 reference cell with its D5.2 table and reference-data version, whether it was edited since the copy, every linked mechanism/indicator that is not plain WP5 source, and every toolbox extension used). Excel keeps the provenance codes as data; Word shows the labels.
- Not included: re-scoring under alternative assumptions (step 5 stays notes only) and one-page-per-mechanism fiches in the appendix (a summary table instead).

### Fixed
- Navigation requests sent over the event bus now actually open the target tab. `setup_navigation_handler()` existed since the P3 refactor but was never called from `app.R`, so the "open valuation calculator" button in the impact assessment and the recommendation links in the Loops, Leverage and Decision Lens pages did nothing when clicked. Regression test: `tests/testthat/test-navigation-handler-wiring.R`.

## [1.25.0] - 2026-10-13

Minor release: WP5 impact-assessment module (WS-6a data layer + WS-6b wizard). Projects that contain an assessment require 1.25.0 or later.

### Added (WP5 impact assessment, data layer — spec 2026-10-11 WS-6a)
- D5.2 reference data for the impact-assessment module (`data/wp5_impact_reference.json`): Macaronesia Table 21 (5 criteria × S1–S4, with each scenario's confidence) and Arctic Tables 2–8 (revenue by scenario for the Faroe Islands, Greenland and Iceland; political feasibility per scenario). Tests check every value against the committed D5.2 extract. The Arctic revenue values are stored exactly as published, with a note that they conflict with D5.2's stated assumptions (partner question 2). Tuscany has no scenarios in D5.2.
- The data model behind the module (no screens yet): ordinal criterion × scenario cells, up to 5 scenarios with a baseline, the rule that low confidence needs an uncertainty driver, the displacement/leakage check, copying a D5.2 reference cell into an editable cell, and mechanism and indicator suggestions per scenario and criterion. Assessments are stored at `data$analysis$impact_assessment` and survive `.json` and `.rds` save/load unchanged. Projects that contain one require 1.25.0.
- Not included yet: D5.2 Arctic Tables 10–12, Macaronesia Table 23 and the C_01/F_02 scenario tables (only Tables 2–8 and 21 are in the reference data).

### Added (WP5 impact-assessment module — spec 2026-10-11 WS-6b)
- New page under Response & Validation: a seven-step impact assessment (D5.2 §1.4). Steps: characterisation; baseline and up to 5 scenarios (Macaronesia and Arctic start from the published WP5 scenarios); impact scoping with the displacement/leakage question; the criterion × scenario matrix with the ordinal rubric (direction, magnitude, timing, confidence, evidence, uncertainty driver, rationale, EQ/PI sub-dimension notes, linked indicators and financial mechanisms); uncertainty notes; trade-offs; recommendations. Each step is gated by the model's problem checks (for example low confidence needs an uncertainty driver).
- WP5 reference ratings (Macaronesia Table 21) are shown read-only next to the cell and can be copied into WP5 reference scenarios only; the copy records the reference version. Arctic revenue tables (Tables 2–8) and political-feasibility ratings are shown read-only, exactly as published, with the partner-question-2 note. Tuscan projects get an empty state that points to the valuation calculator.
- Heat map: arrow = direction, fill intensity = magnitude (the only ordinal→numeric map, badged as a toolbox extension), hatching = low confidence.
- Not in this release: re-scoring under alternative assumptions (step 5 is notes only), the auto-drafted trade-off narrative and the Word/Excel report (WS-6c), and creating a new Pressure element for a displaced pressure (pick an existing one instead).

### Fixed
- Changing the ISA, importing Excel data or loading an SES model no longer wipes the whole analysis block: only loops and metrics are cleared, so WS-0 scenarios and the impact assessment survive (regression test added).
- `wp5_da_for_project()` is the single place that maps a project's demonstration area to the WP5 contexts (previously an inline mapping in the Response module).

### Fixed (whole site hang — laguna outage 2026-10-13)
- The AI ISA assistant's recovery observer could re-trigger itself forever. Its guard read `rv$elements$drivers`/`$activities` outside `isolate()` and then rewrote `rv$elements` with fresh timestamps, so a project with elements but no Drivers and no Activities kept Shiny's flush loop busy indefinitely. On open-source Shiny Server every user shares one R process, so one such session took the whole site down (HTTP 502 until the worker was restarted). The guard is now read inside `isolate()` and covers every element category. Regression test: `tests/testthat/test-ai-isa-recovery-loop.R`.

### Fixed (errors tallied in the 2026-10-13 production logs)
- Dashboard: the project timeline never rendered once a project had any element, because the icon was passed to `bs4TimelineItem()` by name instead of as an icon tag ("$ operator is invalid for atomic vectors"). Fixed in `server/dashboard.R`.
- AI ISA assistant: confirming "Start over" failed with "object 'QUESTION_FLOW' not found", because the action handlers are sourced at file level and could not see the module's question flow. It is now passed in explicitly.
- CLD: switching the leverage highlight off on an empty CLD errored in `build_leverage_reset_data()` ("arguments imply differing number of rows: 0, 1"). Empty or NULL node frames now return empty reset frames; missing style columns are tolerated.
- Network metrics: eigenvector centrality was computed unguarded on the full graph in `calculate_network_metrics()`, although the same file already notes that igraph can hang on disconnected graphs. Both call sites now share `safe_eigen_centrality()`, which runs on the largest weakly connected component only.
- Diagnostics: `app.R` now sets `options(keep.source = TRUE)` so production error traces show the file and line of the failing observer instead of an anonymous "51: observe". Two errors from the same logs ("missing value where TRUE/FALSE needed", "attempt to set an attribute on NULL" in `setNames`) could not be located without this and remain open.
- Regression tests: `tests/testthat/test-prod-log-errors-2026-10-13.R`.

## [1.24.0] - 2026-10-12

Minor release: WP5 integration workstreams WS-4 (indicator registry) and WS-5 (valuation calculator). Projects that use a WP5 indicator require 1.24.0 or later.

### Added (WP5 valuation calculator — spec 2026-10-11 WS-5)
- New page under Response & Validation: a Posidonia oceanica valuation calculator. It multiplies a meadow area by the D5.2 Table 19 benefit-transfer values (five ecosystem services) and shows the annual value range and its undiscounted total over a chosen horizon; 1 ha over 20 years reproduces D5.2's €88,800 to €516,800.
- Badged as toolbox additions: a central midpoint, the discounted value at 0/3/5/7% (plus your own rate), the restoration cost against D5.2's €100,000–500,000 per ha, a cost adjusted for 38–60% early survival, and the break-even horizon.
- Excel export with the inputs, every value and its provenance. The valuation figures in the mechanism catalogue are now checked against the D5.2 text in tests.

### Added (WP5 indicator registry — spec 2026-10-11 WS-4)
- WP5 indicator registry (`data/wp5_indicators.json`): 11 Macaronesia fiche-set indicators (4 stubs pending partner fiches), 33 Posidonia indicators with Table 18 reference ranges, 46 Annex 1 DAPSIWRM-typed indicators (28 Tuscan, 18 Macaronesia), 5 Arctic descriptive indicators (Faroe Islands). Every WP5 value cites D5.2 v5 line ranges, and tests check its quotes against a committed extract. The WS-2 mechanism audit now fails when a mechanism's success metric is not in the registry.
- Standard Entry: every element (not Responses) now has Indicator, Unit and Data source fields and a WP5 indicator picker that shows each entry's provenance. Picking copies the values (snapshot) and records the registry entry and revision; such projects are stamped `min_app_version` 1.24.0, because 1.23.0 predates these columns and would drop them on save.
- On project load, a warning appears when a copied indicator has since changed in, or been removed from, the registry; a persistent link opens a review that compares the element's values with the registry's, and the user chooses which elements to update.

### Fixed (auto-save backups could lose a whole element category — WS-4)
- Auto-save wrote JSON without `na = "null"`, so an element with an empty field omitted that key; on recovery the strict row bind failed and the whole category (e.g. all Drivers) was silently dropped. Auto-save now writes NA as `null`, and the loader binds rows by key union, so older backups recover too.

## [1.23.0] - 2026-10-12

Minor release: WP5 integration workstreams WS-0 to WS-3b (PR #100). Released before the WP5 partners' sign-off on the mechanism catalogue (partner letter question 1).

### Added (model check — spec 2026-10-11 WS-3b)
- **On load, the ISA editor warns about likely model issues.** It flags two cases:
  - Drivers, Activities or Ecosystem Services named like a policy instrument or management measure (quota, licence, MPA, label, mooring, subsidy, tax, ban, closure, restoration…), which probably belong under Responses. This mistake appeared in all three demonstration-area models analysed in D5.3.
  - Responses that receive no link from a Marine Process, Ecosystem Service or Goods & Benefit, so they cannot respond to the state they manage. Six of the seven shipped templates still contain such Responses (see the template change below), so loading one shows this warning.
- Matching uses whole words in 9 languages and does not flag the ecosystem-service sense of "regulation". The warning appears only when the findings change, and nothing in the project is modified.

### Fixed (Response register stored translated labels — spec 2026-10-11 WS-3a)
- **Response type, target and status are stored as language-independent codes.** Previously the saved value was whatever language the user had active, so a project saved in Lithuanian showed Lithuanian values in other languages and could not be compared. Existing projects are converted on load, from labels in any of the 9 languages. Text that matches no label is kept unchanged.

### Added (Response register — EBM classification and governance, WS-3a)
- New collapsible section in "Add response measure":
  - EBM classification: policy instrument or management measure, with the WP5 EBM type. Choosing a measure type suggests the DAPSIWRM target.
  - Governance level, competent authority and legal basis.
  - Implementing stakeholders, linked to PIMS stakeholders.
  - Pairing into a management strategy (instrument + measure).
  - Appraisal against the 11 tenets (minimal / intermediate / full compliance).
- All fields are saved in projects and survive JSON save/load.

### Changed (WP5 mechanism KB v2 — spec 2026-10-11 WS-2)
- **The WP5 financial-mechanism catalogue is rebuilt from the FINAL D5.2 (v5, 23 Jun 2026):** 31 mechanisms (Arctic 8, Tuscan 7, Macaronesia 16; previously 28 from April drafts). Mechanism texts are quoted verbatim from D5.2 Tables 9, 20 and 22, and each card shows its source.
- Macaronesia cards also show details from the Blue Corridor toolkit. That toolkit is an April 2026 annex that is **not part of the final D5.2**, and its details are badged "pre-final draft".
- Removed (no WP5 source): two substituted Macaronesia mechanisms, invented Tuscan evidence, the code `POS_density`, Tuscan scenario labels (D5.2 defines no Tuscan scenarios), and builder-written assessment guidance (held until WP5 partners decide; spec Q1).
- Added: Arctic research/innovation funds and PPP/CSR funding, Tuscan blue-carbon credits and certification/branding, Macaronesia cost bands, D5.2 scenario names per DA, and coded Arctic scenario applicability (derived).
- Mechanism IDs are renumbered (`arc_01…`, `tus_01…`, `mac_01…`); no project data referenced the old IDs.
- `scripts/build_wp5_mechanisms_kb.py` now parses a committed, hash-pinned source extract (`scripts/wp5_kb_sources/`). `scripts/kb_audit/audit_wp5_mechanisms.py` requires the JSON to equal a fresh build of that extract.

### Added (WP5 foundation — spec 2026-10-11 WS-0/WS-1)
- WP5 shared vocabulary: D5.2 criteria (EE/EC/EQ/PI/FF with PO/FI aliases), ordinal impact rubric, time horizons, EBM policy-instrument and management-measure typologies, 11 tenets, NPG governance dimensions, D5.3 graph-edit operations (`constants.R`, `functions/wp5_vocabulary.R`, `translations/modules/wp5_vocabulary.json`, 9 languages).
- `data/wp5_intervention_ops.json`: D5.3 intervention typology → SES-graph change operations with per-row provenance; EBM-code mapping marked provisional pending WP5 confirmation.
- `stamp_min_app_version()` helper (never lowers the stamped version).

### Fixed
- Scenario Builder now stores scenarios at `data$analysis$scenarios` (the schema location); legacy `data$scenarios` is migrated on every load path.

## [1.22.3] - 2026-10-12

Patch release: template Responses linked to the benefits that trigger them (PR #101). Built from 1.22.2; the unreleased WP5 work below is not included.

### Changed (templates — Responses linked to the benefits that trigger them)
- **15 Goods & Benefits → Response or Measure links added to six templates**, so more Responses sit in feedback loops (Responses without one: 34 → 19). Fisheries 2, Pollution 1, Tourism 3, Climate Change 2, Offshore Wind 1, Caribbean 6. In the six smaller templates every loop a new link closes is Balancing. In Caribbean, within the 8-step loop search the app uses, the 6 reinforcing loops it already had are unchanged and the new links add only balancing loops; Limits to Growth findings rise from 5 to 10. Longer loops through five of the new Caribbean links are mixed, as they already were through 12 of its 19 original links. Template versions bumped.
- The 19 Responses still without feedback need a trigger the app cannot store as a link into a Response (water clarity, porpoise or seabird numbers, cod biomass). They are left for expert review: Aquaculture (all 5), Pollution 5, Offshore Wind 4, Fisheries 2, Climate Change 2, Tourism 1.

### Fixed
- Template loader: a Goods & Benefits → Measure link now reaches the Response matrix (Measures share the Responses' rows); before, it was silently dropped.

## [1.22.2] - 2026-10-11

Patch release: translation keys defined in two files (PR #96).

### Fixed (translation keys defined in two files)

- 47 translation keys were defined in more than one file; the file loaded last won, so the other copy was silently ignored. Where the copies meant different things the wrong text showed:
  - the ISA **Stakeholder** field label read "Define your project goals, stakeholders, and timeline";
  - the ISA **Documentation** heading read "Experienced users, academic research, detailed documentation";
  - the entry-point summary's **Role:** label read "Select your role in marine management";
  - "Approve all / Reject all" in connection review said "All connections in 7 approved": the count landed where the category name belonged.
- Each key now lives in one file, the one matching its namespace. `common/patch_additions.json`, an override file made only of duplicates, is merged and removed; its Lithuanian "Vairuotojo tipas" (car driver) for the DAPSIWRM Driver type is dropped in favour of "Varomosios jėgos tipas".
- New `test-i18n-duplicate-keys.R` fails if any key is defined twice again.

## [1.22.1] - 2026-10-11

Patch release: placeholder translations (PR #93) and template link signs (PR #94).

### Fixed (placeholder translations across the app)

- **About 410 keys showed literal placeholders such as "[DE] Scenario Confirm Delete Message" in Spanish, French, German, Lithuanian, Portuguese and Italian**: the stakeholder (PIMS) module, the Scenario Builder, network-analysis tools, ISA data entry help, the entry point and the template pages. The completeness check passed them because every slot was filled. All are now translated; many English values were key-derived phrases ("Scenario Scenarios") and were rewritten from the original text in git history or from how the key is used. Half-English Greek and Norwegian values in the same keys were fixed too.
- 37 sentences still in English in other languages (mostly Greek BOT help, Norwegian response measures) were translated; the French-manual tooltips' English slot (which held French) was corrected.
- Four Scenario Builder messages now show their link count (`%d`); the code passed a count to `sprintf()` but the text had no placeholder.
- New `test-i18n-placeholders.R` fails on any `[XX] ` value; the English-fallback check now requires zero long untranslated sentences everywhere. Help paragraphs that never had original text (ISA exercise help, template guide, PIMS help) were written fresh and should get a domain/native-speaker review.

### Fixed (template link signs — polarity review 2026-10-11)

- A review of all 305 template links found five clear sign errors, four of them on links that still had placeholder "connects to" descriptions. Corrected (user approved): OffshoreWind pile-driving noise → sandeel abundance (+ → −); ClimateChange oil-spill risk → seal abundance (+ → −); Pollution heavy metals → dissolved oxygen and dredging resuspension → dissolved oxygen (+ → −); Fisheries cod biomass → herring recruitment (− → +, as its own description says: fewer cod → more sprat → less herring). The four placeholder descriptions now state the direction. Templates bumped (OffshoreWind/ClimateChange 2.1, Pollution/Fisheries 2.2).
- **Effect on Decision Lens:** with the cod → herring sign corrected, every Fisheries (Baltic) loop is balancing, so the template has no reinforcing growth engine and **Limits to Growth no longer appears** — the result shown in 1.21.1/1.22.0 came only from that sign error. The cod quota still sits in balancing management loops.
- Medium/low-confidence items and seven links whose descriptions say they barely exist were left for domain review. Noted for follow-up: DAPSIWRM_FRAMEWORK_RULES.md calls the main D→A→P→C→ES→GB→D cycle "reinforcing" while Rule 3 makes P→C "−"; both cannot hold unless State nodes are worded as harms.

## [1.22.0] - 2026-10-11

Minor release: the review decisions signed off on 2026-10-11 (PRs #87-#91). Decision Lens output changes (MICMAC thresholds, stricter archetypes).

### Fixed (WP5 mechanism pane translations — review 2026-10-07 N48)

- **The "Linked WP5 mechanisms" pane on Responses was English in every language:** 25 interface strings (pane title, field names, buttons, filter, the Arctic DA name, error and version-migration notices) carried the English text in all 9 slots, which the completeness check cannot see. They are now translated in all 8 other languages; the translations are first-pass and **flagged for review by native speakers / the PI**. The mechanism content itself (`data/ses_knowledge_db_wp5_mechanisms.json`) is unchanged.
- **New check** `test-i18n-english-fallback.R`: no English sentences (≥ 30 characters) in other-language slots of the WP5 file, and a ratchet so the 42 remaining elsewhere (mostly analysis_bot, response_measures, scenario_builder) cannot grow.

### Added (matrix alignment check on load — review 2026-10-07 N68 follow-up; signed off 2026-10-11)

- **Loading a project now warns when a connection matrix does not line up with the element list.** The CLD reads matrix cells by position, so a row left over from a deleted element (or rows in a different order) silently attaches links to the wrong elements; the loader does not realign them. The new `validate_matrix_alignment()` checks row/column counts and, where present, row/column names (element names or IDs) position by position. The ISA module shows one translated warning when the findings change and logs the details. Nothing is repaired automatically.
- The unused `validate_cross_references()` and `repair_adjacency_matrices()` were removed: they compared matrix names against a lowercase `id` column that canonical element tables do not have, so they would have flagged every template (22–26 false findings each).

### Fixed (small gaps)

- **Dashboard ecosystem-type dropdown is translated** (17 labels × 9 languages, same pattern as the regional-sea labels). Stored values are unchanged, so existing projects keep their selection.
- **P3 tests no longer skip:** the event-bus tests now load `server/event_bus_setup.R` and run. Four tests for the removed lazy-loading registry and ML feature cache were deleted; those functions no longer exist, so the tests could only skip.
- **CLAUDE.md** pointed to a non-existent `scripts/translation_workflow.R`; it now names the audit CI actually runs (`scripts/_i18n_audit.py`).

### Changed (Decision Lens rules — review 2026-10-07 N35, N37, N52; signed off 2026-10-11)

- **MICMAC quadrants are assigned against the mean** (classic MICMAC) instead of the median with a strict `>`, which labelled every node "Autonomous / lower priority" whenever values tied (e.g. a plain DAPSIWRM cycle). When every element has the same influence and dependence, they are shown as **Undifferentiated** with a neutral note (new label and narrative × 9 languages); a network with no links is also Undifferentiated.
- **Limits to Growth needs a balancing loop through the ecosystem** (a Marine Process or Ecosystem Service node); policy-only loops such as Response ↔ Response no longer qualify.
- **Tragedy of the Commons is reported once per commons**: an Ecosystem Service whose loops overlap an already reported Marine Process commons is not listed again. On the shipped templates this removes 3 duplicate Commons records in Caribbean (12 → 9 archetypes); Limits to Growth results, including Fisheries, are unchanged.

### Fixed (transition rules and P→MPF default — review 2026-10-07 N26, N61, N62)

- **New Pressure → Marine Process links now default to `-`** (N26). Standard Entry seeded them `+`, contradicting the rule table and framework Rule 3. Every seeding path (the Standard Entry save, the Responses save, Excel and project recovery) now takes its default from `DAPSIWRM_ADJACENCY_RULES` via `default_polarity_for_matrix()`. Only new cells are affected. A rebuild no longer rewrites the sign of an edge that already exists, even when its user-edited flag is missing (old saves), so existing projects and templates keep their polarity. P→MPF is the only forward default that changed. D→A, A→P, MPF→ES, ES→GB, GB→D and GB→R stay `+`; R→D, R→A and R→P stay `-`.
- **The three transition-rule sources now agree** (N61). `DAPSIWRM_ADJACENCY_RULES` gains the transitions that `is_valid_dapsirwrm_transition()` and `DAPSIWRM_FRAMEWORK_RULES.md` already accepted: R→R (Rule 14), MPF→MPF (16), P→P (17), A→A (18) and the D→P ExUP exception. They are listed as `extension_targets` with a default polarity per target (`target_polarities`). They validate in strict mode but are not offered as graphical-builder suggestions. All five default to `+`: the framework doc says "Varies" or gives no sign for them, so the default follows the doc's examples and the neighbouring rules. A new test enumerates every type pair and checks that the table and the validator accept exactly the same set. Measures are excluded because they have no table entry; they are merged into Responses.
- **The Standard Entry Responses form can edit R→MPF (Rule 12) and R→R (Rule 14) links** (N62). These were previously documented as intentionally omitted. They are new "Linked Marine Processes" and "Linked Responses" multi-selects in the Advanced group, stored as `LinkedMPF` / `LinkedR` and built into `r_mpf` / `r_r`. Both survive save/reload, JSON projects, the Standard Entry Excel export/import and the graphical-builder export. Both are listed in the adjacency-matrix review. New R→MPF cells seed `+` (Rule 12: restoration/protection raises state). Previously the table's R-arm fallback was `-`, and `infer_connection_polarity()` returned `-` for non-restoration names. The graphical builder's inference now uses the same `+` table default. New R→R cells also seed `+`. The R→R list refreshes after each save, so responses saved later can be linked. New labels are in all 9 languages.

## [1.21.1] - 2026-10-11

Patch release: two bugs reported on the live site (PRs #84, #85). Deployed to laguna 2026-10-11.

### Fixed (templates: Responses now close feedback loops)

- **Decision Lens found no archetypes in the Fisheries (Baltic) template** (reported on the live site). This was not a detector bug: in every template except Caribbean, Responses only received Measure -> Response links, so no Response sat in any feedback loop and Limits to Growth could never fire. Added one Goods & Benefits -> Response link (DAPSIWRM rule 8) each to Fisheries, Aquaculture, Pollution and Tourism (templates 2.0 -> 2.1). The benefit nodes are worded as gains, so the links are `-` (less benefit, stronger response), and every loop they close is Balancing. Fisheries now shows Limits to Growth with the cod quota as leverage point; the other three gain a Balancing management loop but still have no reinforcing loop, so no archetype. Climate Change and Offshore Wind were left unchanged because no honest pairing closes a Balancing loop with their current links. Links reviewed for polarity and plausibility; Fisheries is weak/confidence 2 (cuts followed ICES advice).

### Fixed (Leverage Point Analysis heading)

- **The Leverage Point Analysis page showed the raw key `modules.analysis.leverage.title` as its heading** (reported on the live site). The title, subtitle and help-dialog title keys were never defined. They are now added in all 9 languages; the title uses the sidebar wording.
- **New guard:** keys passed as helper arguments (`title_key`, `subtitle_key`, `context_key`, `label_key`, `description_key`, `question_key`) were invisible to the CI translation audit, which only scans `i18n$t()` calls. `test-i18n-key-arguments.R` now checks that every such literal resolves.

## [1.21.0] - 2026-10-11

Minor release: the medium- and low-severity findings of the 2026-10-07 review (PRs #76-#82). Deployed to laguna 2026-10-11.

### Removed (dead code — review 2026-10-07 N66, N68)

- **~1,300 lines of unused AI ISA sub-module copies** (N66): eight `setup_*` functions in `modules/ai_isa/question_flow.R`, four helpers in `modules/ai_isa/ui_components.R` and the whole `answer_processor.R` duplicated live inline code and had already drifted. The input validation that only the removed `process_answer()` copy had was ported to the live one.
- **Uncalled, untested helpers** (N68): `create_undo_reactive`, `add_inferred_types`, `analyze_type_inference`, `predict_connection_enhanced` and `functions/async_helpers.R`. Tested building blocks without app callers were kept, as was the `diagnose_ses_models()` console diagnostic.

### Tests (review 2026-10-07 N45, N72–N78)

- **Entry-point behaviour tests drive the real module** (N45): they ran against the helper stub and ended in `expect_true(TRUE)`; they now bind the real server and assert screen, step and selection state. CLAUDE.md's testing note was corrected.
- **The source-chain guard is stricter** (N72): only real `source()` lines and `critical_sources` entries count, and a non-ML file loaded only inside the torch-gated block (undefined on laguna and in CI) now fails.
- **Decision Lens server is exercised** (N73): Analyze on a fixture network, valid-loop detection without 2-node cycles, and the empty-network warning.
- **Load-path normalisation is tested by behaviour** (N74) instead of a source grep, including the normalise → ISA-import chain and call ordering.
- **Always-skipped p2/p3 tests removed** (N75): they checked gitignored docs and scripts. The P3 parse check no longer aborts on the deleted session-management file.
- **E2E**: the skip now runs before `library(shinytest2)`, and each tab check asserts that tab's own pane rendered without a Shiny output error (N76).
- **`tests/run_all_tests.R` runs like CI** (N77): one R process per test file via `tests/ci_run_file.R`, correct paths for the standalone scripts, warnings no longer abort a suite. An optional name filter is accepted.
- **Unused app-level workflow copies removed** (N78); `.github/workflows/README.md` points to the live root workflows.

### Fixed (translations — review 2026-10-07 N46, N47, N63, N64)

- **Decision Lens is fully translated** (N46): the factor table headers, element categories and roles, the plot legend and the archetype "Loops" footer were English in every language. Dynamic keys now carry `# i18n-ref:` markers for the enforcement scan.
- **Adjacency-matrix cell errors are translated** (N47): typing an invalid value such as `strong` now explains the expected format in the user's language, and the "no data" message is translated.
- **SES models messages are translated** (N63): the missing-folder and reload toasts, and the common model-file problems (missing sheet or columns, empty model, duplicate IDs, dangling connections), keeping their sheet names and IDs.
- **Regional-sea choices are shown in the user's language** (N64); the stored value is unchanged.
- The "Responses" label in the AI assistant had `[ES]`-style placeholders in six languages; it is now translated.

17 + 4 + 12 + 12 new keys, each in all 9 languages; the CI i18n audit reports 0 missing and 0 hard-coded strings.

### Removed / consolidated (dead code and duplicate definitions — review 2026-10-07 N39, N65, N67, N69, N70, N71)

- **One `get_countries_for_sea()`** (N39): the hard-coded copy in the AI ISA knowledge base was removed; the JSON-backed loader is the single definition (now NULL-safe), and the AI ISA country buttons and confirmation read `name_en` instead of relying on `$name` partial matching.
- **One `safe_scale()`** (N65): the copy in `utils.R` shadowed the network-analysis one and crashed on all-NA input. The merged version returns zeros for empty, length-1, all-NA and constant input and never lets NA reach the leverage composite score.
- **Dead entry points removed** (N67): `pims_stakeholders_ui/_server`, `local_storage_settings_ui`, the 245-line unused `generate_html_report()` and its tests. The leverage module now calls the tested `identify_leverage_points()` instead of an inline copy.
- **No file is sourced twice** (N69): `functions/utils.R`, the ML feature/model/inference files, `ui_sidebar.R` and `template_loader.R` (which created a second template cache) are sourced once or `exists()`-guarded.
- **`server/session_management.R` deleted** (N70): none of its functions were called (app.R has the live code), and its autosave cleanup targeted the wrong folder.
- **Stale "DEFERRED" / "read-only" comments rewritten** above the implemented Decision Lens archetypes and the editable adjacency-matrix viewer (N71).

### Fixed (autosave, ML feedback and session — review 2026-10-07 N29, N40, N53, N54, N55, N58, N59, N60)

- **ML feedback is no longer silently dropped** (N40): classification and connection entries had different column sets, so whichever came second failed to append. Entries are now column-aligned before appending, and the graphical creator only thanks the user and advances the retrain counter when the feedback was actually stored.
- **A damaged feedback log no longer stops all logging** (N58): an unreadable log is moved aside and a new one started; writes are atomic.
- **No pseudo-identity in ML state** (N59): `user_id` recorded the server's service account for everyone; it is now left empty. Feedback and bandit state are deployment-global.
- **The response-priority bandit sees the real project** (N53): it read element/connection counts and regional sea from paths that do not exist, so every context was identical.
- **Autosave no longer saves the empty startup project** (N54), and old files in the local `.autosave` folder are pruned after 72 hours.
- **"Unchanged, skip" works** (N55): the autosave hash was taken after a timestamp was attached, so it never matched and every debounce rewrote all copies.
- **Restoring work after a language change reports failures** (N60): `app.R` now uses the shared handler, which normalises the payload and shows a translated error when it cannot be restored.
- **Startup fails clearly if a feature module cannot load** (N29): these modules were labelled optional but are used unconditionally, so a failure surfaced later as "could not find function" or a crash in every session.

### Fixed (load and round-trip integrity — review 2026-10-07 N23 / N24 / N25 / N27 / N28 / N51 / N57)

- **No more false "IDs repaired (duplicates from an older version)" message** when recovering an autosaved template project: the autosave-recovery normalisation skipped Responses, and the ID reconciler counted a pure `id`→`ID` rename as a repair.
- **Canonical column case on every load path** (N24): project files, autosaves and JSON loads reached the ISA module with lowercased columns (empty link labels, dropped Kumu labels, by-name rebuild skipped); `recover_isa_data()` now canonicalises element columns (`canonicalize_element_columns()`).
- **One parseable matrix-cell format** (N25): forward-chain and by-name rebuilds wrote the confidence label (`+Medium:High`), which parses as missing, so every rebuilt edge lost its confidence; cells are now `+medium:5`-style (High/Medium/Low → 5/3/1, `normalize_confidence_level()`), as the Responses arm, the cell editor and new CLD edges already expected.
- **Legacy exact duplicate rows collapse** instead of becoming edgeless orphan copies (N27); a label's exact ID now wins over the first same-name row (N51).
- **"Download Excel" always includes the matrices and loop connections** (N23), and the importer reads the loop sheet back; **a blank `Matrix_*` sheet no longer aborts the import** and cells are trimmed (N28).
- **Excel loader**: sheet-name prefixes are matched literally, and an edges sheet with no usable rows no longer errors (N57).

### Fixed (analysis modules — review 2026-10-07 N30–N36)

- **Connection review buttons no longer run their handler several times.** The per-batch and per-connection observers were recreated after every approval without destroying the previous ones, so after k approvals each click ran k+1 handlers. Old observers are now destroyed before regeneration (N30).
- **Simulation and intervention analysis always use the current CLD.** Simulation reused the Boolean module's cached matrix, which went stale after CLD edits and carried that module's confidence setting; interventions froze their matrices when added. Both now rebuild at run time, and each intervention is rebuilt from its stored specification (N31).
- **Highlighting a feedback loop on the CLD selects the right nodes** after the CLD has been edited, using the loop's stored node IDs instead of positions (N32).
- **Scenario builder loop counts are real.** It counted feedback-arc-set edges instead of cycles, the "Affected loops" panel errored on that shape, and the baseline column read a slot nothing writes (always 0). Baseline and scenario now use the shared cycle finder with the Loops tab defaults (N33).
- **Saved interventions can be removed** (the delete button had no handler), and comparisons that fail are listed in the results panel instead of disappearing (N34).
- **Decision Lens** clears the previous run's loops and archetypes before re-running, fills the "why" node picker before the loop step can fail, and ignores self-loops and 2-node cycles like the Loops tab (N35 mechanical part, N36).

## [1.20.1] - 2026-10-10

Patch release: server-side autosave recovery (N7, PR #73) and the lower Boolean node cap (PR #74). Deployed to laguna 2026-10-10.

### Fixed (autosave recovery on the server — review 2026-10-07 N7)

- **Unsaved work on laguna can now be recovered after a disconnect or tab crash.** In server mode the autosave lived only in the per-session temp directory, which is deleted when the session ends, so the recovery dialog could never appear. Each browser now keeps a random token in localStorage and sends it on connect; the autosave is also written atomically to the app's per-user data directory under that token (directory readable only by the app user, copies older than 72 hours pruned), and the next session from the same browser is offered it. No server copy is written before that browser's recovery check has run, or for an empty project, so a fresh session cannot overwrite earlier work.

### Changed

- **Boolean attractor search is limited to 20 nodes** (was 25). The exhaustive search enumerates 2^n states in the single shared R process; 20 nodes is about one million states, 25 was about 33 million and could take gigabytes of memory on laguna. The slider, the server-side clamp and `ses_boolean_attractors()` all follow `DYNAMICS_MAX_BOOLEAN_NODES`.

## [1.20.0] - 2026-10-10

Minor release collecting the 2026-10-07 deep-review fixes merged as PRs #63-#71 (all HIGH findings except N7). Deployed to laguna 2026-10-10.

### Fixed (Graphical SES export — review 2026-10-07 N6)

- **"Export to ISA" from the Graphical SES Creator works and produces canonical ISA data.** It could not run at all (a trailing comma inside `data.frame()` made every non-empty category throw "argument is missing, with no default"; the existing tests exercised a stub), and behind that it wrote keys nothing reads (`state`/`impact`/`welfare`, matrices `p_s`/`s_i`/`i_w`/`w_d`) in a cell format the parser cannot use. `convert_graphical_to_isa()` now emits the Standard Entry schema: stable element IDs, canonical columns with `Linked*` derived from the edges, canonical SOURCE×TARGET matrices keyed by element ID with `+strong:4`-style cells, and user-edited flags so a later ISA save keeps the canvas strength/confidence. Management nodes become Responses of type "Measure"; edges outside the canonical matrices are counted in the export metadata. `app.R` now passes the event bus to the creator, which emits an ISA change after export so the CLD regenerates.

### Fixed (JSON round trips — review 2026-10-07 N4, plus the language switch)

- **Projects survive JSON round trips with their matrices intact.** jsonlite writes matrices without dimnames, so Save-to-Local → Load-from-Local came back with nested lists (zero CLD edges, user-edited flags dropped) and a `.json` project load with dimname-less matrices (flags lost, Responses links blank). The same JSON round trip runs on **every language change** (the project is parked in sessionStorage across the reload), and that restore also skipped normalisation, leaving element tables as plain lists. Writers now add a small dimnames sidecar (`with_matrix_dimnames_sidecar()`), `normalize_json_project_data()` rebuilds real matrices (`restore_isa_matrices()`, falling back to the element ID order for older files and dropping, with a log line, matrices that cannot be placed), the language-switch restore uses the new `restore_project_from_json_text()`, and `recover_isa_data()`'s `Linked*` fallback now finds lowercased columns.

### Fixed (user-level settings per session — review 2026-10-07 N20)

- **Experience-level settings no longer leak between users.** The active level and per-setting overrides were held in one process-wide environment that every connecting browser rewrote on connect, so the last visitor dictated visible menus and AI element caps for everyone served by the same R process. The store now lives in each session's `session$userData` (resolved through Shiny's current reactive domain, so `get_level_config()` / `set_active_level_config()` keep their signatures); the process-level store remains only as the default outside a session.

### Fixed (report pipeline — review 2026-10-07 N11 / N14 / N41)

- **Reports no longer knit user text** (N11): the Markdown returned by `generate_report_content()` (project name, focal issue, element and stakeholder names) was written to an `.Rmd` and passed to `rmarkdown::render()`, so inline `` `r ...` `` or a fenced R chunk inside any of those fields ran R on the server. New `functions/report_render.R::render_report_safely()` knits only the static, user-text-free `templates/report_template.Rmd`, which emits the body with `results='asis'`; pandoc runs with `-raw_html-raw_tex-raw_attribute` and in-body YAML delimiters are escaped, so raw HTML / raw TeX / fenced raw blocks / metadata blocks are shown as text. HTML, PDF and Word all go through this path.
- **HTML reports are served per session** (N14): `register_session_report()` hands the rendered file to `session$registerDataObj()`; nothing is written to the shared, statically served `www/reports/` any more (the old timestamp-named files were readable by any client). The `app.R` session-end `www/reports` sweep is now dead code and left in place.
- **Honest LaTeX / pandoc probes** (N41): `latex_engine_available("lualatex")` replaces probes that treated `tinytex::tinytex_root() == ""` and a failing `pdflatex --version` as success; pandoc availability is checked before rendering. New translated messages `common.messages.pandoc_required` / `common.messages.latex_required`.

### Fixed (ISA batch-1 remainder — review 2026-10-07 N5 / N22 / N38 / N49 / N50)

- **Removing an element now prunes its row/column from every adjacency and user-edited matrix** (N5, `prune_element_from_matrices()` in `register_remove_observer`), so the element frames and the SOURCE×TARGET matrices stay aligned and the positional CLD builder no longer re-wires surviving edges to the wrong neighbours.
- **CLD edits reach the event bus** (N22): `app.R` now passes `event_bus` to `cld_viz_server`, and the seven edit sites emit through `notify_cld_edit()`, which sets the pipeline's skip-regeneration flag first so autosave and the stale-analysis notices fire without the CLD being rebuilt from the lossy CLD→ISA sync.
- **Adjacency Matrix Review selector uses the stored matrix keys** (N38): `ISA_MATRIX_REVIEW_CHOICES` (`es_gb`, `mpf_es`, `p_mpf`, `a_p`, `d_a`, `gb_d`, `gb_r`, `r_d`, `r_a`, `r_p`) with translated SOURCE → TARGET labels; the six forward matrices can be viewed and cell-edited again.
- **Excel import rejects an empty-but-recognised workbook before clearing module state** (N49, `saved_isa_has_elements()`).
- **R-arm name-based recovery** (N50): `recover_isa_data()` rebuilds `r_d` / `r_a` / `r_p` / `gb_r` from the responses' `Linked*` columns when the saved matrices are absent (same fallback the forward chain already had; `gb_r` built R×GB and transposed; faithful saved matrices are kept).

### Fixed (CLD→ISA sync fidelity — review 2026-10-07 N3)

- **CLD edits no longer degrade the ISA data** (`sync_cld_to_isa_data()` rewritten). Previously any CLD edit (add/merge/rename/delete node, add/delete edge, polarity change) rebuilt every adjacency matrix from the edge label alone (strength, confidence and delay lost), replaced element IDs with the positional node ids (`GB_1`), replaced names with the wrapped labels, dropped the user-edited flags and lowercased the element frames. Now: `create_nodes_df()` carries `element_id` and `name_raw` on every node; the sync resolves each node back to its ISA element (carried id → position → name match → fresh id for nodes added in the CLD), keeps the previous matrix cell and only updates its polarity, carries `user_edited_matrices` over by dimname, and preserves the previous frame's columns and case. Legacy saves whose CLD nodes lack `element_id` resolve positionally.

### Fixed (deploy + CI hygiene — review 2026-10-07 N8 / N42 / N43 / N44 / N80)

- **CI no longer passes files that test nothing** (N44): `tests/ci_run_file.R` fails a file with zero passing expectations unless it is listed with a reason in `tests/ci_allow_zero_pass.txt` (torch-only ML files, browser-driven files); `helper-00` stops under `CI=true` when `global.R` fails to load. This exposed a real gap: `functions/template_versioning.R` was sourced only inside the torch-gated ML block, so all 54 template-versioning tests skipped in CI; it is now sourced unconditionally.
- **Deploys keep the live feedback log and a writable `data/`** (N8, N42): both deploy paths preserve `data/user_feedback_log*.ndjson`, set `data/` to 775 after the permission reset, and fall back to touching `restart.txt` when `sudo` is unavailable (the manual post-deploy step). `remote-deploy.sh` now archives committed files with `git archive` like `deploy-remote.ps1`, and its `--dry-run` works without SSH. `deploy-remote.ps1 -Force` no longer prompts at the end.
- **Root-run scripts stay within this app** (N43): no more server-wide `pkill -9 -f 'shiny.*R'`, no wiping of the shared `/var/lib/shiny-server/bookmarks` and `/tmp/shiny-server`, and the global `shiny-server.conf` is only replaced with `FORCE_SHINY_CONF=1` (otherwise the diff is shown); `force-restart-shiny.sh` now also removes `.RData`; `check-deployment-status.sh` recommends the app-scoped commands.
- **Deploy archive excludes non-runtime trees** (N80): `.gitattributes` `export-ignore` for `tests/`, `.claude/`, `DTU/`, `Documents/` (except the guidance PDF the ISA module serves) and `deployment/` (except `required_packages.R`, sourced on the server).

### Fixed (bookmark restore — review 2026-10-07 N81 / N82)

- **Bookmark links can no longer crash a session or inject metadata.** With URL bookmarking the restored values come from the link itself; `onRestore` copied them with only an `is.null()` check. A non-logical autosave flag crashed the session on the first reactive flush (N82), and arbitrary metadata strings of any JSON type were stored into the project and later used in reports (N81). New `sanitize_bookmark_values()` (`server/bookmarking.R`) admits only well-typed scalars: user level from the three levels, a logical autosave flag, a plain tab id, a demonstration area from the PIMS choices, and a focal issue of at most 1000 characters with control characters removed.

### Fixed (analysis bounding — review 2026-10-07 N16 / N17)

- **Boolean attractor search respects its hard cap** (N16): the exhaustive 2^n search was bounded only by the client-supplied node limit (the slider allowed 30; a crafted input allowed anything), and `DYNAMICS_MAX_BOOLEAN_NODES` was only a default. The module clamps the input (`clamp_boolean_max_nodes()`), the slider stops at the cap, and `ses_boolean_attractors()` enforces it independently (size check now runs before the BoolNet check). The unused 2^n-vertex state-transition graph is no longer built (`transition_graph` stays in the result as `NULL`).
- **Limits-to-Growth archetypes aggregate per leverage Response** (N17): one record per (reinforcing × balancing) loop pair reached tens of thousands of rendered panels on real projects; it is now one record per Response with the coupled loops merged, and long loop lists are truncated for display (`format_loop_ids()`).

## [1.19.1] - 2026-10-08

Patch release: the first two fix batches of the 2026-10-07 deep code review. Deployed to laguna 2026-10-08.

### Fixed

- **ISA Standard Entry data loss on Save after load** (PR #60, review N1): `apply_saved_isa()` adopted loaded element IDs but never rendered form panels for them, so every collector skipped them and each `save_ex*` / `save_responses` did a full replace. Save handlers now merge by ID (`merge_collected_with_existing()`, `live_panel_ids()`, `fill_linked_from_matrix()` in `functions/isa_form_builders.R`); loaded rows and their matrix edges survive a save. Loaded rows still cannot be edited through the form (no panel rehydration) — known gap.
- **Project switch leaked the previous project's elements** (PR #60, review N2): the ISA load observer now tracks the last-seen `project_id` and clears module state (incl. Exercise 0 case info) on a real project change. Note: Shiny's `bindEvent` never compares values, so this observer re-fires on every `project_data` write (review N21, documented, deliberately kept).
- **Server-mode hardening** (PR #61, review N9/N10/N12/N13/N15/N18/N19/N56): Recent Projects folder/project observers gated to local mode and the open-folder shell call quotes its path (`open_folder_command()`); Settings → SES Models custom directory refused outside local mode (`resolve_ses_models_custom_dir()`, new i18n key `ui.modals.custom_directory_server_disabled`) with no filesystem browse roots on the server; `.ses_models_cache` keyed by directory; Decision Lens narrative escapes labels; feedback admin tables escape user text (`escape_feedback_display_cols()`) and `mark_dup` / `find_duplicates` / `recalculate` require admin; autosave-load containment via `path_is_within_root()`.
- `version_manager.R`: bump crashed on a nonexistent `Sys.POSIXct()`; replaced with `Sys.time()`.
- `DESCRIPTION` version brought back in step with `VERSION` (was 1.17.0).

### Tests

- `tests/testthat/test-isa-load-save-integrity.R` (33 assertions) and `tests/testthat/test-server-mode-hardening.R` (34 assertions), both red before the fixes. Full suite at merge: 128 files, 7989 pass, 0 fail.


## [1.19.0] - 2026-06-21

### Added (Decision Lens — QSEM-inspired interpretation layer; PRs #54 + #56, deployed to laguna 2026-06-21)

- **Decision Lens module** (`modules/analysis_decision_lens.R`, pure helpers in `functions/decision_lens.R`): a new analysis tool (Analysis Tools → Decision Lens) that turns existing graph analysis into decision-grade interpretation, in all 9 languages.
- **Factor classification (impact-vs-control axis)**: surfaces the previously **dormant** MICMAC analysis (`calculate_micmac_safe` — defined and tested but wired to no UI) as an influence-vs-dependence quadrant scatter, **dual-encoded by colour + shape** for accessibility, plus a sortable table. Reading is structural (connection polarity/strength are not used).
- **System-archetype detection** (`detect_archetypes`): **Tragedy of the Commons** (a shared State/stock drawn on by ≥2 distinct Activities → govern the shared resource, Ostrom) and **Limits to Growth** (the `GB→D` reinforcing engine checked by a Response-mediated balancing loop → leverage the Response, never "intensify the Pressure"). All detections are candidates ("confirm with stakeholders").
- **"Why this matters" narrative**: deterministic, i18n-templated text fusing a node's quadrant role × loop participation × archetype leverage. Never ML-generated (works on torch-less deployments).
- Cross-tool "next steps" links to/from the Decision Lens; 30+ new i18n keys × 9 languages; 34 new tests (`test-decision-lens.R`, `test-analysis-decision-lens-module.R`).

> **Scientifically validated** (sign-off via the `scientific-validation` skill): archetypes-as-ecological-lens confirmed (Hallett & Hobbs 2020); these archetypes on a real marine lagoon fishery confirmed (2021); Tragedy-of-the-Commons governance leverage confirmed with the Ostrom non-inevitability correction. **Deliberately deferred:** Fixes-that-Fail (not separable from Limits-to-Growth without delay/temporal data — CLDs are untimed) and Shifting-the-Burden (weak marine-SES support).

> **Release note:** `VERSION`/`VERSION_INFO.json` bumped to **1.19.0** (minor). The **WP5 financial-mechanism KB** entry below (shipped as 1.17.0 with partner sign-off, see 1.17.0) is kept here under the 1.19.0 heading, where it was originally recorded, when this section was given its release heading at the 1.19.1 tag.

### Added (WP5 Phase 1 — financial-mechanism KB; re-port of PR #10 onto v1.16.5)

- **WP5 financial-mechanism Knowledge Base** (`data/ses_knowledge_db_wp5_mechanisms.json`): 28 mechanisms from D5.2 (16 Macaronesia + 6 Tuscan + 6 Arctic), each with a 13-attribute structure (cost profile, finance flow, design parameters, evidence base, transferable lessons, applies-to-DAs, success metrics, risks/guardrails, use-in-impact-assessment, references). Includes a Posidonia oceanica `valuation_unit_values` block for the later valuation calculator.
- **`functions/wp5_kb_loader.R`**: JSON loader with cached module-level state and DA-keyed lookup helpers (`load_wp5_mechanisms_kb`, `get_mechanisms_for_da`, `get_mechanism_by_id`, `get_valuation_unit_values`, `wp5_kb_available`). Sourced from `global.R` next to `ses_knowledge_db_loader.R`.
- **`WP5_DA_CONTEXTS`** constant in `constants.R` (`c("macaronesia", "tuscan", "arctic")`).
- **Response Measures module reference pane** (`modules/response_module.R`): a new tab surfacing DA-keyed mechanism summaries from the KB; chrome strings i18n-keyed via `translations/modules/wp5_mechanisms.json`.
- **`min_app_version` project migration UX**: new projects are stamped (`functions/data_structure.R`); load handler (`server/project_io.R`) shows a one-time forward-load toast for legacy projects and a sticky downgrade warning (via `utils::compareVersion`) when a project requires a newer build than is running.
- **Tooling**: reproducible Python KB builder (`scripts/build_wp5_mechanisms_kb.py`), quality audit script (`scripts/kb_audit/audit_wp5_mechanisms.py`), and an `--allow-english-fallback=<prefix>` flag on `scripts/_i18n_audit.py` for phased i18n delivery.
- **Tests**: `tests/testthat/test-wp5-kb-loader.R` plus `min_app_version` migration tests in `tests/testthat/test-json-project-loading.R`.

> **Pending partner sign-off** — the WP5 KB carries D5.2 research/deliverable data still awaiting partner validation (see PR for the full list: mac_07/14/9 cost profiles, mac_03 blended finance, tus_04/05/06 inferred-from-practice, arc_05 research-gap, arc_06 ecolabel choice, empty success_metrics). Re-version forward at merge time.

## [1.18.2] - 2026-06-08

### Security

- **Path-traversal containment hardened on Linux** (`modules/ses_models_module.R`): `ses_model_path_is_contained()` now rejects any candidate whose path contains a `..` segment. `normalizePath(mustWork = FALSE)` does not collapse `..` for non-existent targets on non-Windows platforms, so a crafted value like `root/../escape.xlsx` could pass the `startsWith()` containment check — a defense-in-depth gap that surfaced only on the production Linux server (Windows `normalizePath` collapses it, so it was invisible in local testing). The primary whitelist gate `ses_model_path_is_in_scanned_set()` was unaffected.

### Fixed

- **Startup resilience** (`functions/translation_loader.R`): `save_merged_translations()` now falls back to a temp file and warns instead of aborting app startup when the merged-translations cache cannot be written (read-only directory / sandbox / restricted deploy).

### Changed (CI / tests)

- First green repo-root GitHub Actions test workflow (`.github/workflows/test.yml`). The full 126-file testthat suite now runs in CI via per-file process isolation (`tests/ci_run_file.R`), with Chrome + shinytest2 for the end-to-end suite. Supporting fixes: committed previously-untracked `tests/testthat/helper-source-grep.R`; `skip_if_not(file.exists())` for gitignored-`docs/` assertions in `test-p2-fixes`/`test-p3-fixes`; `officer`/`flextable` added to the CI install; and a robust rewrite of `tests/testthat/test-app-e2e.R` (real app launch, beginner-scoped navigation, startup/round-trip race handling).

## [1.18.1] - 2026-06-07

### Fixed

- **Mislabelled ISA form fields.** `modules.isa.data_entry.common.stakeholder` and `.importance` resolved to a stray "Define your project goals…" sentence and a PageRank-tooltip sentence respectively, so every element entry form (Goods & Benefits … Responses) showed wrong labels for the Stakeholder and Importance fields. Both keys are used only as field labels; corrected to short labels in all 9 languages.
- **`build_kumu_elements()` crashed on empty/missing element categories** (`functions/isa_export_helpers.R`): a length-0 `Label`/`ID` against a length-1 `Type` literal raised "arguments imply differing number of rows". Rebuilt to emit one block per non-empty category (and an empty frame when none have rows), so Kumu export works for partial models. Tests added.

## [1.18.0] - 2026-06-07

### Added — DAPSIWRM Responses/Measures (R) authoring & editing

- **Responses/Measures entry tab** in the Standard-Entry form (`modules/isa_data_entry_module.R`): create/edit/remove Response (R) elements and capture the full feedback arm — `gb_r` (Welfare→Responses), `r_d`/`r_a`/`r_p` (Responses→Drivers/Activities/Pressures). New `functions/isa_form_builders.R::build_response_matrices()` builds the four matrices with sign-aware defaults (`-` outgoing, `+` for gb_r), lowercase strength + integer confidence; `gb_r` is stored GB×R via transpose so it renders and survives re-save. Add/remove/save observers mirror the forward-chain categories; `sync_to_project_data()` now persists `responses` (fixes a silent data-loss gap).
- **Import re-derivation**: `apply_saved_isa` rebuilds responses' `LinkedGB/D/A/P` columns from imported `Matrix_*` sheets via the new `functions/matrix_from_linked.R::rederive_linked_from_matrix()`, so the form is the single source of truth and a re-save reproduces imported edges.
- **Export coverage**: `create_isa_analysis_workbook` and `build_kumu_elements` now include the Responses arm when present (guarded by `nrow>0`; 6-category exports unchanged). `write_isa_element_sheets` and `export_isa_to_workbook` already covered it.
- **Editable adjacency-matrix viewer**: the in-module "Adjacency Matrix Review" pane is now editable. New `functions/isa_form_builders.R::apply_matrix_cell_edit()` validates/normalises a typed `±strength:confidence` cell and flags `user_edited`, so per-edge strength edits persist and survive a later matrix rebuild (closes the prior editing limitation). The pane also gained its previously-missing renderer and lists the R-arm matrices.
- **Translations**: the 13 new `modules.isa.data_entry.responses.*` keys translated into all 8 non-English locales (es/fr/de/lt/pt/it/no/el).
- **Tests**: `tests/testthat/test-isa-responses-matrices.R` and `test-isa-responses-entry.R` (~45 assertions) cover the matrix build, transpose round-trip, import re-derivation, save persistence, cell-edit validation/persistence, and exports.

## [1.17.1] - 2026-06-06

### Fixed

- **Standard-Entry Excel import dropped the entire Responses/Measures (R/M) arm.** `functions/standard_entry_excel_import.R` recognised only the six forward DAPSIWR categories, so a `Responses_Measures` element sheet was never read and the `Matrix_r_d` (Responses → Drivers) feedback edges were silently orphaned — corrected DAPSIWRM exports loaded with their response nodes and feedback loop missing. The reader now maps `Responses_Measures → responses` and `recover_isa_data()` reconciles the responses category, so the faithful `Matrix_r_d` edges resolve to real endpoints. Verified end-to-end on a real export (`ISA_Export20260605 - korekcijamax.xlsx`): 39 → 44 nodes (5 Responses) with the 5 Responses → Drivers edges now rendered.
- **Export/import symmetry restored.** `functions/isa_export_helpers.R::write_isa_element_sheets()` now writes a `Responses_Measures` sheet when the model carries responses (6-category exports are unchanged), so a model with responses round-trips instead of losing the arm on re-export.
- **Legacy capitalised edge strengths silently mis-weighted.** `functions/utils.R::parse_connection_value()` returned the strength token verbatim, so a matrix cell like `+Medium:3` missed the lowercase-keyed `DYNAMICS_WEIGHT_MAP` / visNetwork width map and fell back to a default weight. The strength token is now lowercased at parse time while the matrix reader stays byte-faithful — normalisation lives at the single consumption point rather than in the faithful reader.
- **Tests**: `tests/testthat/test-standard-entry-excel-import.R` extended to cover export/read/recover of the responses arm and strength-casing normalisation (16 → 30 passing).

## [1.16.5] - 2026-05-18

### Fixed (P2 cluster)

- **`functions/ml_model_registry.R::register_model_directory` no longer silently mis-tags v2/state_dict checkpoints as 358-dim.** The auto-discovery loop torch-loaded each `.pt` file and read `dim(model$parameters[[1]])[2]`, which works for full-`nn_module` checkpoints but silently falls through to the catch-all default (358) for state_dict-format files. v2 checkpoints (314-dim) and any future format-drifted file would be registered with the wrong input_dim. Now the loader explicitly inspects `inherits(loaded, "nn_module")`, then `is.list(loaded) && !is.null(loaded$model_state_dict)`, then raw state_dict (`list of torch_tensors`), and `warning()`s on any unrecognized case so the operator notices.
- **`tests/testthat/test-entry-point-module.R` rewritten from signature-only to behavior-exercising.** The old version had 6 tests, all gated on `skip_if_not(exists(...))` and asserting only that the module's UI/server functions existed with the right parameter names. A working module body replaced with `function(...) NULL` would have passed every one. The rewrite drives the actual state machine via `testServer()`: welcome → start_guided → ep0_role_click toggle → ep0_continue → ep1_need_click → ep1_continue → start_over → restart. 12 tests, 0 failures. This is the pattern the remaining 5 brittle module tests (feedback-admin, recent-projects, template-ses, export-reports, prepare-report) should follow in v1.17.x.
- **README.md and CLAUDE.md count drift fixed.** README "45 Shiny modules" → "38 root + 9 sub". README "56+ test files" → "92 test files (~7000 assertions)". CLAUDE.md "21/21 *_module.R covered" → "21/22 (pilot_study_module pending)". CLAUDE.md "6768 assertions" → "~7000". Added an explicit note in both docs that 6 of the 21 `test-*-module.R` files are signature-only and flagged for behavior rewrite.

## [1.16.4] - 2026-05-18

### Fixed (P1-3)

- **`functions/ml_feature_engineering.R::encode_focal_issues` now sets a single bit on partial match, consistent with `encode_ecosystem_types`.** The previous implementation set multiple bits — every `FOCAL_ISSUES` entry whose name contained the user's input got a `1` — while direct matches set exactly one bit. This produced different feature vectors for semantically similar inputs ("Overfishing" → 1 bit; "fishing" → many bits) and miscalibrated inference whenever a user typed free-text issue strings that hit the partial-match branch instead of the direct-match branch. Now: partial match picks `matches[1]` (first hit), exactly like `encode_ecosystem_types`. The fix doesn't require retraining existing checkpoints because training data (KB-derived) never hit the partial-match branch — the model was always trained on single-bit encodings; the fix only brings inference into alignment.

## [1.16.3] - 2026-05-18

### Fixed (P1 + P2 from codebase review)

- **P1-5: `deployment/deploy-remote.ps1` no longer always prints "deployment successful" regardless of what happened.** The remote script now writes one of three status tokens (`full` / `sighup` / `passive`) to `/tmp/marinesabres-restart-status`; the PowerShell summary reads it and reports honestly which restart mechanism succeeded — full systemctl restart (sessions evicted), SIGHUP (workers reload, browser sessions keep old code until refresh), or passive (files on disk are new but server reload didn't happen). Includes the exact `ssh -t … sudo systemctl restart shiny-server` command to run if you want to force-evict existing sessions.
- **P1-6: `functions/ml_response_bandit.R::load_response_bandit` and `functions/ml_collaborative_filter.R::load_cf_state` distinguish "no state file" from "malformed state file".** Previously both cases silently returned a fresh-init bandit / NULL CF state, so the caller couldn't tell whether persisted learning had been lost. Now: missing file is silent (fine, normal cold start), malformed file produces a `warning()` that surfaces in the Shiny log so an operator notices.
- **P2: `functions/ml_collaborative_filter.R::recommend_cf_items` no longer collapses on a single zero-norm item.** The old guard `if (q_norm == 0 || any(norms == 0))` returned an empty data.frame whenever any single item had a zero embedding, killing the whole recommender. Now zero-norm items are masked individually (score = -Inf so they can never be in the top-k); the rest of the recommendation pipeline runs normally. The `q_norm == 0` case (degenerate query vector) still short-circuits since there's nothing meaningful to recommend.

## [1.16.2] - 2026-05-18

### Fixed (P1-4)

- **`functions/ml_inference.R` no longer silently defaults missing element types to "Activities" / "Pressures".** Five sites in `predict_batch_ml` (lines 702, 704, 797, 814, 816) and two sites in `predict_connection_ml` previously did `source_type %||% "Activities"` and `target_type %||% "Pressures"` when the caller's data was incomplete, producing confident-looking but structurally meaningless predictions. The fix:
  - `predict_batch_ml` validates `source_type` and `target_type` against `DAPSIWRM_ELEMENTS` up front. Invalid rows are dropped from inference; the result table is re-expanded to the input's full size with NA scores in those positions. An `n_invalid` attribute and a human-readable `warning_message` attribute are attached so callers can show a notification.
  - `predict_connection_ml` introduces an explicit type-resolution chain when types are NULL or invalid: (1) use the caller's value if it's a valid DAPSI(W)R(M) category; (2) call the v1.15.0 BERT classifier if the checkpoint is present; (3) fall back to the rule-based `classify_element_with_ai`; (4) if none of those works, return `structure(NULL, class="ml_skipped", reason="missing_or_unresolvable_type")` instead of guessing. Existing callers that test `!is.null(pred)` skip the result correctly.

### Notes

- This closes the last remaining "silent confident wrong answer" path in the ML inference pipeline identified by the multi-agent codebase review.
- Behavior change: a tiny minority of historical use-cases that *expected* a missing type to silently become "Activities" (e.g., quick exploratory prediction calls in scratch scripts) will now get `NULL` back and need to provide the type explicitly. This is the intended behavior — guessing the type produced unreliable suggestions in the demo.

## [1.16.1] - 2026-05-18

### Fixed (P1-1)

- **Bandit warm-start no longer collapses every reduction-type response into "low priority".** `scripts/warm_start_response_bandit.R`'s `ground_truth_priority()` previously sent every connection with `polarity == "-"` to the `low` arm. In DAPSI(W)R(M), polarity `-` means the response REDUCES its target (e.g. MPAs reduce overfishing pressure; nutrient-reduction policies reduce eutrophication) — those are typically HIGH-priority responses, not low. The bug systematically downweighted the most consequential management interventions. New heuristic uses only strength × confidence (polarity ignored): `strong + conf ≥ 4 → high`; `weak OR conf ≤ 2 → low`; else `medium`. Re-running warm-start rebalances arm updates from 66/75/612 (high/medium/low) to 141/555/57 — a healthy distribution where each arm has enough data to converge.
- **Bandit suggestion column in the priority table now shows the best-guess arm, not the explore-next arm.** v1.16.0 displayed `pred$arm` which is UCB-optimal (which arm to *explore* given current uncertainty). With warm-start having uneven sample sizes, UCB favoured undersampled arms — a "Strong, high-confidence" fisheries response could display as "low" because the `low` arm needed more data. Switched to `argmax(expected_per_arm)` for user-facing display; exploration logic still drives the underlying bandit state.

### Added

- **Bandit write-side feedback wired into response_module.R add-measure observer.** When a user adds a response measure with Effectiveness/Feasibility values, the resulting derived priority (HIGH/HIGH→high, LOW or LOW→low, else→medium) is fed back to the bandit as a positive reward via `update_response_bandit()`. State persists to `data/ml_response_bandit_state.rds`. The bandit now learns from real production sessions, not just from the KB-derived synthetic warm-start.

## [1.16.0] - 2026-05-18

### Added

- **LinUCB contextual bandit surfaces in the response-measures priority table.** `modules/response_module.R` `priority_table` renderer now adds a `BanditSuggestion` column showing each measure's predicted priority arm (`high` / `medium` / `low`) from the warm-started LinUCB bandit. Predictions are computed from a 32-dim context vector built per-row via `build_response_context()`. The bandit lives in `functions/ml_response_bandit.R`; state at `data/ml_response_bandit_state.rds` (753 KB-warm-start updates). Write-side feedback loop (update_response_bandit on user accept/reject) deferred to v1.17.0.
- **Collaborative-filter recommendations in the Graphical SES Creator.** `modules/graphical_ses_creator_module.R` details panel now renders a "Similar models also included" section whenever the user has ≥3 elements in their network. Top-5 recommendations come from truncated-SVD CF (`functions/ml_collaborative_filter.R`) on the 44 × 1458 user × item matrix warm-started from KB contexts + production templates. Clicking a suggestion adds it as a new node; type is predicted via the v1.15.0 BERT classifier (fallback "Activities" if the classifier is unavailable). Cold-start protection: the panel doesn't render below 3 seed items.
- **3 new translation keys × 9 languages for the CF UI** (`modules.graphical_ses_creator.cf_*`) and **1 new key × 9 languages for the bandit suggestion column** (`modules.response.measures.bandit_suggestion`).

### Fixed

- **`functions/ml_response_bandit.R` and `functions/ml_collaborative_filter.R` are now sourced at startup.** Both files were never wired into `global.R`'s ML startup chain in v1.15.0 — `load_response_bandit` and `load_cf_state` were undefined at runtime even though state files shipped. v1.16.0 explicitly sources both after the BERT classifier load.
- **`safe_readRDS` was undefined when `functions/ml_ensemble.R` loaded.** `functions/utils.R` was sourced at line ~911 of `global.R`, after the ML block at lines 720-790 that needs it. Pre-sourced `utils.R` inside the ML block before `ml_ensemble.R`. Ensemble predictions are now enabled in production instead of falling back to single-model.

### Notes

- All 8 ML components from the v3 abstract are now consultable from the live UI (not just available as library code). #1 base NN, #2 GraphSAGE GNN, #3 transfer-learning checkpoints (fixed in v1.15.x patch d9239d2), #4 BERT classifier (wired in v1.15.0 P0-8), #5 LinUCB bandit (this release), #6 ensemble + active learning (fixed in this release), #7 collaborative filter (this release), #8 transformer embeddings.

## [1.15.0] - 2026-05-17

### Added (Phase 3: closes the original ESP 2026 abstract's 8-component claim)

- **#2 GraphSAGE graph neural network for connection prediction.** `functions/ml_models.R` gains `graph_sage_encoder` (2-layer SAGE with mean aggregator + edge dropout) and `connection_predictor_gnn` (GNN encoder + multi-task head consuming `[h_s; h_t; h_s ⊙ h_t]`). Training: `scripts/train_connection_predictor_gnn.R` (existence-only loss, within-template 20% hold-out, 120 epochs with patience-20). Retrospective comparison vs v1.14.0 base in `docs/RETROSPECTIVE_VALIDATION.md`: **precision@5 = 0.086 vs base 0.057 (+51%); recall@10 = 0.100 vs 0.081 (+23%)**. Random baseline ≈ 0.008.
- **#4 BERT chunk-classification head for element extraction.** `functions/ml_element_classifier.R` defines `element_classifier_head` (MLP on top of frozen sentence-transformer / vocabulary text encoder) + `predict_element_category()`. Training: `scripts/train_element_classifier.R` on 1367 (text, category) pairs from the full KB. **Test accuracy 61% on 7-way classification (4.3× random baseline of 14.3%).** Strongest class Marine Processes & Functioning (88%); weakest Goods & Benefits (37%).
- **#5 Contextual bandit (LinUCB) for response-measure prioritization.** `functions/ml_response_bandit.R` implements LinUCB with 3 priority arms (high/medium/low) and a 32-dim context vector covering target type, effectiveness, feasibility, stakeholder engagement, SES size/connectivity, regional sea, and main issue. Warm-started from 251 KB response-related connections via `scripts/warm_start_response_bandit.R`. State persisted to `data/ml_response_bandit_state.rds` and updated online from real user accept/reject events.
- **#7 Collaborative filtering for SES element recommendations.** `functions/ml_collaborative_filter.R` implements truncated-SVD CF on a user × item binary matrix. Warm-started via `scripts/warm_start_cf.R` from 44 synthetic users (33 KB contexts + 4 offshore-wind contexts + 7 production templates) × 1458 unique items, density 2.7%, rank 12. `recommend_cf_items(state, seed_items, k)` returns ranked candidate items by cosine similarity to the average seed embedding.
- **#8 Pilot study instrumentation.** `modules/pilot_study_module.R` activates on `?pilot_condition=A|B` URL parameter; captures session timing, save-event element/connection counts, and a NASA-TLX questionnaire at end-of-session. Participant IDs are SHA-256 hashed at the toolbox boundary. Session payloads written to `data/pilot/<participant_id_hash>__<condition>__<iso>.json`. Analysis pipeline: `scripts/pilot_analysis.R` runs paired Wilcoxon signed-rank tests with Bonferroni correction across the three primary outcomes (n_connections_final, time_to_first_complete, NASA-TLX). Full protocol in `docs/ml_pilot_protocol.md`, consent form in `docs/ml_pilot_consent_form.md`.

### Notes

- The original ESP 2026 abstract claims eight complementary ML approaches. v1.15.0 implements all eight: deep learning (#1, v1.14.0), GNN (#2, new), transfer learning (#3, v1.14.0), BERT NLP (#4, new), RL/bandit (#5, new), ensemble feedback detection (#6, repurposed from v1.14.0 active learning + graph-cycle detection from existing `analysis_loops_module.R`), CF (#7, new), and pilot validation (#8, instrumentation new; numbers pending pilot execution).
- Honest qualifications: the GNN improvement is modest at top-of-rank; the BERT head is element-name-level, not paragraph-level; the bandit and CF are warm-started from KB-derived synthetic data and will improve as real user feedback accumulates. None of these are state-of-the-art; all are defensible in writing.

## [1.14.0] - 2026-05-17

### Added
- **Transformer-based text embeddings (Phase 2A).** `functions/ml_text_embeddings.R` gains a fifth strategy, `transformer`, which uses the R `text` package to call a sentence-transformer encoder (default `sentence-transformers/all-MiniLM-L6-v2`, 384-dim). Strategy is selected at startup in `global.R` via `MARINESABRES_EMBEDDING_STRATEGY` env var; if unset and the `text` package is installed, transformer is preferred. Falls back to `vocabulary` if the package isn't available. Caching ensures each unique element name is encoded at most once per session.
- **Similarity-guided transfer-learning fine-tuning (Phase 2B).** New `scripts/fine_tune_for_template.R` scores a target template's average similarity to the other six templates (via `calculate_template_similarity()` in `ml_template_matching.R`) and selects a learning-rate + freezing schedule: high similarity (≥0.7) → LR=5e-4, no frozen layers; medium (≥0.4) → LR=1e-4, freeze input; low (<0.4) → LR=3e-5, freeze input + hidden1. Outputs to `models/fine_tuned/<template_slug>.pt` + a `.json` metadata sidecar. Ships fine-tuned checkpoints for `coastal_lagoon`, `climate_change`, `fisheries`.
- **Retrospective validation pipeline.** `scripts/retrospective_validation.R` masks 20% of human-validated positive connections per template, ranks all candidate element pairs with the base model, and computes precision@k and recall@k. Macro-aggregates across the 7 production templates. Outputs `data/retrospective_validation_results.rds` and `docs/RETROSPECTIVE_VALIDATION.md`.
- **`docs/ML_METHODS.md` — paper-ready ML pipeline documentation.** Describes the 6-component pipeline (feature engineering, graph-structural features, multi-task neural net, ensemble + active learning, transfer learning, transformer text embeddings). Explicitly enumerates what the pipeline is **not** (no GNN message passing, no BERT-from-scratch, no RL, no collaborative filtering).
- **`docs/RETROSPECTIVE_VALIDATION.md` — measured numbers, not aspirational.** Macro-averaged precision@10 ≈ 0.057 (≈7× the ~0.008 random baseline); recall@20 ≈ 0.153 (≈5× random). Per-template variance is large (Fisheries / Offshore Wind / Caribbean Island carry the result; Climate Change / Pollution collapse to chance).

### Changed
- ESP 2026 abstract (`MARBEFES/ESP2026/abstract_Razinkovas_et_al_v2.md`) replaces the `[TBD]%` placeholder with the measured retrospective-precision number plus an honest random-baseline comparison.

### Known issues
- Ensemble checkpoints (`models/ensemble/*.pt`) trained against the v1.13.x base segfault when reloaded via the v1.14.0 retrospective validation script. Base-model retrospective numbers are unaffected; ensemble columns will reappear after retraining the ensemble against the v1.14.0 base.

### Notes
- The v1.14.0 base predictor (`models/connection_predictor_best.pt`) is a *classification* head over positive-vs-random-negative pairs; it is not optimized for *within-template ranking*. The retrospective precision@10 of ~6% reflects that mismatch and is the natural baseline for the next iteration's within-template ranking objective.

## [1.13.7] - 2026-05-17

### Fixed
- **Word-export hardcoded English headings in pims_stakeholder and response_module.** The three download handlers (`download_summary` in pims, `download_priority_report` and `download_implementation_plan` in response) wrote heading text directly to the `.docx` as English literals — non-English users got Word documents with `"Stakeholder Analysis Summary"`, `"Overview"`, `"Response Measures Priority Report"`, etc. regardless of session language. Added 10 new translation keys × 9 languages (90 entries) and wired the export code to use `i18n$t()`:
  - `common.messages.generated`, `common.messages.overview`, `common.messages.summary` (shared across modules).
  - `modules.pims.stakeholder.stakeholder_details` (pims).
  - `modules.response.measures.priority_report_title`, `total_measures`, `measures_by_priority`, `implementation_plan_title`, `response_measures_heading`, `implementation_milestones` (response).
  - Existing keys reused where the English value already matched: `modules.pims.stakeholder.stakeholder_analysis_summary`, `total_stakeholders`, `high_power_high_interest_key_players`.

This closes the Round 1 audit finding for Word-export i18n. Tested via `test-i18n-enforcement.R` and JSON validation; no R logic changes — the i18n$t() calls return the original English when no translator overrides are loaded, so default-locale exports look identical to before.

## [1.13.6] - 2026-05-17

### Fixed
- **Scenario Builder DAPSI cross-locale drift** (`modules/scenario_builder_module.R:469-477`). The "Add new node" modal's category `selectInput` stored the translated label as the value (e.g., `"Conductor"` in Spanish, `"Driver"` in English) and that value was written into `n$dapsi` + the visNetwork node `group` column. A scenario saved in Spanish would have `group = "Conductor"` while baseline CLD nodes used `group = "Drivers"` — the two never matched, breaking grouping/coloring and round-trips across language switches. Fix: `setNames()` mapping the **stable English** `DAPSIWRM_ELEMENTS` strings (`"Drivers"`, `"Activities"`, `"Pressures"`, `"Marine Processes & Functioning"`, `"Ecosystem Services"`, `"Goods & Benefits"`, `"Responses"`, `"Measures"`) to the localized display labels. New scenario nodes are now consistent with baseline CLD group convention. Closes the cross-locale-drift bug flagged in the Round 1 audit.

### Migration Note
- Existing scenarios saved before v1.13.6 may contain translated DAPSI strings in `nodes_added[[]]$dapsi`. They still render but won't share visNetwork grouping with baseline. To migrate: delete + recreate the affected nodes via the UI, or hand-edit the saved project file to replace translated labels with the English DAPSIWRM canonical strings.

## [1.13.5] - 2026-05-17

### Added
- **Pre-deploy guard against `VERSION` ↔ `VERSION_INFO.json` drift.** `deployment/pre-deploy-check.R` now reads both sources of truth and aborts with a clear error message if they disagree. This prevents recurrence of the v1.11.0-to-v1.13.3 drift that produced the stale "Version: 1.11.0 stable" App Info modal users were seeing on production. Verified both branches: passes cleanly when versions match (1.13.5 == 1.13.5); fails with `"VERSION says '1.13.4' but VERSION_INFO.json$version says '1.99.99'. Update both, then re-run."` when out of sync.

This is a tooling-only patch release; application code is unchanged from v1.13.4.

## [1.13.4] - 2026-05-17

### Fixed
- **App Info modal showed stale version "1.11.0 stable".** `VERSION_INFO.json` was last edited at the 1.11.0 release and never bumped through v1.11.2 → v1.13.3, even though `VERSION` and `DESCRIPTION` were kept in sync. The App Info modal (`server/modals.R:1395-1400`) reads `version_info$version` and `version_info$status` from this JSON, so the user-visible version display lagged 6 patch releases behind reality. Updated VERSION_INFO.json to v1.13.4 with the full session's features/fixes/metrics/migration-notes block accurately filled in.

### Notes
- The "missing version bump on VERSION_INFO.json" failure mode dates back to the v1.11.0 release. Worth adding a pre-deploy guard that compares `VERSION` against `VERSION_INFO.json`'s `version` field and aborts on mismatch (future patch).

## [1.13.3] - 2026-05-17

### Fixed
- **Deploy script `*.png` exclude was stripping the navbar logo.** `deployment/remote-deploy.sh` and `deployment/deploy-remote.ps1` both had `--exclude='*.png'` which was intended to skip `docs/images/screenshot-*.png` but also dropped `www/img/MSabres.png` (referenced at `functions/ui_header.R:21`) and `www/img/01 marinesabres_logo_transparent.png`. A v1.13.2 deploy would have rendered the production navbar with a broken-image placeholder. Tightened the pattern to `docs/images/*.png` so app UI assets ship. Verified via dry-run: `tar -tzf` now lists `./www/img/MSabres.png` and `./www/img/01 marinesabres_logo_transparent.png`.
- **Deploy script wiped accumulated production data.** Both scripts did `rm -rf $REMOTE_TARGET/*` (bash) or used `*.bak` cleanup (ps1) without preserving any state. Production-only files that get destroyed: `data/ml_training_data.rds` (~42KB of accumulated ML feedback never present in the local repo), `data/ml_feedback_log.{csv,rds}` (production deltas), and any `data/*_backup.json` files (manual saves). Added a tar-based preserve-and-restore step that snapshots matching files to `/tmp/marinesabres-preserve-$$.tgz` before clearing the target and untars them after extraction, idempotent and safe if nothing matches.

This is a deploy-tooling patch release. The application code itself is unchanged from v1.13.2; no module, schema, or i18n changes.

## [1.13.2] - 2026-05-17

### Changed
- **README screenshots refreshed** (`docs/images/screenshot-{home,visualization,layout}.png`). Replaced pre-PR-#17 screenshots with fresh full-page captures from the running v1.13.1 build, taken via headless Playwright on the clean clone. The home-page screenshot now confirms the workflow stepper renders proper translated labels ("Get Started", "Create SES", "Visualize", "Analyze", "Report") instead of the raw i18n keys that were displayed pre-PR-#17.
- **README image captions rewritten** to describe what's actually visible on screen (no functional or i18n changes).

This is a docs-only patch release; no code, schema, or behavior changes.

## [1.13.1] - 2026-05-17

### Fixed
- **Workflow stepper showed raw i18n keys instead of translated labels.** User reported seeing `modules.workflow_stepper.step_get_started`, `step_create_ses`, `step_visualize`, `step_analyze`, `step_report` literally rendered as the stepper labels. Code at `modules/workflow_stepper_module.R:279` constructs `i18n$t(paste0("modules.workflow_stepper.", step$key))` dynamically, but the 5 step-name keys were never added to `translations/modules/workflow_stepper.json` — shiny.i18n's missing-key fallback returns the key string verbatim. Added all 5 keys × 9 languages (45 translation entries). Verified visually via Playwright: stepper now renders "Get Started · Create SES · Visualize · Analyze · Report" in English (and analogous in other 8 languages).

## [1.13.0] - 2026-05-16

### ISA Data Entry Persistence — Closes Silent Data Loss + Ghost-Row Duplication

User-reported bug fixes for the Standard Entry (ISA Data Entry) module:
- **Edits in Standard Entry now actually save to the project file.** Previously the module wrote only to module-local `reactiveValues` and never to `project_data_reactive`, so the user's element entries vanished on session restart and never made it into project save files.
- **Deleting an element now removes it from the data, not just the DOM.** Previously the Remove button only called `removeUI()`; the stored data.frame row persisted invisibly, then re-rendered as a ghost panel on the next reactive recompute, leading the user to perceive duplicates.

### Added
- **`sync_to_project_data()` helper in `modules/isa_data_entry_module.R`** — writes all 6 ISA element data frames (goods_benefits, ecosystem_services, marine_processes, pressures, activities, drivers) plus adjacency_matrices, loop_connections, and case_info back to `project_data_reactive()$data$isa_data`. Called after every save_exN observer (8 sites) and from per-panel Remove handlers (6 sites) and the add_loop observer.
- **`project_id`-keyed load observer** replaces the previous unguarded `observe()`. Module saves preserve `project_id`, so the load doesn't re-fire on every write — same pattern v1.12.0 applied to pims_stakeholder and response_module.
- **`load_isa_elements_from_saved()` now also restores `loop_connections` and `case_info`** so the full ISA state round-trips through a project save/load.

### Changed
- **`register_remove_observer()` signature** (in `functions/isa_form_builders.R`) accepts three new optional arguments: `isa_data`, `data_key`, `id_prefix` (for deleting the matching row from the stored data.frame) and `on_remove` (callback, typically `sync_to_project_data`). Backward-compatible — old call sites still work as DOM-only removal.

### Fixed
- **Bug #2 — Standard Entry changes don't save to the selected project file.** Root cause: zero writes to `project_data_reactive()` in 1352 lines of `modules/isa_data_entry_module.R`. The save_exN observers wrote only to module-local `reactiveValues`. Fix: explicit `sync_to_project_data()` after each save observer. Verified via `test-json-project-loading.R` 1133/1133.
- **Bug #3 — Delete leaves elements + duplicates appear.** Root cause 1: `register_remove_observer` (functions/isa_form_builders.R:76) only called `removeUI()` — stored data.frame row was never deleted. Root cause 2: an unguarded `observe()` re-loaded `isa_data` from the saved project on every `global_data()` invalidation, resetting counters but leaving stale DOM panels — subsequent Add created duplicate IDs. Fix: row-aware Remove handler + `project_id`-keyed load observer.
- **Bug #4 — Confusing "Save Exercise N" / missing "Add" button.** Partially addressed: the underlying confusion (Save didn't actually persist) is now fixed. The UI labels remain unchanged; an explicit label/UX refresh can follow if still needed.

### Test Status at Release
- `test-isa-data-entry-module.R`: 8/8 pass.
- `test-json-project-loading.R`: 1133/1133 pass (full round-trip through save/load now exercises sync).
- `test-integration.R`: 56/56 pass.
- `test-i18n-enforcement.R`: 37/37 pass.

### Cross-Module Architectural Note
This is the third module to receive the `sync_to_project_data()` + `project_id`-keyed load observer pattern, following pims_stakeholder and response_module in v1.12.0. The architecture is now mature enough to template; see ADR-12 in `docs/ARCHITECTURE.md`. Remaining candidates: `scenario_builder_module` (deferred to follow-up).

## [1.12.0] - 2026-05-16

### PIMS + Response-Measure Persistence, Stable-Key i18n Pattern, Event-Bus Hardening

Minor release adding canonical persistence for PIMS stakeholders/engagements/communications and response measures/impacts/milestones, introducing the stable-categorical-key pattern for localized `selectInput`s (with two reference implementations), and hardening the event bus against reactive-context dependencies. Also closes two silent-misclassification bugs that mis-ranked stakeholders and response measures in non-English sessions, and fixes 10 pre-existing test failures.

### Added
- **Canonical `data$response_measures` slot** in `create_empty_project()` (`functions/data_structure.R`) — three sub-tables (`measures`, `impacts`, `milestones`) plus a `counter`, matching the response module's reactiveValues schema. `Effectiveness`/`Feasibility` hold stable categorical keys (`"HIGH"`/`"MEDIUM"`/`"LOW"`/`"UNKNOWN"`/`""`) for locale-stable priority scoring.
- **`engagements` and `communications` slots** under `data$pims` in `create_empty_project()` — matching the pims_stakeholder module schema (TitleCase columns).
- **`sync_to_project_data()` + `observeEvent(project_data_reactive()$project_id, ...)` LOAD observer** in `modules/pims_stakeholder_module.R` and `modules/response_module.R` — bidirectional sync between in-module reactiveValues and the canonical project store. Project-load keyed on `project_id` change to prevent feedback loops with same-project saves.
- **`power_interest_label()` + `translate_levels_for_export()` helpers** in `modules/pims_stakeholder_module.R`, and analogous `level_label()` + `translate_levels_for_display()` in `modules/response_module.R` — translate stable keys back to localized labels at display/export boundaries. Internal storage stays locale-independent.

### Fixed
- **Silent stakeholder misclassification in non-English sessions** (`modules/pims_stakeholder_module.R`). The `sh_power` and `sh_interest` `selectInput`s stored translated labels (e.g., `"Alta"` in Spanish); subsequent comparisons used English literals (`df$Power == "High"`), so Power-Interest grid placement, summary statistics, Word/PNG export labels, and quadrant counts were all wrong outside English. Fix: `setNames(c("", "HIGH", "MEDIUM", "LOW"), c("", i18n$t(...), ...))` for stable stored keys; all 7 comparison sites updated. Persisted data: not applicable (the module's data was ephemeral pre-fix).
- **Silent response-measure misranking in non-English sessions** (`modules/response_module.R`). Same bug class as stakeholders. `rm_effectiveness`/`rm_feasibility` `selectInput`s stored translated labels; `measures$Effectiveness == "High"` mapped to score 0 in non-English sessions, so the priority table reversed rankings for the highest-impact measures. Fix: stable keys `"HIGH"`/`"MEDIUM"`/`"LOW"`/`"UNKNOWN"` via `setNames()`; all 12 comparison sites updated via `replace_all`. Codebase-wide grep confirms zero remaining `== "(High|Medium|Low|Strong|Weak|Moderate)"` comparisons across `modules/`, `functions/`, `server/`.
- **PIMS stakeholder data was ephemeral**. The pims_stakeholder module received `project_data_reactive` but never read or wrote it — stakeholders, engagements, communications, and ID counters all lived in module-local reactiveValues and vanished on session restart. Fix: bidirectional sync as described under Added.
- **Response-measure data was ephemeral** for the same architectural reason. Fix: same pattern.
- **10 pre-existing failures in `test-reactive-pipeline.R`** (`server/event_bus_setup.R`). Each `emit_*` function read its trigger reactiveVal to compute the increment (`current <- triggers$X(); triggers$X(current + 1)`); the unwrapped read raised "Operation not allowed without an active reactive context" when called from top-level test code. Wrapped all 8 emit bodies in `shiny::isolate({...})`. Side benefit in production: emit no longer registers a reactive dependency on the very event it emits, preventing potential self-firing observer loops.
- **`ns("stale_data")` references undefined `ns` in two analysis-module server bodies** (`modules/analysis_leverage.R:129`, `modules/analysis_simplify.R:450`). Six other analysis modules correctly assign `ns <- session$ns` at server top; these two did not, so the stale-data notification would have thrown at runtime when ISA changed during a completed analysis. Fix: `session$ns("stale_data")`. Verified the other six analysis modules are clean via per-module subagent audit.
- **`usei18n` wrapper placed AFTER `ns <- NS(id)` in 11 module UI functions** — `analysis_leverage`, `analysis_intervention`, `analysis_metrics`, `template_ses`, `scenario_builder`, `local_storage` (×2 functions), `create_ses`, `cld_visualization`, `guidebook`, `export_reports`. CLAUDE.md mandates the defensive wrapper as the first statement of every UI function. Reordered all 11. Cosmetic but enforces the convention codebase-wide.
- **`debug_log()` called with silently-dropped third argument** at `modules/ai_isa/answer_processor.R:32, 37, 42, 56` (passed `"WARN"` as a severity arg; the helper signature is `function(message, context = NULL)` and drops anything beyond). Folded severity into the category string (`"AI ISA PROCESS WARN"`) so the intent appears in actual log output.
- **Schema validators in `functions/data_structure.R` checked for the wrong stakeholder schema**. `validate_pims_data` and `validate_pims_data_safe` were guarding the old lowercase numeric schema (`stakeholders$power` numeric 0–10) that no UI ever populated. Updated both validators to check the new categorical TitleCase schema (`Power` ∈ {`""`, `"HIGH"`, `"MEDIUM"`, `"LOW"`}); 2 obsolete unit tests in `test-data-structure-enhanced.R` updated to match.

### Changed
- **`data$pims$stakeholders` canonical schema** replaced — was lowercase numeric (`id`, `name`, `power=numeric()`, `interest=numeric()`, `contact_email`, ...); now TitleCase categorical (`ID`, `Name`, `Type`, `Sector`, `Contact`, `Interests`, `Role`, `Power=character()`, `Interest=character()`, `Attitude`, `EngagementLevel`, `DateAdded`) matching the only UI producer. Existing project files almost certainly have an empty old-schema data frame (no UI ever wrote the old schema), so no migration step is required for typical projects. Validators updated accordingly. Confirmed by re-running `test-integration.R:75-108` which already used the TitleCase schema.
- **PNG export labels in `modules/pims_stakeholder_module.R`** — 12 hardcoded English strings (axis labels, plot title, quadrant labels, "no data" placeholder) now use the same i18n keys the on-screen plot already used. No new translation keys required.
- **Excel / Word / CSV exports from `pims_stakeholder_module` and `response_module`** now run `translate_levels_for_export()` / `translate_levels_for_display()` on `Power`/`Interest`/`Effectiveness`/`Feasibility` columns. Users see localized labels in downloads; internal storage keeps stable keys.
- **`CLAUDE.md` Error Handling example** now shows the canonical `context_key = "common.messages.context_saving_project"` form instead of the deprecated `context = "saving project"`. Verified the key exists in `translations/common/messages.json` and matches the codebase's 38 production call sites (one legacy `context = ...` caller remains at `functions/async_helpers.R:49` with no `i18n` in scope).

### Test Status at Release
- **Affected suites all green**: `test-pims-module.R` 47/47, `test-response-module.R` 8/8, `test-data-structure-enhanced.R` 135/135 (2 tests updated for new schema), `test-integration.R` 56/56, `test-export-functions-enhanced.R` 72/72, `test-i18n-enforcement.R` 37/37, `test-reactive-pipeline.R` **120/120** (up from 110 pass + 10 errors).
- **Codebase-wide sweep clean**: `grep '== "(High|Medium|Low|Strong|Weak|Moderate)"'` across `modules/`, `functions/`, `server/` returns zero matches. The silent-misclassification bug class is fully eliminated.

### Not in This Release
- `scenario_builder_module.R` DAPSI category cross-locale drift (milder — no `==` comparison, just stale stored labels when language switches mid-session) — same `setNames` fix pattern would apply, deferred.
- Word export English headings in `pims_stakeholder_module` and `response_module` (`"Stakeholder Analysis Summary"`, `"Generated:"`, `"Overview"`, `"Stakeholder Details"`) — need new translation keys across 9 language files, deferred to a docs/i18n release.
- `init_session_data()` (`functions/utils.R:131`) returning `pims = list()` instead of the structured `create_empty_project()` schema — pre-existing inconsistency, harmless because LOAD observers guard with `is.null()`.

## [1.11.2] - 2026-04-23

### CLD Sync Hardening + i18n Context Migration

Patch release closing three review-caught gaps in the CLD direct-graph editor, eliminating English-only leaks in 38 error-notification paths, and hardening the i18n audit against dynamic-key false positives.

### Added
- **`context_key` parameter on `format_user_error`** (`functions/error_handling.R:293`) — when provided alongside an i18n translator, the key is translated via `i18n$t()`; falls back to key literal when no translator, or to the legacy `context` string when neither is set. Replaces raw-English `context` as the project's preferred pattern.
- **30 new `common.messages.context_*` i18n keys × 9 languages** (270 translation strings) covering every error-notification context used in `modules/*.R` and `server/*.R`: saving_project, loading_project, creating_new_project, loading_autosave, saving_ai_model_to_isa, analyzing_leverage_points, adding_intervention, loading_csv_data, detecting_feedback_loops, loop_detection, loading_ses_model, directory_access, local_save/load/delete, parsing_project_file, loading_sample_data, reading_excel_file, importing_file/data, parsing_connections, generating_report/html_report/pdf_report/word_document/powerpoint_presentation/pathway_report, applying_simplification, discarding_recovery, calculating_network_metrics, syncing_cld_edit.
- **5 regression tests** for the sync/merge path: `sync_cld_to_isa_data preserves all metadata columns by name-match`, `leaves metadata NA for CLD-only nodes`, `preserves Date and numeric column types`, `does not throw on malformed nodes`, and `merge_cld_nodes errors on unknown node ids` (error-code path). 4 new unit tests for `format_user_error` covering translation/fallback/preference.
- **Two new i18n audit detection patterns** (`scripts/_i18n_audit.py`):
  - `context_key = "..."` — catches all 32 migrated call sites automatically.
  - `# i18n-ref: <key>` sentinel comment — for dynamically-constructed lookups the static scanner can't follow (the CLD merge-error lookup at `cld_visualization_module.R:1097` uses `paste0(prefix, result$error_key)`). Sentinel is applied BEFORE the comment-skip guard so it can match inside R comments by design.

### Fixed
- **CLD edits were silently dropping element metadata on every save** (`functions/cld_interaction_helpers.R`). `sync_cld_to_isa_data` rebuilt isa_data dataframes with only `id/name/indicator`, wiping `description`, `stakeholder`, `importance`, `trend`, `time_horizon_start/end`, `baseline_value`, `current_value`, and `implementation_cost` columns defined in `data_structure.R:287-320`. Fix: discover extra columns from pre-sync frame and preserve via name-match. NA-fill for CLD-only nodes.
- **CLD sync coerced Date and numeric columns to character** — the metadata-preservation code used `as.character(prev[[col]][j])`, silently lossy for the `Date` and `numeric` schema fields. Fix: type-safe preallocation via `rep(prev[[col]][NA_integer_], n)` inheriting class; copy no longer coerces. Caught by two-stage code review before landing.
- **`merge_cld_nodes` error returns were raw English strings** that rendered untranslated via `showNotification(result$error, ...)` on race-condition paths (selection changes between click and confirm). Split code from display text: helper returns `list(error_key = "...", error_detail = ...)`, UI translates at the boundary via `i18n$t(paste0("modules.cld.visualization.", result$error_key))` with `sprintf("%s")` detail interpolation guarded by `grepl`. 4 error codes: `merge_need_two`, `merge_primary_not_in_selection`, `merge_unknown_ids`, `merge_cross_type`. 2 new i18n keys × 9 languages added for the latter two.
- **7 CLD sync call sites lacked `tryCatch + format_user_error`** (`modules/cld_visualization_module.R`). CLAUDE.md mandates the pattern for user-visible operations; if `sync_cld_to_isa_data` ever throws (malformed state), the uncaught exception would surface a raw Shiny stacktrace. Wrapped all 7 handlers (add_node, add_edge, rename_node, edit_edge_polarity, delete_nodes, delete_edges, merge_nodes) with uniform `debug_log(..., "ERROR")` + localized notification. Race-safe: if sync throws, `project_data_reactive(pd)` on the next line never runs, preserving prior valid state.
- **38 error-notification `context` strings were untranslated** across 14 files (7 CLD edit handlers + 31 other call sites in `project_io.R`, `import_data_module.R`, `analysis_*.R`, `prepare_report_module.R`, etc.). Lithuanian/Greek/etc. users saw prefix translated but context verbatim English ("Įvyko klaida saving project"). Migrated all 38 sites to `context_key = "common.messages.context_*"`. One site remains: `functions/async_helpers.R:49` has no `i18n` parameter available and is out-of-scope.
- **i18n audit false-flagged 33 live keys as `unused`** because the static scanner didn't recognize `context_key = "..."` (31 new Phase 2 keys + 1 Phase 1 key) or dynamically-constructed lookups (2 merge error keys). Same class of gap that caused iter-11's incident where a "prune unused keys" pass silently deleted 6 live keys. Audit now recognizes both patterns.

### Changed
- **`format_user_error` signature** now `(error, i18n = NULL, context = NULL, context_key = NULL, show_details = FALSE)` — backward-compatible addition of `context_key` between `context` and `show_details`. Legacy `context` parameter kept for the one remaining untranslatable call site.
- **`tests/testthat/test-error-handling.R`** converted from brittle `source("functions/error_handling.R")` to `source_for_test()` for path-aware loading.

### Test Status at Release
- **CLD sync helpers**: 14/14 tests in `test-cld-to-isa-sync.R` (10 existing + 4 new), 10/10 in `test-merge-cld-nodes.R` (9 existing + 1 new).
- **Error handling**: 65 assertions across all `test-error-handling.R` cases including the 4 new `context_key` tests.
- **i18n enforcement**: 13/13 pass, audit reports `missing=0 hardcoded=0 unused=110` (down from 143 pre-audit-fix).
- **Full testthat suite**: 6768 pass, 0 fail, 291 skip (up from 6487 pass, 42 fail, 304 skip at release start — +281 passing assertions, -42 failures, -13 skips thanks to the `6fb7fc2` setup.R fix).
- **CI**: green through `6fb7fc2`, no failures.

### 10 Commits in This Release
- `4dd9cda` Task 1 — i18n-ify merge_cld_nodes error returns
- `17bde9b` Task 2 — preserve all element metadata in sync_cld_to_isa_data
- `c762c95` Task 2 fix — preserve Date/numeric column types (caught by code-quality review before landing)
- `6b72dfb` Task 3 — wrap 7 CLD sync call sites in tryCatch + format_user_error
- `38849ca` Phase 1 — add context_key parameter, migrate 7 CLD sites
- `0bf0a6d` Phase 2 — migrate 31 remaining format_user_error call sites
- `47173a1` Audit — recognize context_key + i18n-ref sentinels
- `0c5304c` Docs — CHANGELOG 1.11.2 release notes
- `10e011e` Release — version bump DESCRIPTION + CLAUDE.md header
- `6fb7fc2` Tests — source 3 missing helpers in setup.R, clearing 42 pre-existing test failures (setup cascade from `library(tidyverse)` failing in `global.R:20` meant `functions/utils.R`, `functions/project_transactions.R`, and project-root `utils.R` were never loaded)

## [1.11.1] - 2026-04-22

### Test Coverage, CI, and Infrastructure Hardening

Patch release focused on internal quality: establishes 100% module signature-contract test coverage, moves CI to a working state, cleans up i18n drift, and extracts test-infrastructure helpers.

### Added
- **Signature-contract tests for all `*_module.R` files** — went from 8/21 covered to 21/21. 13 new test files following a consistent pattern that asserts UI returns valid shiny tags, IDs are namespaced, and server signatures include the conventional `(id, project_data_reactive, i18n, ..., event_bus = NULL)` params. Plan + execution record committed to `docs/superpowers/plans/2026-04-22-close-deferred-review-items.md`.
- **`source_for_test()` helper** in `tests/testthat/helper-00-load-functions.R` — sources production files into `.GlobalEnv` using path-aware resolution. 19 test files migrated to use it, removing 154 lines of copy-paste sourcing boilerplate.
- **CI enabled for the first time** — moved `i18n-validation.yml` from the app subdirectory to repo root `.github/workflows/` so GitHub Actions actually registers it. First-ever green CI run at commit `0a19170`. Gates every push on `missing=0` + `hardcoded=0` via the Python `_i18n_audit.py` script.
- **8 new `import_data_module.R` translation keys × 9 languages** (63 strings) for Excel column descriptions, using canonical DAPSIWRM element terminology from `common/labels.json` (Impulsor/Facteur/Treiber/Fator/Fattore/Drivkraft/Varomoji jėga/Κινητήρια δύναμη).
- **Unit tests for `feedback_admin`, `entry_point`, `local_storage` modules** as the pattern-establishing first three signature-contract tests.

### Fixed
- **Greek translation** `modules.ses.creation.new_to_ses_modeling`: was `"Νέο to SES modeling?"` (mixed EN/EL), now fully Greek `"Νέοι στη μοντελοποίηση SES;"`.
- **KB integrity**: 3 `"+/-"` polarity edges in offshore wind KB split into clean `+` and `-` pairs; 2 `"De facto marine refuge..."` elements moved from `impacts` to `states` (and mirrored in `build_offshore_wind_kb.py`); 1 tautological W→W edge in `macaronesia_island` deleted; 2 elements in `macaronesia_open_coast` reclassified impacts→states. Strict 19-rule DAPSIWRM validator now passes with zero invalid transitions across both KBs.
- **Orphan element** in main KB (`macaronesia_island/welfare: Recreational wellbeing from ocean access`) removed after being stranded by the W→W edge delete.
- **Rule 18 docstring** in `functions/network_analysis.R:367` updated from "Rules 1-17" to "Rules 1-18 + ExUP".
- **`test-kb-report-helpers.R`** `required_keys` list trimmed from 22 to 4 to match current `report_context.json` after the dead-key prune.
- **`helper-stubs.R` signature drift**: 8 stubs aligned with real module signatures (`isa_data_entry_server`, `pims_project_server`, `cld_viz_server`, `ai_isa_assistant_server`, `create_ses_server`, `template_ses_server`, `entry_point_server`, `graphical_ses_creator_server`). `test-modules.R` callers updated to use `project_data_reactive = ...` named args matching the real contracts.

### Changed
- **Test sourcing pattern**: 19 test files switched from inline `local({...source(...)...})` or multi-line `.xxx_test_dir <- getwd(); ...` blocks to single-line `source_for_test(c(...))` calls. Unlocks 32 previously-skipped tests in `test-reactive-pipeline.R` (30 → 6 skips) and `test-modules-comprehensive.R` (29 → 21 skips).
- **4 module server signatures** updated with trailing `event_bus = NULL` parameter (backward-compatible): `connection_review_tabbed`, `entry_point`, `feedback_admin`, `prepare_report`.
- **CLAUDE.md** test section updated: "74 test files" → "90 test files", added documentation for the `source_for_test()` helper and signature-contract test pattern.
- **`.gitignore`** extended: `/analyze_*.py`, `/audit_*.py`, `scripts/kb_{inspect,orphans,reviewer}.py`, `.claude/scheduled_tasks.lock`, `tests/testthat_results.txt` now ignored (agent-session scratch files).

### Removed
- **23 verified-unused translation keys** across 6 JSON files (`Marine Processes`, `OK`, 6 `common.buttons.*`, 3 `common.labels.*`, 7 `common.messages.*`, 2 `common.misc.*`, `loop connections`, 2 `modules.analysis.leverage.*`) — 264 lines of dead translations. Passed triple-verification: no `i18n$t()` calls, no references in `tests/`, no dynamic `paste0()` construction.
- **18 dead keys from `report_context.json`** (22 → 4 live keys, covering the regional-context modal only — the report-rendering feature those keys supported was removed earlier).
- **12 hardcoded English strings** replaced with `i18n$t()` across `feedback_admin`, `create_ses`, `isa_data_entry`, `import_data` modules.

### Test Status at Release
- **Full testthat suite**: 1882 tests, 1723 passed, 0 failed, 159 skipped (down from 164 pre-session — 32 unlocked via sourcing, 7 removed legacy, 2 fixed regressions, 0 new failures introduced).
- **New signature-contract tests**: 76 additional passing tests across 13 new test files.
- **CI (GitHub Actions)**: active at repo-root `.github/workflows/i18n-validation.yml`. Python i18n audit job runs on every push to main / PR to main.

## [1.11.0] - 2026-04-08

### Knowledge Base & Template Overhaul

Major release rebuilding all SES templates from the knowledge base, with comprehensive scientific review and data quality improvements across 7 review cycles.

### Added
- **6 rebuilt SES templates** from knowledge base contexts with full DAPSIWRM coverage (5–7 elements per category, 23–39 connections each, feedback loops, measures):
  - Fisheries (Baltic/North Sea offshore), Coastal Lagoon (Baltic/Mediterranean lagoons), Pollution (Baltic/North Sea estuaries), Tourism (Mediterranean rocky shore), Climate Change (Arctic sea ice), Offshore Wind (North Sea/Atlantic)
- **Caribbean feedback loops**: 5 welfare→driver connections closing the DAPSIWRM primary cycle
- **KB habitat enrichment**: Zostera marina in 4 Baltic coastal contexts, Cymodocea/Zostera noltei in Mediterranean lagoon, mangrove-seagrass connectivity in 2 Caribbean contexts
- **Domain-specific measures** for all 6 rebuilt templates (seasonal closures, acoustic pingers, wetland buffers, IMTA, pre-treatment systems, bubble curtains, etc.)
- **Same-type matrix support** (p_p, s_s) in template_loader.R for pressure→pressure and state→state connections
- **5 new validation tests** in test-kb-audit-fixes.R (template completeness, orphans, feedback loops, measures, Caribbean polarity)
- **Claude Code automations**: pre-deploy skill, kb-audit skill, dapsiwrm-validator subagent, auto-test hook, deployment config guard hook

### Fixed
- **Caribbean template**: renamed A10 from "IUU fishing" to "Cruise ship and yacht tourism" (element was mislabeled — all 4 connection descriptions referenced cruise ships), added polarity to 87 connections, fixed 11 description mismatches, removed 3 invalid connections, removed P13 (H2S is a consequence of Sargassum, not an independent DAPSIWRM pressure), fixed RC6→P2 description transparency
- **All templates**: removed 70+ spurious "chain completion" connections from KB data, rebuilt welfare→driver feedback with domain-matched pairing (was positional), removed orphan elements
- **Scientific accuracy**: fixed Fisheries ES002 type Provisioning→Regulating, reversed ClimateChange P006→P007 causation, retargeted Tourism R003/R004 to correct pressure, retargeted Caribbean A3/A4 from bycatch to physical damage
- **Tourism**: merged duplicate elements P002/P005 and MPF005/MPF006
- **Knowledge DB**: removed 3 inaccurate Baltic habitat entries (Z. marina absent from freshwater lagoons/estuaries/offshore), corrected Zostera noltii→noltei nomenclature
- **Downstream code**: added r_r and r_mpf to matrix_type_map (template_ses_module.R) and both matrix_maps (connection_generator.R), added "s"→"MPF" prefix mapping in visnetwork_helpers.R
- **Deployment pipeline**: fixed hardcoded razinka user in deploy scripts, added missing httr/htmltools to Dockerfile, updated test.yml (bs4Dash not shinydashboard, dropped R 4.2/4.3), removed stale CI branch names, updated checklist language count to 9

### Changed
- **Aquaculture template renamed to "Coastal Lagoon"** — template contains lagoon fishery/eutrophication activities, not aquaculture
- **Template structure**: all rebuilt templates use standardized dapsiwrm_framework format with regional_context, metadata, and measures sections
- **Test fixtures**: updated with complexity, regional_context, and metadata fields; Tourism fixture kept in elements format for format detection coverage

## [1.10.2] - 2026-03-18

### Test Suite Hardening & Function Implementation

Patch release resolving all 46 pre-existing test failures, implementing previously-stubbed functions, and expanding test coverage from 3,530 to 4,094 passing tests.

### Added
- **Project transaction functions**: `with_project_transaction()`, `with_project_transaction_batch()`, `create_isa_modifier()` in new `functions/project_transactions.R`
- **Cross-reference validation**: `validate_cross_references()`, `repair_adjacency_matrices()` for ISA data integrity
- **Connection validation with feedback**: `validate_connection_with_feedback()`, `get_valid_targets_for_ui()` for DAPSI(W)R(M) flow validation with user-friendly messages
- **Shared stale-data observer**: `create_stale_data_observer()` extracted to `functions/ui_components.R`
- **9 new test files** (398 tests):
  - `test-isa-export-helpers.R` (55 tests) — ISA workbook and Kumu export
  - `test-ui-components.R` (45 tests) — 8 shared UI builder functions
  - `test-universal-excel-loader.R` (73 tests) — Excel format detection and normalization
  - `test-cld-validation.R` (49 tests) — CLD/ISA validation edge cases
  - `test-import-data-module.R` (35 tests) — Import validation and connection parsing
  - `test-create-ses-module.R` (17 tests) — SES creation workflow
  - `test-prepare-report-module.R` (28 tests) — Report generation
  - `test-workflow-stepper-module.R` (31 tests) — Step definitions and navigation
  - `test-persistent-storage.R` (65 tests) — Save/load round-trips and file management

### Fixed
- **46 pre-existing test failures** resolved (0 remaining):
  - 19 P0 failures: implemented 5 missing transaction/validation functions
  - 12 P1 failures: implemented connection validation and UI target functions
  - 2 trailing comma syntax errors in test data.frame() calls
  - 5 SES dynamics edge cases (single-node matrices, duplicate labels, zero matrices)
  - 2 template versioning failures (function name collision with ML registry)
  - 1 flaky auto-save session ID uniqueness test
  - 1 ML ensemble error message format mismatch
  - 3 safe_render factory signature inconsistencies
  - 1 missing `common.labels.error` translation key
- **`compare_versions` name collision**: Renamed ML registry version to `compare_model_versions()` to avoid overwriting template versioning function
- **`diag()` single-node bug** in SES dynamics: `diag(scalar)` creates identity matrix of that size, not 1x1 — fixed with explicit `nrow` parameter
- **Orphan function files** wired into `global.R`: `ml_feature_cache.R`, `undo_redo.R`
- **`safe_readRDS` fallback** removed in auto_save_module (unconditional usage)
- **`shell.exec` path sanitization** added in recent_projects_module
- **Dead `import_project_rds`** function removed (bypassed safe_readRDS)
- **Constants inconsistency**: Added "Measures" to ELEMENT_SHAPES
- **Hardcoded English** in project_transactions notification and AI ISA tooltips translated
- **VERSION file path** now uses PROJECT_ROOT

### Changed
- Test suite: 3,530 → **4,094 passing tests** (+564)
- Test files: 54 → **63** (+9 new)
- Test failures: 46 → **0**

---

## [1.10.1] - 2026-03-17

### UI Polish, Consistency Fixes & Documentation Update

Patch release with topbar reorganization, connection review bug fixes, codebase consistency improvements, and complete manual updates.

### Fixed
- **Critical**: `on_amend` callback now passes delay values — user-edited delays were silently lost on save
- **Critical**: KB References modal scoping bug — `all_refs` variable inaccessible outside `tryCatch`
- **Critical**: Hardcoded "No references available" string now translated via i18n
- Standardized 26 logging calls from `log_message()`/`message()` to `debug_log()`
- Resolved 2 TODO i18n tooltip items in connection review (strength/confidence descriptions)
- Translated 27 hardcoded English strings in export modules (loops, BOT, PIMS)
- Delay toggle now persists state across tab re-renders (`isolate(rv$show_delay)`)
- Delay label uses correct translation key (`modules.connection_review.temporal_delay`)

### Added
- **About button**: Extracted from Settings dropdown into standalone topbar widget
- **KB References**: New submenu in Help dropdown with modal showing top 25 cited scientific sources
- **Connection review batches**: W→D (feedback), P→P (cascading pressures), S→S (cascading states)
- **KB Bibliography**: `docs/KB_BIBLIOGRAPHY.md` with 511 references and DOI links
- Translation keys for strength/confidence tooltips, KB references modal (all 9 languages)
- 3 new translation files: `analysis_loops.json`, `analysis_bot.json`, `pims.json`

### Changed
- **Topbar layout**: Language | Settings | Bookmark | About | Help | User
- Help dropdown moved to rightmost position (before status indicators)
- Extracted duplicated DAPSIWRM summary UI into shared `render_element_summary_ui()` function (133 lines saved)
- Removed dead function `rank_suggestions_by_relevance()` (56 lines)

### Documentation
- English user manual updated to v1.10.0 (What's New, delay attributes, KB refs, 9 languages)
- French user manual updated to v1.10.0 (Nouveautés, délai temporel, réf. BC, 9 langues)
- HTML/PDF versions regenerated via Pandoc 3.8.3
- Beginner guide, step-by-step tutorial, user guide HTML files updated

---

## [1.10.0] - 2026-03-17

### Knowledge Base Quality Review & Scientific Validation

Minor release delivering a comprehensive audit and scientific validation of the DAPSI(W)R(M) knowledge base. All 1,120 connections across 30 marine ecosystem contexts reviewed against published literature from HELCOM, ICES, OSPAR, UNEP-MAP, GCRMN, IPCC AR6, AMAP, and other authoritative sources.

### Fixed
- **68 element misclassifications** across 5 systematic patterns:
  - 17 Activities/processes reclassified from Drivers (renamed to demand-phrasing)
  - 23 ecosystem states/conditions reclassified from Pressures (invasive species presence, hypoxia, erosion)
  - 12 human economic outputs reclassified from Impacts to Welfare (shipping, energy, port services)
  - 7 natural processes reclassified from Activities to Pressures (hurricanes, GHG emissions, runoff)
  - 7 ecosystem services reclassified from Welfare to Impacts (carbon regulation, conservation value)
  - 3 near-duplicate element pairs merged
- **16 governance/SE misclassifications** in country_governance_db.json:
  - EU policy instruments moved from Drivers to Responses (Green Deal, Farm-to-Fork, Cohesion Fund)
  - Activity-phrased drivers replaced with need/demand phrasing across high-income, upper-middle, and regional groups
- **~52 polarity corrections** across all regions (e.g., warming/pollution incorrectly marked positive for ecosystem health)
- **baltic_open_coast** missing Activity→Pressure connections restored
- **Reversibility vocabulary** standardized from 7 terms to 3 (reversible, partially_reversible, irreversible)
- **2 numeric temporal_lag values** converted to categorical strings
- **90 bridge connections** added to eliminate disconnected subgraphs in all 30 contexts

### Added
- **KB validation script** (`scripts/validate_kb.py`) — automated 6-check integrity validation
- **416 orphan element connections** — reduced orphan rate from 25-51% to 0% across all contexts
- **5 new cross-ecosystem links** (North Sea, Mediterranean, Baltic, Arctic, Indian Ocean pairs)
- **6 generic fallback elements** (3 Impacts + 3 Welfare) with differentiated relevance scores
- **~86 keyword stems** across all 7 DAPSI(W)R(M) categories in keyword classification DB
- **7 context boosts** (aquaculture, shipping, coastal development, pollution, climate, invasive species, Arctic)
- **25 R connection KB patterns** (11 feedback loops, 14 pathway patterns for mineral extraction, offshore wind, invasive species, Arctic)
- **Governance elements** for 4 groups: non_eu_european (D+W), latin_american (D+W), african_coastal (W), asia_pacific (W)
- **2 regional conventions**: SPREP/Noumea (Pacific, 14 countries) and Abidjan (West Africa, 16 countries)

### Changed
- **213 connection attribute corrections** based on scientific literature review:
  - Strength recalibrated (120 downgrades for indirect links, 15 upgrades for well-documented links)
  - Confidence redistributed from 80% at levels 4-5 to bell-curve (3.1% L1, 7.8% L2, 43.8% L3, 23.6% L4, 21.7% L5)
  - Temporal lag and reversibility corrected for ~10 connections (coral recovery, genetic introgression, SCTLD)
- **R connection KB probability range** widened from 0.70-0.95 to 0.40-0.95 for better discrimination
- **Total connections**: 622 → 1,120 across 30 contexts
- **Total R KB patterns**: 112 → 137

### Knowledge Base Quality Metrics
- Element classification accuracy: 93.7% → 100%
- Orphan element rate: 25-51% → 0%
- Disconnected subgraphs: 30 contexts affected → 0
- Cross-ecosystem links: 15 → 20
- Keyword match rate: 52-66% → estimated 80%+ per category
- Connection polarity errors: ~52 → 0
- Governance groups with complete D+W coverage: 2/6 → 6/6

---

## [1.9.0] - 2026-03-16

### Delay Attribute for Connections

Minor release adding temporal delay attributes to connections, enabling users to capture time-lag relationships between DAPSI(W)R(M) elements. Full backward compatibility with existing Excel files and project data.

### Added
- **Delay constants**: `DELAY_CATEGORIES` (immediate, short-term, medium-term, long-term), `derive_delay_category()`, `delay_to_dashes()` in `constants.R`
- **Delay parsing**: Extended `parse_connection_value()` with `delay` and `delay_years` fields, backward-compatible with old numeric lag format
- **Adjacency matrix serialization**: Delay category and years stored in matrix cells as `+strength:confidence:delay:delay_years`
- **Knowledge base integration**: `temporal_lag` from KB connections mapped to delay categories via `derive_delay_category()`
- **Edge visualization**: Dash patterns for delay categories in visNetwork (immediate=solid, short-term=short dash, medium-term=medium dash, long-term=long dash)
- **Connection review UI**: Toggle, dropdown (delay category), and numeric input (delay years) on connection review cards
- **Excel/Kumu import**: Reads `Delay` and `Delay (years)` columns when present, gracefully skips when absent
- **Excel/Kumu export**: Includes `Delay` and `Delay (years)` columns in exported connection schema
- **i18n**: Delay-related translation keys added for all 9 languages (`translations/common/labels.json`, `translations/modules/connection_review.json`)
- **Backward compatibility tests**: 170+ assertions covering old Excel formats (no delay), new formats (with delay), mixed formats, numeric lag migration, and real Kumu file loading (`test-old-excel-backward-compat.R`, `test-excel-import-helpers.R`)
- **Design documentation**: Delay attribute design spec and implementation plan (`docs/specs/`, `docs/plans/`)

### Changed
- **Connection tooltip**: Updated to display delay information when available
- **`parse_connection_value()`**: Auto-migrates old numeric lag format (`+strong:4:2.5`) to delay categories

### Backward Compatibility
- Old Excel files without `Delay`/`Delay (years)` columns load without errors
- Old adjacency matrix cell format (`+strength:confidence`) parsed correctly with `delay=NA`
- Old numeric lag format (`+strength:confidence:years`) auto-converted to delay category
- No migration required for existing project data

---

## [1.8.1] - 2026-03-15

### Comprehensive Codebase Audit & Cleanup

Patch release addressing 12 issue categories discovered during deep codebase audit: critical bug fixes, duplicate definition resolution, dead code removal, test strengthening, and documentation alignment.

### Fixed
- **Critical**: `1:nrow()` on zero-row data frames crashed with "subscript out of bounds" — replaced with `seq_len(nrow())` in 7 files (`data_structure.R`, `network_analysis.R`, `template_versioning.R`, `connection_generator.R`, `analysis_leverage.R`, `graphical_ses_network_builder.R`, `isa_data_entry_module.R`)
- **Critical**: Duplicate `log_error()` definitions with incompatible signatures (`global.R` vs `error_handling.R`) — removed weaker version, fixed source scoping
- **Critical**: Duplicate `init_session_isolation()` — weaker version in `session_management.R` (using `digest(runif(1))`) was overwriting stronger SHA-256 version from `session_isolation.R`
- **Critical**: Raw `readRDS()` in auto-save recovery bypassed `safe_readRDS()` security validation
- **Important**: `el$ID` case mismatch in diagnostics (should be `el$id`) — produced NULL output silently
- **Important**: Reactive pipeline Observer 2 double-fired on ISA changes (watched both `on_isa_change` and `on_cld_update`) — now only watches `on_cld_update`
- **Important**: `utils.R` sourced with `local = TRUE` making its functions invisible globally
- **Important**: `error_handling.R` sourced with `local = TRUE` preventing `log_error`, `safe_execute` from global access

### Removed
- **Deprecated `GROUP_COLORS`/`GROUP_SHAPES`** constants with wrong color values — `get_node_colors()`/`get_node_shapes()` now use canonical `ELEMENT_COLORS`/`ELEMENT_SHAPES`
- **Dead `functions/lazy_loading.R`** (354 lines) — fully implemented module registry with zero registered modules
- **Inline `session_i18n` duplication** in `app.R` — now calls `create_session_i18n()` from `server/language_handling.R`

### Changed
- **i18n enforcement tests strengthened**: Tests 2, 3, 7 now use `expect_lte()` with ratcheted thresholds instead of always calling `succeed()`
- **Test validation expanded**: Translation file checks now validate ALL entries (were sampling only first 5-10)
- **`required_languages`** in tests updated to include Norwegian (`no`) and Greek (`el`)
- **Non-existent modules** removed from i18n test critical list (`analysis_tools_module.R`, `progress_indicator_module.R`)
- **`options(warn = -1)` removed** from test `setup.R` — was hiding real warnings across entire test suite
- **`translations/README.md`** updated with Norwegian and Greek language documentation
- **`CLAUDE.md`** server signature updated to match codebase reality (`project_data_reactive` not `project_data`)

---

## [1.8.0] - 2026-03-15

### Knowledge Base Validation & Country Governance

Minor release delivering validated SES knowledge base, country-level governance integration, graphical network builder, tutorial system, and critical bug fixes for the AI assistant workflow.

### Added
- **Country Governance Database**: 97 countries across 11 regional seas with governance and socio-economic element suggestions
- **Graphical SES Network Builder**: New module (`modules/graphical_ses_network_builder.R`) for visual CLD construction
- **Tutorial System**: Guided walkthrough module (`modules/tutorial_system.R`) with step-by-step onboarding
- **Universal Excel Loader**: Flexible SES model import from varied Excel formats (`functions/universal_excel_loader.R`)
- **ML Model Registry**: Centralized model management (`functions/ml_model_registry.R`)
- **ML Text Embeddings**: Text embedding infrastructure (`functions/ml_text_embeddings.R`)
- **Data Accessors**: Unified data access layer (`functions/data_accessors.R`)
- **Lazy Loading**: Deferred module loading for faster startup (`functions/lazy_loading.R`) *(removed in 1.8.1 — unused)*
- **DTU Integration**: DTU dynamics app and Boolean network analysis (`DTU/`)
- **SES Models Collection**: Arctic, Macaronesia, and Tuscan DA model files (`SESModels/`)
- **KB Audit Script**: Automated validation of knowledge base connections (`scripts/audit_kb.R`)
- **6 Insular Ecosystem Contexts**: Caribbean island, Pacific atoll, Indian Ocean island, Arctic island, Baltic island, Atlantic island
- **3 Additional Contexts**: Arctic island, Atlantic estuary/coast, Baltic rocky coast
- **20+ New Test Files**: Comprehensive test coverage for ML, modules, accessibility, and E2E

### Changed
- **Knowledge Database v1.1**: 620 connections across 30 contexts, all structurally validated against DAPSIWRM rules
- **Evidence-Based Connections**: Strength, confidence (1-5 scale), and temporal lag metadata across all 620 connections
- **Connection Index Remapping**: AI assistant now properly remaps indices after element removal

### Fixed
- **Critical**: App crash on "Remove unconnected elements and continue" — connection `from_index`/`to_index` pointed to stale positions after element removal, causing `subscript out of bounds` in `build_adjacency_matrices`
- **Critical**: 25 invalid DAPSIWRM flow directions in knowledge database — connections skipping framework levels (D→P, A→S, R→S) now routed through proper intermediate elements
- **Critical**: Translation file write permission denied on server deployment — `translations/` directory now set to group-writable
- 2 duplicate connections removed from mediterranean_open_coast context
- 1 orphan element reference fixed in indian_ocean_island context
- Bounds checking added to `build_adjacency_matrices` as safety net for out-of-range indices

### Knowledge Base Quality
- All 620 JSON connections pass structural validation (valid flows, types, polarity, strength, confidence)
- All 112 R KB pattern rules pass validation (valid regex, flows, probabilities)
- 8 scientifically valid "unusual" polarities reviewed and confirmed (trophic cascades, fishing displacement effects)

---

## [1.7.0] - 2026-03-14

### Security Hardening, DTU Integration & Accessibility

Major release delivering security hardening across the full stack, DTU dynamics engine integration, ML Phase 2 pipeline, WCAG 2.1 AA accessibility, and expanded i18n coverage for Norwegian and Greek.

### Security
- HTML injection / XSS fixes across 10+ files (`htmlEscape` in R, `escHtml` in JS)
- JSON input validation hardened with `safe_parse_json()`
- ML model SHA-256 checksum verification before `torch_load()`
- `eval()` safety guards added in error handling wrappers

### Added
- **DTU Dynamics Engine**: Integrated 11 functions — Laplacian, Boolean, simulation, Monte Carlo, intervention analysis, and RF importance
- **ML Phase 2 Pipeline**: 3-stage fallback (ensemble → v2 → v1 → rules), graph features, context embeddings
- **Shared UI Component Library**: `functions/ui_components.R` with 8 reusable builders
- **Test Infrastructure**: 3 critical test files — session isolation (543 lines), reactive pipeline (1075 lines), auto-save (1387 lines)
- **Visual Regression Tests**: 8 screenshot-based tests
- **Architecture Decision Records**: `docs/ARCHITECTURE.md` with 10 ADRs
- **DESCRIPTION File**: All 35 dependencies formally declared
- **Roxygen2 Documentation**: 14 previously undocumented functions annotated

### Changed
- **Module Decomposition**: ai_isa 3666 → 2108 lines (-42%), CLD viz 1817 → 1391, ISA entry 1808 → 1352
- **Event Bus Isolation**: Metadata moved to per-session `reactiveVals` for multi-user safety
- **All 8 Analysis Modules**: Wired to event bus with stale-data notifications
- **16 Module Signatures**: Standardized with `event_bus = NULL` parameter
- **Error Messages**: Patterns standardized across modules with `format_user_error()` utility

### Accessibility
- WCAG 2.1 AA color contrast fixes (3 colors corrected)
- Comprehensive ARIA: dropdown menus, modal focus traps, keyboard navigation, screen reader announcements
- Mobile touch targets (44 px minimum), responsive data tables
- Skip link and focus-visible indicators

### i18n
- Norwegian (Bokmål) and Greek (Δημοτική) translations substantially completed (~1500+ entries)
- ISA data entry module now accepts `i18n` parameter
- Hardcoded English replaced with cached i18n lookups in JS and modals
- Analysis modules show i18n "data changed" warnings via event bus

### Fixed
- **Critical**: CLD showing 0 edges despite ISA connections — adjacency matrix name mismatch (`a_d` vs `d_a`) resolved with bidirectional lookup
- **Critical**: `ml_explainability.R` syntax error (`c("D","A") =` invalid list key) prevented ML loading
- **Critical**: Dual event bus implementations reconciled — ISA→CLD→Analysis auto-propagation re-enabled (was completely disabled)
- **Critical**: Trailing commas from `stringsAsFactors` removal fixed across all data files
- **Critical**: AI assistant not emitting ISA change events after saving — CLD never regenerated; added `emit_isa_change()` to all 3 save paths
- **Critical**: `safe_renderUI` / `safe_renderDT` / `safe_renderPlot` / `safe_renderTable` / `safe_renderVisNetwork` used `eval()` with wrong environment causing "object 'input' not found" — rewritten to use `bquote()` + `quoted = TRUE`
- **Critical**: vis.js tooltip positioning broken by `backdrop-filter`, `will-change: transform`, and `position: fixed` on CSS ancestors creating containing blocks — removed all offending properties
- CLD visualization simplified: removed `bs4Card` wrappers causing tooltip offset; now uses flat flexbox layout
- Unconnected elements warning in AI assistant now correctly uses `conn$from_name`/`conn$to_name` (was using non-existent `conn$from`/`conn$to`)
- Connection review scroll: approve/reject now scrolls to next connection card (was jumping to top)
- Connection review scroll: last item in batch scrolls to "Next Category" button
- `usei18n()` calls wrapped in `tryCatch(shiny.i18n::usei18n(i18n$translator %||% i18n))` to handle custom wrapper objects
- FAQ 4th accordion item text now readable (changed `warning` to `secondary` status for contrast)
- About modal documentation links now readable (dark text on light background instead of invisible links)
- `min(loops$Length)` / `max(loops$Length)` warning when no loops detected — added empty-check guard
- Missing `common.buttons.got_it` translation key added in all 9 languages
- `format_user_error()` adopted in 23 error notification sites across 13 files
- `shiny.i18n::usei18n(i18n)` added to all 28 module UI functions
- ML prediction feedback UI (thumbs up/down) added for active learning
- ML model checksums infrastructure with `models/checksums.json` and generation script
- 10 failing ML tests resolved; `_problems/` directory cleaned
- 2 event bus API bugs fixed (`emit_isa_changed` → `emit_isa_change` in local_storage and recent_projects)

### AI Intelligence
- **ML models wired into AI assistant connection scoring** (70% ML + 30% keyword weight)
- **112-entry marine SES connection knowledge base** with literature sources covering 7 pathways
- **200+ habitat-specific element suggestions** for 15 habitats × 7 DAPSIWRM categories
- Regional sea × ecosystem type combination logic for tailored suggestions
- Negation-aware polarity detection (handles "pollution reduction", "ban on overfishing")
- TF-IDF weighted relevance scoring with 17 synonym groups
- Connections tagged with scoring method (ml+kb, ml, kb, keyword)

### Code Quality
- 631 deprecated `stringsAsFactors = FALSE` calls removed (R >= 4.4.1 default)
- All trailing commas from removal fixed across 100+ files
- 97 verbose debug lines removed from `report_generation.R`
- DTU dynamics unit tests added (90+ test cases across 20 sections)
- Load testing (`scripts/load_test.R`) and memory profiling (`scripts/memory_profile.R`) scripts added

---

## [1.6.1] - 2026-01-06

### Stability and Consistency Improvements

This release focuses on fixing critical issues identified in codebase analysis and improving code consistency across the application. No user-facing functionality changes.

### Fixed
- **Critical**: Removed duplicate `sanitize_filename()` function in `global.R`
  - Second definition at lines 1305-1328 was overwriting first
  - Lost max_length parameter functionality
  - Preserved proper implementation at lines 416-464
- **Critical**: Fixed reactive value initialization race condition in `app.R`
  - `project_data` reactive was used in observe() blocks before initialization
  - Moved all reactive value declarations to line 387 (before any observe() blocks)
  - Prevents startup crashes from race condition
- **Critical**: Consolidated duplicate constant definitions
  - Removed DAPSIWRM_ELEMENTS, ELEMENT_COLORS, ELEMENT_SHAPES duplicates from `global.R`
  - Centralized all constants in `constants.R`
  - Single source of truth for configuration values
- **Consistency**: Standardized debug logging in `server/modals.R`
  - Replaced 6 `cat()` calls with `debug_log()` for settings messages
  - Consistent with debug logging pattern across application
  - Respects DEBUG_MODE configuration

### Changed
- **Consistency**: Standardized all `source()` calls with explicit `local` parameter
  - Updated 40+ source() calls in `global.R` and `app.R`
  - Explicit scoping improves code clarity
  - Documented rationale for `local = FALSE` usage
- **Consistency**: Completed internationalization (i18n) coverage
  - Added 6 new translation keys to `translations/ui/dashboard.json`:
    - `ui.dashboard.project_overview`
    - `ui.dashboard.status_summary`
    - `ui.dashboard.network_status`
    - `ui.dashboard.project_history`
    - `ui.dashboard.isa_data_status`
    - `ui.dashboard.analysis_status`
  - Added missing key to `translations/common/misc.json`:
    - `common.misc.approve_this_connection_with_current_slider_values`
  - All 7 keys have complete translations in 8 languages (EN, ES, FR, DE, LT, PT, IT, NO)
- **Consistency**: Applied UI dimension constants throughout dashboard
  - Used `UI_BOX_WIDTH_QUARTER`, `UI_BOX_WIDTH_HALF`, `UI_BOX_WIDTH_FULL` consistently
  - Replaced hard-coded width values in `app.R`

### Added
- **Constants**: Expanded `constants.R` with DAPSIWRM framework definitions
  - `DAPSIWRM_ELEMENTS`: 7 element types from framework
  - `ELEMENT_COLORS`: 8 Kumu-style colors for element types
  - `ELEMENT_SHAPES`: 7 visNetwork shapes for element types
  - `EDGE_COLORS`: Reinforcing and opposing connection colors
  - `DA_SITES`: 3 demonstration area identifiers
  - `STAKEHOLDER_TYPES`: 6 types from Newton & Elliott (2016)
  - `UI_BOX_WIDTH_*`: UI dimension constants
- **Documentation**: Created comprehensive refactoring documentation
  - `DEPLOYMENT_REVIEW_POST_REFACTORING.md`: Full deployment compatibility analysis
  - `TEST_FAILURE_DEEP_ANALYSIS.md`: Investigation of test failures (all pre-existing)
  - Pattern documentation in `functions/error_handling.R`

### Improved
- **Code Quality**: Eliminated duplicate function definitions
- **Code Quality**: Prevented startup race conditions
- **Code Quality**: Centralized configuration management
- **Code Consistency**: Uniform source() call patterns
- **Code Consistency**: Complete i18n coverage for UI strings
- **Code Consistency**: Standardized debug logging approach

### Technical Details
- **Files Modified**: 7 (global.R, constants.R, app.R, server/modals.R, functions/error_handling.R, translations/ui/dashboard.json, translations/common/misc.json)
- **Critical Issues Fixed**: 4
- **Consistency Issues Fixed**: 7
- **Translation Keys Added**: 7 (all with 8-language coverage)
- **Source Calls Standardized**: 40+
- **Lines Changed**: +910 insertions, -350 deletions
- **Tests Passing**: 3,729 (no regressions introduced)
- **Pre-existing Test Failures**: 8 (ML context embeddings - unrelated to changes)

### Testing
- All 3,729 tests passing after refactoring
- Zero regressions introduced by changes
- Comprehensive test failure analysis completed
- All failures confirmed as pre-existing (ML module issues)

### Deployment
- All deployment scripts verified compatible
- Pre-deployment checks validate all changes
- Translation cache clearing ensures new keys loaded
- Full server restart ensures reactive fix takes effect
- See `DEPLOYMENT_REVIEW_POST_REFACTORING.md` for details

### Migration Notes
- **No Breaking Changes**: All changes are internal refactoring
- **No User Impact**: Functionality preserved exactly
- **No Configuration Changes**: Existing settings work unchanged
- **Backward Compatible**: Existing project files load without modification
- **Translation Cache**: Will be automatically cleared on deployment

### Developer Notes
- Use `debug_log(message, category)` instead of `cat()` for debug output
- Always specify `local` parameter in `source()` calls for clarity
- Add magic numbers to `constants.R` with descriptive names
- Use `i18n$t()` for all user-facing strings
- Follow error handling patterns in `functions/error_handling.R`
- Initialize reactive values before any `observe()` blocks

---

## [1.6.0] - 2025-12-26

### Major Optimization Release

This release focuses on significant codebase optimizations, refactoring, and maintainability improvements without changing user-facing functionality.

### Added
- **Server Modularization**: Created 4 new server modules for better code organization
  - `server/project_io.R` - Project save/load handlers (151 lines)
  - `server/export_handlers.R` - Data and visualization export handlers (221 lines)
  - `server/dashboard.R` - Dashboard rendering (310 lines) [pre-existing, enhanced]
  - `server/modals.R` - Modal dialog handlers (649 lines) [pre-existing, enhanced]
- **Debug Logging Control**: Added `debug_log()` wrapper for controllable debug output
  - Enable with `MARINESABRES_DEBUG=TRUE` environment variable
  - Categorized logging: DIAGNOSTICS, SESSION, AUTOLOAD
  - Silent by default in production
- **Helper Functions**: New utility functions in `utils.R`
  - `is_empty()` - Check if data frame is empty
  - `is_empty_isa_data()` - Check if ISA data structure is empty
- **Path Helpers**: Reliable file sourcing regardless of working directory
  - `PROJECT_ROOT` - Established project root directory
  - `get_project_file()` - Generate project-relative file paths
- **Constants Expansion**: Added UI and file upload constants to `constants.R`
  - UI layout constants (BOX_HEIGHT, SIDEBAR_WIDTH, PLOT_MARGINS)
  - File upload constants (MAX_UPLOAD_SIZE_BYTES)
- **Documentation**: Comprehensive optimization documentation
  - `CODEBASE_REVIEW_FINDINGS.md` - Detailed code analysis (400+ lines)
  - `OPTIMIZATION_ACTION_PLAN.md` - Implementation guide (500+ lines)
  - `CI_CD_STATUS_CHECK.md` - CI/CD monitoring guide (560+ lines)

### Changed
- **Server Function Refactoring**: Reduced main server() function by 37%
  - **Before**: 772 lines (monolithic)
  - **After**: 486 lines (modular)
  - Extracted 286 lines into dedicated server modules
- **app.R Size Reduction**: Reduced total app.R size by 27%
  - **Before**: 1,045 lines
  - **After**: 757 lines
  - Net reduction: 288 lines
- **Debug Output**: 18+ debug statements now controlled by environment variable
  - Cleaner console output in production mode
  - Easier debugging when enabled
- **File Upload Configuration**: Consolidated and centralized
  - Updated MAX_UPLOAD_SIZE_MB from 30 to 100 (matches Shiny usage)
  - Single source of truth in constants.R
- **Error Handling**: Improved error messages in I/O functions
  - Added file type validation to `read_network_from_excel()`
  - Validates .xlsx/.xls extension before attempting read
  - Clearer error messages for invalid file types
- **Constants Loading**: Fixed initialization order
  - Constants now loaded early in global.R
  - Prevents "object not found" errors
- **Source Paths**: Eliminated fragile path fallback patterns
  - Replaced 15-line fallback logic with 2-line clean solution
  - Works reliably from any working directory

### Improved
- **Code Organization**: Clear separation of concerns
  - Server logic organized by functional area
  - Export handlers in dedicated module
  - Project I/O in dedicated module
- **Maintainability**: Significantly easier to understand and modify
  - Smaller, focused functions
  - Clear module boundaries
  - Consistent patterns throughout
- **Testability**: Modular code is easier to unit test
  - Each server module can be tested independently
  - Helper functions isolated and reusable
- **Readability**: Complex code simplified
  - Magic numbers replaced with named constants
  - Complex conditionals replaced with helper functions
  - Debug logging categorized and controllable

### Technical Details
- **Lines of Code Changes**:
  - Created: +494 lines (new modules and documentation)
  - Removed: -346 lines (refactored and consolidated)
  - Net: +148 lines (improved organization worth the small increase)
- **Files Changed**: 14 modified, 7 created
- **Commits**: 5 optimization commits (d59256f, cb7d251, 062465d, de1a042, + docs)
- **Server Modules**: 4 total (up from 2)
- **Debug Statements Controlled**: 18+ (DIAGNOSTICS, SESSION, AUTOLOAD categories)

### Performance
- **No Performance Degradation**: All changes are organizational
- **Improved Startup Reliability**: Proper constant initialization
- **Cleaner Console Output**: Debug logging controlled by environment variable

### Migration Notes
- **No Breaking Changes**: All changes are internal refactoring
- **No User Impact**: Functionality preserved exactly
- **Optional Debug Mode**: Set `MARINESABRES_DEBUG=TRUE` to see diagnostic output
- **Backward Compatible**: Existing project files load without modification

### Developer Notes
- **Server Module Pattern Established**: Clear pattern for future extractions
  ```r
  # In server/module_name.R
  setup_module_handlers <- function(input, output, session, project_data, i18n) {
    # Handler implementations
  }

  # In app.R server function
  setup_module_handlers(input, output, session, project_data, i18n)
  ```
- **Debug Logging Pattern**: Use `debug_log(message, category)` instead of `cat()`
- **Constants Pattern**: Add all magic numbers to constants.R with descriptive names
- **Path Pattern**: Use `get_project_file()` for all relative file paths

---

## [1.5.2] - 2024-12-24

### Connection Review Bug Fixes

### Fixed
- Connection review module bug fixes
- Translation system improvements
- ISA data entry enhancements

---

## [1.5.1] - 2024-12-23

### Translation Framework Improvements

### Added
- Comprehensive translation framework
- Multi-language support (EN, ES, FR, IT, NO)
- Translation automation system

---

## [1.5.0] - 2024-12-20

### E2E Testing and Coverage Tracking

### Added
- End-to-end testing with shinytest2 (5 comprehensive tests)
- Coverage tracking system with 70% minimum threshold
- Enhanced CI/CD workflow with multi-platform testing
- Comprehensive testing documentation

### Changed
- GitHub Actions workflow enhanced with coverage reporting
- Test suite expanded from 348 to 353+ tests

---

## Earlier Versions

See git history for earlier version details.

---

**Note**: This CHANGELOG started with version 1.6.0. Earlier versions can be found in git commit history.
