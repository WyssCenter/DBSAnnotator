Reports
========

The app makes two reports, a session report for one visit and a report across visits, each in
**PDF** and in **Word** (``.docx``). Both formats are built from the same computed values, so the
two documents cannot disagree with each other, a property worth having when one is filed and the
other is edited.

Every image on this page is the real report, generated from the synthetic
example session shipped with the app.

A session report is exported from the Finish step, or from **Reports and exports** on the
Session step once a run of the patient is chosen there. Reports across visits are made from
the same place with **All visits** chosen; see :doc:`screens/import_export`.

Choosing what goes in
---------------------

Exporting asks which sections to include, and lets you set the
:ref:`scale targets <scale-targets>` at the same time. Paper size (A4 or Letter)
applies to both formats.

The patient header is always present, so a report is never anonymous.

.. _dialog-report-sections:

Report sections
~~~~~~~~~~~~~~~

.. figure:: _static/screenshots/dialog_report_sections.png
   :alt: The report sections dialog, a checkbox and one-line description per section
   :width: 44%
   :align: center

Appears when you export a report, before the save dialog, and from **Report sections** in the
settings menu. Each report kind has its own list, and the dialog title says which one you are
choosing for:

* **Session report sections**: initial assessment, symptom and side effect ratings figure,
  session data table, electrode configuration and programming summary.
* **Longitudinal report sections**: clinical scales by visit, visits table, symptom and side
  effect ratings by visit and configuration, combined session data table, electrode
  configuration, programming summary and source files.

Each section has a one-line description of what it adds. **Export** is disabled while nothing is
checked, because a report of a title page alone is not a document anyone wants. **Scale targets**
opens the :ref:`dialog-scale-targets` dialog without losing the selection, since the ranking
those targets drive is what several of these sections show.

The session report remembers its selection for the next export.

.. figure:: _static/screenshots/dialog_longitudinal_sections.png
   :alt: The report across visits sections dialog, with its seven sections
   :width: 44%
   :align: center

The report across visits opens with the same defaults every time, so a section that adds pages,
ticked once, is not carried into every later report. Three of its seven sections start unticked,
because they add pages:

* **Combined session data table** prints every configuration of every visit,
  one table per visit under its own heading.
* **Electrode configuration** draws four lead diagrams per visit, so six visits
  is roughly a page and a half of images.
* **Programming summary** gives the parameters used at each visit.

When a notes file is among the files chosen, **Combined session data table** starts ticked,
since that is where notes from a visit day are printed. For a notes file alone every section
applies, so the dialog is skipped.

Session report
--------------

Header and page-one box
~~~~~~~~~~~~~~~~~~~~~~~

The header gives the patient ID, the session date and clock span *taken from the
saved rows* with their UTC offset, and separately the date the document was
generated, the app version, and the source filename with its row count. The
session date and the generation date are distinct fields on purpose: a report
produced a fortnight later must not assert that the session happened the day the
button was pressed.

Under it, a box with the first and the last settings per side in
:doc:`contact notation <glossary>`:
contacts with their share of current, total milliamps, frequency, pulse width and
group, side by side so what changed reads across. Under them, each symptom and side
effect rating's first and last value during the visit and the last minus the first,
printed as entered, with a line saying these are ratings taken minutes apart and not a
measure of treatment response. The configurations tried, and the range of each
parameter, are in the Programming summary at the end. The last settings are named for
what they are: **Final settings** when a clinician confirmed them (see
:ref:`final-settings`), otherwise **Last setting in the file**, which nothing in the data
shows a clinician *confirmed*.

.. figure:: _static/reports/session_report_summary.png
   :alt: The page-one box: settings at the start and at the end of the session, and the response of each scale
   :width: 100%

Initial assessment
~~~~~~~~~~~~~~~~~~

The clinical scale scores entered before stimulation changes began, as a compact
two-column table, with the medications and the notes of the initial assessment under it.

.. figure:: _static/reports/session_report_baseline.png
   :alt: The initial assessment table
   :width: 60%

Session data
~~~~~~~~~~~~

*The figure* has one configuration axis shared by stacked panels: the symptom and side effect
ratings, the aggregate index (a 0 to 1 score per configuration against your
:ref:`scale targets <scale-targets>`), then the amplitude, frequency and pulse width
per side, as in the live view in the app. A parameter that never changed during
the session is stated in one line, such as "130 Hz, unchanged (both sides)",
rather than plotted flat. When targets are set, green bands mark the two
highest-scoring configurations through every panel.

