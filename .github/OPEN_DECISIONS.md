# Open decisions

Seven behaviour questions: A to F were left open by the full review in PR 199, and G was added
in November 2026. Each lists what the app does today, what the docs claim, who is affected, the
options and, where the review gave one, a recommendation. Once a question is decided, record the
decision in the table and implement it in the follow-up PR.

D and E change what is written into a patient record today, so they matter most.

| | Question | Recommendation | Decision |
|---|---|---|---|
| A | Rank a setting rated twice once? | Rank settings, within a visit | open |
| B | Report date when none is recorded | Say "date not recorded" | open |
| C | Legacy rows with a date but no time | Keep the date only | open |
| D | A side switched off | Write amplitude 0 | open |
| E | What New resets | Clear visit data, keep protocol | open |
| F | Must clinical scores be numbers? | Validate on entry, show old values | open |
| G | Rank the single session report like its preview? | None yet | open |

Line references are to branch `feat/session-ui-presets` on 30 November 2026, while
`lib/ui/session_screen.dart` and `lib/ui/import_export_panel.dart` were still being edited, so
they are approximate. Search for the named function when a line has moved.

## A. Ranking a setting rated twice

**Today.** Ranking is per block. `buildScalesChartSpec` (`lib/report/report_data.dart` ~870-937)
takes a `settingOf` map but never uses it; `computeAggregateIndex` (~126) and `rankBlocks` (~208)
in `lib/core/session/scale_scoring.dart` score and rank each block on its own. `settingOf` is
used only for the spread between repeat ratings (`replicateSpread`, `report_data.dart` ~942). The
live charts (`lib/report/entry_charts.dart` ~288) and the longitudinal report
(`lib/report/longitudinal_data.dart` ~331-352, which takes each visit's bands from its session
report data) do the same. In the bundled example
(`test/fixtures/sub-01_ses-20260203_task-programming_run-01_beh.tsv`, ranked as in
`test/ranking_values_test.dart`), blocks 6 and 7 have identical settings: block 7 is banded best
and block 6 second best, so the second-best band repeats the best setting and the best other
setting (block 2) gets no band.

**Docs claim.** Code comments say "a configuration rated twice scores once and is banded once"
(`report_data.dart` ~1240-1241) and "Blocks sharing a key are the SAME configuration rated more
than once, so they rank together" (~874-875). `docs/reports.rst` and
`docs/screens/programming_session.rst` speak of the two highest-scoring "configurations".

**Affects.** Every ranked session report (PDF and Word), the live charts and table, and the
longitudinal report, whenever a setting is rated more than once. It changes what a filed report
shows (bands and the rank in the Index cell). The TSV contract is unchanged.

**Options.**

1. Rank settings: one score per setting (the mean of its repeats), every block of that setting
   shares its rank and band, and second best is a different setting. Group only within a visit
   (file and setting), since a repeat on another day is not a replicate. Needs a choice for the
   Index cell: the setting's mean, or the block's own value beside a shared rank. Touches
   `scale_scoring.dart`, `report_data.dart`, `entry_charts.dart`, `longitudinal_data.dart`, the
   docs legend and `test/report_graphics_test.dart`.
2. Keep ranking per block: delete the unused `settingOf` parameter, fix the comments and say
   "blocks" in the docs. Small, but second best can still be the best setting again.
3. Rank per block, but take second best from a different setting. Small, harder to explain in
   the legend.

**Recommendation.** Option 1, by mean, within a visit. It is what the docs, the chart painter and
the already-computed `settingOf` intend, and today's second-best band tells the clinician nothing.

## B. Report date when no date is recorded

**Today.** When no row's `acq_time` parses, `sessionDate` falls back to the export date
(`buildSessionReportData`, `report_data.dart` ~1126-1128). That date then appears as the session
date in the PDF and Word header, footer and title, identical to "Generated on", and it decides
which notes from an older notes file count as part of the session (`report_data.dart`
~1404-1411), so notes from the export day are pulled in. The separate notes report
(`annotations_report.dart`) no longer exists. The longitudinal report prints an empty date in
its headings and period line (`longitudinal_data.dart` ~209-217), and sorts undated visits first
(~299). A date-only `acq_time` (`2026-02-03`) or one without seconds is also not read as a date
(`recordedDate`, `lib/core/timestamps.dart` ~43-55).

**When.** Only for uploaded or opened files without a readable time stamp: hand-edited legacy
rows, external files with `n/a`. Rows the app writes are always stamped.

**Docs claim.** A comment at `report_data.dart` ~626-630 says taking the date from the export
clock made a report produced a fortnight later claim the session happened that day; the fallback
brings that back. The user docs say nothing about a missing date.

**Affects.** Session and longitudinal reports made from such files. Rare, but the filed report
states a false date.

**Options.**

1. Print "date not recorded" wherever the session date appears, attach no notes by date, use the
   same wording in the longitudinal headings, and read date-only `acq_time` values. About five
   report files plus a test per report.
2. Fall back to a `ses-YYYYMMDD` label from the file name, marked as such. Only works when the
   label is a date.
