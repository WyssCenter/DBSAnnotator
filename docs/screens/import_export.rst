Earlier visits: reports and exports
===================================

On the :ref:`Session step <setup-step>`, choosing a patient lists their visits
from the BIDS folder chosen at the top of the step (see :ref:`the patient's
visits <patient-visits>`). **Reports and exports**, under the list, makes
documents and BIDS folders from the runs chosen there. Only sessions filed in a
BIDS folder are listed, not single session files. Nothing here changes the
files it reads: it shows what is in them, and produces documents and BIDS
folders from them. Into a BIDS folder you choose it writes only what you ask it
to add, and only after you have confirmed the list of files.

The whole step scrolls as one page, so a long session table never squeezes the
rest.

.. _load-from-dataset:

Reading the BIDS folder
-----------------------

The visits are read from the BIDS folder chosen at the top of the Session step,
for the patient chosen in the **Patient** list, or for every patient with
**All patients**. Every session and notes TSV under
``sub-<participant>/ses-<session>/beh/`` is found, including older
``_events.tsv`` files. Sidecars, imaging, other datatypes and everything under
``derivatives/`` are left alone, and copies kept under ``old/``,
``sourcedata/`` and similar folders are skipped. Each file is classified by its
**columns**, not its name, so a file renamed by hand still opens as what it is,
and a file that is neither a programming session nor a notes file is left out
by name rather than loaded as a screen of blank rows.

Each session is read together with the rows the folder keeps for it: the
initial assessment from the visit's ``scans.tsv``, the target, leads and IPGs
from the patient's ``sessions.tsv``, the DBS indication from
``participants.tsv``, and the scale names from the sidecars. A report made
here therefore carries the same initial assessment and lead diagrams as a
report made during the visit.

What each choice enables
------------------------

.. list-table::
   :header-rows: 1
   :widths: 34 66

   * - Action
     - Available when
   * - Single session report
     - Exactly **one** run chosen in the list, a session rather than a notes
       file
   * - Report across visits
     - **All visits** chosen, two or more files **naming the same patient**.
       A notes file counts, so a session and its notes file give a report
       across visits
   * - Combined table (TSV)
     - **All visits** chosen, two or more files, of any patients. Notes files
       count
   * - BIDS folder (zip)
     - At least one file whose name carries a ``sub-`` entity
   * - Add to a BIDS folder
     - As above

An action that is unavailable is greyed out **and says why**, in place of its
description.

Every action has an info button beside its name. It opens a short explanation
in three parts: how the export is made, which data it needs, and which files it
creates. The button works on a greyed-out action too, so you can see what that
action would need.

.. figure:: ../_static/screenshots/reports_one_session.png
   :alt: One run chosen: the single session report and BIDS folder are
         available, the report across visits and combined table are not
   :width: 100%

   One session. The report and a BIDS folder are available; the report across
   visits and the combined table need more than one file.

**Add to a BIDS folder**, and the button of the same name on the single session
report row, file the chosen runs into another BIDS folder you already have.
What they check and write is described in :doc:`../merge_rules`.

Several visits of one patient
-----------------------------

With **All visits** chosen for a patient with two or more sessions, every action
is available and the preview shows the two figures of the report across
visits, exactly as the report will draw them. The first is the clinical scales
of each visit's initial assessment, one point per visit. The second is the
symptom and side effect ratings: every configuration of every visit, grouped
under the visit's date, with the two highest-scoring configurations of each visit banded.
Each figure has its own zoom buttons, for a long history where the
configurations crowd together.

.. figure:: ../_static/screenshots/reports_visits.png
   :alt: All visits of one patient chosen, with the clinical scales by visit
         and the session-scales figure across all of them
   :width: 100%

Different patients
------------------

With **All patients** chosen, the files listed name more than one patient, so
the report across visits stays off and says why. Combining two people into one
report across visits is a safety problem, not a formatting one. A combined
table and a BIDS folder across several patients are ordinary things to want, so
those stay available. No preview chart is drawn: one line across two patients
would read as one patient's trend.