.. figure:: _static/reports/session_report_session_data.png
   :alt: The session data figure: scales, aggregate index, amplitude, frequency and pulse width panels with the green bands
   :width: 100%

*The table* gives one row per side per configuration: time, group, frequency, anode,
cathode with the per-contact current share, total amplitude, pulse width, the
scale ratings, the aggregate index with its rank, and notes. Values belonging to
the configuration are printed once, not repeated per side, and the line between its two
sides is light while the rule between configurations is heavy, so each one reads as a
unit. With no targets set, nothing is ranked and the Index column is left out rather
than printed empty.

A value followed by ¹, in the table or in the page-one box, was read from the
stimulator's own session export rather than entered in the app, and a footnote
says so; see :doc:`device_exports`.

A notes file imported with the session makes a longitudinal report rather than
this one; see :ref:`notes in the longitudinal report <longitudinal-visits>`.

Under the table, the legend: what the green means, the targets, how many ratings
were taken per configuration when that differs between configurations, how far
repeat ratings of one setting differ, how the index
is computed, and the disclaimer. When a configuration was starred, the legend says the star
was given by the clinician during the visit, a clinical impression and not part of the
ranking. The legend is kept on one page, so the disclaimer is never separated from the shading
it qualifies.

.. figure:: _static/reports/session_report_page2.png
   :alt: The session data table with the ranked rows shaded, and the legend
   :width: 100%

Electrode configuration
~~~~~~~~~~~~~~~~~~~~~~~

The initial settings and the last configuration as two pairs of lead diagrams, Left and
Right of each close together, each captioned with its configuration in words,
plus a key for the anode and cathode colours. The caption matters: the drawing shows
*which* contacts are active but not how current is shared, and for current
steering the split is the configuration.

.. figure:: _static/reports/session_report_electrodes.png
   :alt: Two pairs of lead diagrams: initial and last settings for each side
   :width: 100%

Programming summary
~~~~~~~~~~~~~~~~~~~

Two short tables: the annotation span and the number of configurations tested,
then the amplitude, frequency and pulse width actually tried, one side per column.
Then the response: one column per rating, its first and last rated value and the
change between them. That is the clinical bottom line, and it cannot be recovered
from the parameter ranges alone, which is why the same table also sits in the
page-one box.

.. figure:: _static/reports/session_report_programming_summary.png
   :alt: The programming summary tables and the response table
   :width: 100%

Attestation
~~~~~~~~~~~

**Documented by** and **Rated by**, over rules to sign on. Both names are asked,
optionally, when the report is exported: who annotated the session and who rated it.
They are printed on the report and saved nowhere else; a name left empty leaves the
rule blank for a signature.

Longitudinal report
-------------------

Two or more imported files of one patient, compared across visits; a notes
file counts as one of them. See
:doc:`screens/import_export` for the screen that produces it. However the files were
picked, visits are ordered by patient and then from the earliest to the most
recent, here, in the combined table and in the BIDS export.

If the imported files name more than one patient, the report says so in a box on
page one. Combining two people into one longitudinal report is a safety problem,
not a formatting one.

Page one also carries a summary of the latest visit: its date and the final settings, when the
clinician confirmed them, or else the last setting in the file, one line per side with its
contacts. Both figures fit on page one under it, on A4 and on US Letter.

Clinical scales by visit
~~~~~~~~~~~~~~~~~~~~~~~~

One assessment per visit, so the x axis is the visit itself, labelled by its
date (with the run added only when two visits share a day). This is the "is the
patient better than last time" figure. Its axis starts at zero, since a clinical
total is a magnitude, and reaches at least the top of each plotted scale's range
when the :ref:`clinical scales settings <dialog-clinical-scales>` give one, so a
score reads against its scale. The ranges set the axis only and are never
printed. Visits are evenly spaced, not drawn to time scale.

.. figure:: _static/reports/longitudinal_report_clinical.png
   :alt: Clinical scale scores, one point per visit
   :width: 100%

.. _longitudinal-visits:

Visits
~~~~~~

The date, the program in force at the end of that visit with Left and Right on
separate lines and their contacts, headed "Final settings" when the clinician confirmed
it, the number of configurations tested, and every clinical scale entered at that
visit, one per line. How each scale moved between visits is what the figure
above shows. A day with imported notes but no session gets its own numbered row,
in date order among the visits, with only its date filled; its notes appear
under that date in the session data below. Notes from a visit day appear in that
visit's session table. Imported with no session at all, the notes
are the whole report: it says that no session file was imported and lists every
note by date.