3. Refuse to build the report. Too strict for an analyst who only needs the table.

**Recommendation.** Option 1. Never invent a date in a filed report.

## C. Legacy rows with a date but no time

**Today.** When a 0.4 `_events` row has a date but an empty or `n/a` time, the time becomes
`00:00:00` (`backfillAcqTime`, `lib/core/timestamps.dart` ~38). A test pins it
(`test/timestamps_test.dart` ~78, "a missing time defaults to midnight rather than failing"). A
time of `NaN` instead drops the date, which is inconsistent. The invented midnight then spreads:
the Time column shows 00:00:00, the row sorts first, the session span and gaps grow by hours,
and the value is written as if recorded into new `_beh.tsv` files on export or merge, into
`scans.tsv` and into the combined table.

**Docs claim.** The schema and `docs/output_format.rst` say the old date and time cells are read
into one `acq_time`; neither mentions midnight.

**Affects.** Only legacy files with a missing time, most likely hand-edited. Rare, but the
invented time reaches new files and reports.

**Options.**

1. Keep the date only: `acq_time` becomes `2026-02-03`, reports show no time and leave the row out
   of span and gaps, and `scans.tsv` writes `n/a` there because BIDS needs a full time. Treat a
   `NaN` time the same way. Touches `lib/core/timestamps.dart`, `lib/core/session/session_row.dart`
   (~150), `lib/core/annotation.dart` (~23), `lib/ui/bids_export.dart`, the schema text and the
   tests.
2. Write no `acq_time` when the time is missing. Loses the recorded date.
3. Keep midnight and warn on load. The invented time still spreads into exports.

**Recommendation.** Option 1. It keeps exactly what was recorded and never invents a time.

## D. A side switched off

**Today.** There is no way to record a side as switched off. The per-side on/off checkbox the
review looked at is now a lock (`_SideInputs.enabled`, `lib/ui/session_screen.dart` ~190; the
lock button ~2430-2450): the title reads "(locked)", and the side's fields and lead drawing are
dimmed and ignore input. `_stimCells` (~545) ignores it and writes the side's frequency,
contacts, amplitude and pulse width, which is what a lock means. The TSV has no "off" marker, so
a side that was off during a configuration can only be recorded with its programmed values, and
reports, charts, ranking, the combined table and the setting key all treat that side as
stimulating. Two blocks that differ only by one side being off count as the same setting.

**Docs claim.** `docs/screens/programming_session.rst` ("Locking a side") says a locked side is
not switched off and that every configuration saved in the meantime records it with the values
shown. Nothing says how to record a side that was off.

**Affects.** Every block recorded with a side switched off, which is common when testing one
side at a time. The filed report states stimulation that was not delivered.

**Options.**

1. For an off side, write amplitude `0` and keep the contacts, frequency and pulse width: the
   program stays, the output is 0 mA, and reports can show it as off. The setting key then
   differs, as it should. No column change. Touches `session_screen.dart`, the schema's amplitude
   text, `docs/screens/programming_session.rst`, a report wording change and a widget test.
2. Write `n/a` in all five cells. Simple, but "off" then looks like "not recorded" and the side
   disappears from the report.
3. Keep writing the values, as the lock does, and say in the docs that a side switched off
   cannot be recorded. Leaves the record wrong.

**Recommendation.** Option 1. It records what was delivered and stays distinct from missing data.

## E. What New resets

**Today.** In the session screen, **New session** (`_newSession`, `lib/ui/session_screen.dart`
~1300; its button ~2707) starts a new file and resets the recorded rows, the configuration being
edited, the run, the initial-assessment markers and the seeding flag. Everything else stays on
screen: the indication, target, leads and IPGs, both sides' stimulation (contacts, values, split,
lock), the program, the clinical scale names and scores, the symptom and side effect ratings with
their bounds and slider values, the medications, both notes and the final-settings choice.
Leaving the Initial assessment step then saves what is on screen into the new file
(`_saveInitial`, ~606).

The visit data is cleared by `_clearVisitInputs` (~1229-1262), which empties the indication,
target, stimulation, scales, medications, notes, program, seeding flag and final-settings choice,
and puts back the default lead and IPG. It runs only when another patient is chosen before a
session has started (the Patient menu ~2600, or a typed patient ID that no longer matches the
patient prefilled, ~322-330), and when the patient ID of an open session is changed and the user
answers **Different patient** on the way out of the Session step (`_followNewName` ~1376-1412,
`_askSamePatient` ~1419). Pressing **New session** after typing another patient's ID goes
straight to `_newSession`, so it keeps the previous patient's inputs on screen. There is no
separate notes screen any more.