.. figure:: ../_static/screenshots/reports_mismatch.png
   :alt: Visits of two patients listed: no preview chart, and the report across
         visits disabled with its reason
   :width: 100%

Notes alongside a session
-------------------------

A ``task-notes`` file chosen together with a session makes two files, so it
gives a **report across visits**, with the data aggregated as for any set of
visits. Each note joins the session table of the visit on its own day (when two
sessions share a day, the one under way at the note's time), placed by its own
clock time with only the Time and Notes cells filled. A note from **any other
day**, a follow-up call a week later for example, is not slipped into a visit's
table: placed by clock time alone it would read as part of a visit it did not
happen in. Such a day gets its own numbered row in the Visits table, with only
its date filled, and its own table in the session data, under its date and in
the same columns as a visit's, with only Time and Notes filled. The session
tables are the **Combined session data table** section, which is off by
default and ticked for you when a notes file is among the files chosen.

Two or more notes files with no session also give a report across visits. It has
no visits, so it says that no session TSV was imported and lists every note by
date.

The notes must name the same patient as the sessions. If they do not, the
report across visits is greyed out with the reason.

It gets its own row rather than being written into a configuration's Notes
cell,
because a note carries no configuration: attaching it to one would assert it was
recorded against stimulation settings the file never says it was. A note with no
readable timestamp is left out, since there is nowhere on a time axis to put it.

Exporting
---------

Reports offer **PDF** or **Word**. Both report kinds show the
:ref:`report sections <dialog-report-sections>` dialog first, with
:ref:`scale targets <dialog-scale-targets>` reachable from inside it. For a
notes file every section applies, so the dialog is skipped.

What the reports made here rank by:

* The **single session report** ranks only when targets are set in its **Scale
  targets** dialog. Without them nothing is ranked, and the report says so. The
  preview above it ranks by the ratings settings, so set the targets before
  exporting when the report should be ranked as the preview is.
* The **report across visits** ranks by each rating's **Better when** in the
  :ref:`ratings settings <dialog-session-scales>`, and by lower is better over
  0 to 10 only for a rating not listed there. Targets set in its **Scale
  targets** dialog replace them for that report. The preview uses the same.

Either way the report prints the targets it ranked by under the ratings figure
and the session tables; check them before filing it. A TSV does not store scale
targets, which is why they come from the settings or the dialog. The clinical
figure's axis takes each scale's range from your :ref:`clinical scales settings
<dialog-clinical-scales>`, because a TSV records scores but not ranges.

Every report export ends by asking, optionally, who recorded the session and
who rated the scales, for the attestation block. The names are not saved
anywhere else.

A report is named from its source file's own BIDS entities with the data suffix
replaced by ``_report``, so the two sort together in a directory listing:

.. code-block:: text

   sub-01_ses-20260203_task-programming_run-01_beh.tsv
   sub-01_ses-20260203_task-programming_run-01_report.pdf

A file whose name carries no ``sub-`` entity keeps its own stem rather than
having one invented for it: a wrong subject label on a clinical document is
worse than an unhelpful filename.

The report across visits spans visits, so it carries no ``ses-`` and no
``task-``; ``desc-`` is the BIDS entity for naming what a computed file is. The
label carries the date the report was made, so a report made at a later visit
does not overwrite an earlier one:

.. code-block:: text

   sub-01_desc-longitudinal20261005_report.pdf

See :doc:`../reports` for what each document contains.

**Combined table (TSV)** saves the table into the BIDS folder the files were
read from, and offers a copy elsewhere as a zip; see :ref:`the combined table
<combined-table>` for what it holds and where it goes. **BIDS folder (zip)**
lays the chosen files out as a BIDS folder in a zip; see
:ref:`bids-dataset-export`.