.. figure:: _static/reports/longitudinal_report_visits.png
   :alt: The per-visit table
   :width: 100%

Symptom and side effect ratings by visit and configuration
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

Several configurations per visit, so each visit contributes a run of points.
The ticks are the configuration numbers, with each visit's date centred under its own
configurations and a rule between visits. Green bands mark the two highest-scoring
configurations of each visit, ranked within that visit only: ratings taken months apart
reflect the patient's state as much as the settings, so they are not ranked against each
other. The targets are printed under the figure, and the axis is fixed to the declared range,
so a scale sits on the same axis at every visit and a drop between visits is a drop rather
than a rescale. The clinical figure carries no bands.

.. figure:: _static/reports/longitudinal_report_session_scales.png
   :alt: Ratings for every configuration of every visit, the two best of each visit banded
   :width: 100%

Session data per visit
~~~~~~~~~~~~~~~~~~~~~~

Each visit's table, under its own heading, laid out as in the session report. The same
configurations as in the figure are shaded green: the highest and second-highest aggregate
index of that visit, with the rank under **Index (rank in this session)**, exactly as in that
visit's own session report.

.. figure:: _static/reports/longitudinal_report_page3.png
   :alt: The per-visit session tables, with the two best configurations of each visit shaded
   :width: 100%

Programming summary and source files
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

For each visit, the same tables as the session report's programming summary:
how many configurations were tested, and the amplitude, frequency and pulse
width used on each side. *Source files* lists the imported files the report was
built from: the session files with their configuration counts, then the notes files.

.. _scale-targets:

Scale targets
-------------

Ranking configurations requires knowing what "better" means for each symptom and side effect
rating, and only you know that. Each rating gets a target, **Better when**, which starts as the
target set for that rating in the symptom and side effect ratings settings (see
:ref:`dialog-session-scales`); a rating not listed there starts as Lower. Changing it in the
Scale targets dialog applies to the session or the report at hand:

Lower
   Lower is better, as for a symptom severity score.

Higher
   Higher is better, as for a function or quality-of-life score.

Closest to
   Closest to a stated value is better, as for Mood or Energy, where both too little and too
   much are worse.

Not ranked
   Left out of the ranking.

Which targets each report ranks by:

* The **session report made on Finish** ranks by the targets of the session: the ratings
  settings, as changed for that session in the dialog.
* The **session report made from Reports and exports** ranks only when targets are set in its
  dialog. A TSV does not store targets, and without them the report ranks nothing and says so.
* The **report across visits** ranks by the ratings settings, and by Lower over 0 to 10 for a
  rating not listed there, unless targets are set in its dialog for that report.

The aggregate index of a configuration is the unweighted mean of its ranked ratings: each value
is normalised into the rating's declared range, oriented by its target and clipped to 0 to 1,
where 1 is the highest score. A configuration is ranked only when every ranked rating of the
visit was assessed there, so one rated on a single item is never shaded above configurations
rated in full; it simply has no index. One rating with a target is enough to rank; with none,
nothing is ranked. The report prints this definition, the targets and the bounds each rating was
normalised into, so the number can be reproduced. What the ranking leaves out is in
:ref:`what-the-reports-do-not-say`.

.. _dialog-scale-targets:

The Scale targets dialog
~~~~~~~~~~~~~~~~~~~~~~~~

.. figure:: _static/screenshots/dialog_scale_targets.png
   :alt: The scale targets dialog, one row per rating with a minimum, maximum and a target
   :width: 49%
   :align: center

Opened by **Scale targets** in Programming, from the settings menu, from the report sections
dialog, or beside the preview of a run under **Reports and exports**.

One line per rating, under a header, gives its **Min**, **Max** and **Better when**: **Lower**,
**Higher**, **Closest to** the **Value** beside it, or **Not ranked**. Each starts from the
target in the symptom and side effect ratings settings; a change here applies to this session or
report only. **Set all** fills the column in one tap for a set of ratings that all run the
same way. **Save** keeps it. The two configurations with the highest scores are shaded, and only
configurations rated on every ranked rating are ranked. This is a score ranking only: it ignores
side effects that were not rated, and the notes.

Where the session's own data allows it, the report also prints the spread between
repeat ratings of an unchanged setting, which measures how far the index moves
when nothing changes, so that two settings closer together than that can be seen
for what they are.