`docs/screens/programming_session.rst` (Session step, "Changing the patient or the folder after
the start") describes the question asked by **Next**. `test/patient_prefill_test.dart` pins the
clearing when another patient is chosen; no test was found that pins what **New session** itself
carries over.

**Affects.** Anyone pressing New session for the next patient without going through the patient
question. Risk of one patient's data in another's record.

**Options.**

1. Clear what belongs to the visit, keep what belongs to the protocol. Clear: clinical scores
   (keep the scale names), both notes, both sides' stimulation, the seeding flag, the "leaves on"
   choice, the program, the session-scale slider values and omitted flags. Keep: task,
   session-scale definitions and targets, electrode models. One helper and a widget test that
   starts a new session and finds nothing carried over.
2. Clear only measured values (scores, notes, "leaves on") and keep the stimulation, for
   continuity within one patient's day.
3. Ask at New whether to carry over the previous settings.

**Recommendation.** Option 1. Carrying data into another patient's record is the worse failure,
and a second run for the same patient is usually started with Open.

## F. Must clinical scores be numbers?

**Today.** The baseline clinical score is a text field with a numeric keyboard hint but no
validation (`lib/ui/session_screen.dart` ~3118-3128); `_saveInitial` (~606) writes the value as
typed (trimmed) into `scale_value`, and a comma decimal is not converted, unlike the session
scales. A blank score drops the scale from the baseline (`buildInsertRows`,
`lib/core/session/session_file.dart` ~126-133). The session report prints the value as typed.
The longitudinal report parses it as a number and silently skips anything else
(`lib/report/longitudinal_data.dart` ~219-223), so `12,5`, `ca. 20` or `-` vanish from the
clinical figure and the Visits table. Ranking never uses clinical scores. The combined table
passes the value through.

**Docs claim.** The schema types `scale_value` as a string, "or `n/a` when the scale was not
assessed". `docs/output_format.rst` shows an analysis that assumes numbers. Nothing says the
value must be numeric.

**Affects.** New baseline entries (especially with comma decimals or free notes such as
"20 (on meds)"), uploaded and legacy files, and the longitudinal report, which can omit a
recorded score without saying so.

**Options.**

1. On entry: read a comma as a decimal point, refuse to save a baseline with a non-numeric
   score (as out-of-range stimulation is refused), optionally warn outside the scale's range. For
   existing files: the longitudinal report prints a non-numeric value as written and notes that
   it is not plotted. The schema type stays string (legacy cells and `n/a`), with "a number, or
   `n/a`" in the description. Consider writing a blank score as `n/a`, as session scales do.
2. Allow free text on purpose: every report shows the value as written and plots numbers only.
   Needs a schema and docs statement; analysts' numeric pivots break.
3. Validate on entry only; the longitudinal report keeps dropping old non-numeric values.

**Recommendation.** Option 1. Scores are totals of validated instruments and analysts need
numbers, while values already recorded must be shown, never dropped.

## G. The single session report and its preview

**Today.** On **Reports and exports**, the preview of one visit ranks its configurations with
`_targetsOrDefault` (`lib/ui/import_export_panel.dart` ~230-235): the targets confirmed in the
**Scale targets** dialog, or else each rating's **Better when** from the ratings settings, with
lower is better over 0 to 10 for a rating not listed there (`defaultScalePrefsFor`,
`lib/core/session/scale_scoring.dart` ~234-258). Its charts are banded, and a "Scale targets:"
line is shown under them (~947-953, `targetsNote` in `lib/ui/preview_parts.dart` ~352).

The single session report made from the same panel is built with `_targets` instead
(`_buildSessionReport`, ~290-298). That stays null until targets are confirmed in the Scale
targets dialog, opened from the button above the preview or from the report sections dialog
(`onEditTargets`, ~284), and choosing another visit clears it (`_select`, ~195-199). Without
targets, `buildSessionReportData` ranks nothing and prints `kNoTargetsText`
(`lib/report/report_data.dart` ~473): "Scale targets: none set, so no ranking was applied. Open
this session in the app and set a target per scale to rank the configurations." The fallback is
left out on purpose (comment at `report_data.dart` ~1232-1235). So the preview the clinician has
just looked at shows banded configurations, and the report made from it ranks none.

From the same panel, the report across visits uses `_targetsOrDefault` and prints the targets it
used (~430; `rankingTargets` in `lib/report/longitudinal_data.dart` ~120-125), and so does the
last-visit card (`LastVisitCard`, `preview_parts.dart` ~231-262). The session report made on
Finish ranks by the visit's own rating targets (`_scalePrefs`, `lib/ui/session_screen.dart`
~376).

**Docs claim.** `docs/reports.rst` ("Which targets each report ranks by") and
`docs/screens/import_export.rst` describe the difference and tell the reader to set the targets
before exporting.

**Affects.** Every single session report made from Reports and exports without confirming
targets: the filed report ranks nothing while the preview above it was ranked. The TSV contract
is unchanged.

**Options.**

1. Build the report with the preview's targets (`_targetsOrDefault`) and print them, as the
   report across visits does. Report and preview agree; the report then ranks by targets nobody
   confirmed for that file, which is what the comment at `report_data.dart` ~1232 was written
   against.
2. Rank the preview only once targets are confirmed, as the report does, and say so under the
   preview. Report and preview agree; nothing is ranked until the dialog is confirmed.
3. Keep both, and say before export that the report will not be ranked until targets are
   confirmed, for example in the report sections dialog.

**Recommendation.** None yet.
