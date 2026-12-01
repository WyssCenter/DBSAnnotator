Data files (TSV and BIDS)
=========================

Everything the app records is written as **tab-separated text**, with a JSON
sidecar beside it describing every column. There is no proprietary container, no
binary blob and no export step that can silently drop a field: what you see in
the file is what was recorded.

Filenames
---------

Filenames follow the `BIDS <https://bids.neuroimaging.io/>`_ entity convention:

.. code-block:: text

   sub-<subject>_ses-<session>_task-<task>_run-<NN>_beh.tsv
   sub-<subject>_ses-<session>_task-<task>_run-<NN>_beh.json

The session label is the visit date (``YYYYMMDD``) unless you give another one,
such as ``preop`` or ``3mo``, when recording into a dataset.

with two task values:

``task-programming``
   A full session: stimulation parameters and scale ratings per configuration.

``task-notes``
   An annotations-only session: timestamped free text, nothing else.

For example:

.. code-block:: text

   sub-01_ses-20260203_task-programming_run-01_beh.tsv
   sub-01_ses-20260203_task-notes_run-01_beh.tsv

``run`` tells apart several sessions of one patient with the same session label,
task and acquisition. The app numbers runs per patient, session label, task and
acquisition: the first is ``run-01``, and a new session with the same ones is saved
as the next free run. It is an *index*, so it is reduced to digits and zero-padded.
The subject label is sanitised to alphanumerics, so a typed ``/`` or ``..`` cannot escape into the
path.

.. note::

   Files written by version 0.4 (the earlier desktop application) end in
   ``_events.tsv`` and spell three columns ``block_ID``, ``session_ID`` and
   ``program_ID``. They open as they are.

.. _example-bids-folder:

An example BIDS folder
----------------------

The repository holds a complete, synthetic example: two visits of one patient
with obsessive-compulsive disorder, each saved as ``run-01`` of its session,
written by the app's own export code, in
`test/fixtures/bids <https://github.com/WyssCenter/DBSAnnotator/tree/main/test/fixtures/bids>`_.
It is the folder the tests read back, so it always matches what the current
version writes, and it is a convenient place to try an analysis before you
have data of your own. No value in it comes from a real patient.

.. include:: _generated/example_bids_tree.inc.rst

.. _where-values-live:

Where each value lives
----------------------

A session is saved inside a BIDS folder as four tables, so that nothing is
repeated on every row:

``participants.tsv``, one row per patient
   The ``participant_id`` and the patient's ``dbs_indication``.

``sub-<label>/sub-<label>_sessions.tsv``, one row per visit
   What cannot change within a visit: the anatomical ``target``, the lead
   and IPG models of each side, and where each IPG is implanted
   (``left_ipg_position``, ``right_ipg_position``: ``Left chest``,
   ``Right chest``, ``Left abdomen`` or ``Right abdomen``, empty when not
   recorded). They are kept per visit, not per patient, because a
   reimplantation can change them.

``sub-<label>/ses-<label>/sub-<label>_ses-<label>_scans.tsv``, one row per run
   The **initial assessment** of each run: the ``medications``, the
   stimulation the patient arrived on, the clinical scales rated before any
   change, and the initial notes. A visit can have more than one run on the
   same day (``run-01``, ``run-02``), for example before and after a dose, and
   each keeps its own assessment. Files written before this layout keep the
   initial assessment in ``sessions.tsv``; the app still reads them.

``sub-<label>/ses-<label>/beh/..._beh.tsv``, one row per configuration
   Each stimulation configuration tried during the run, with its ratings.

The ``beh/`` file is **wide: one row per configuration, one column per scale**.
Each scale gets a ``scale_<name>`` column holding the rating alone:

.. include:: _generated/example_rows.inc.rst

.. include:: _generated/scale_columns.inc.rst

Which scales a visit rates depends on the indication, so two files can have
different scale columns. ``pandas.concat`` lines them up by name and fills the
gaps with ``NaN``, so pooling files needs no reshaping:

.. code-block:: python

   import pandas as pd

   files = [pd.read_csv(p, sep="\t", na_values=["n/a"]) for p in paths]
   pooled = pd.concat(files, ignore_index=True)

To bring in the visit's columns, join on ``session_id`` from the visit table;
the combined table (see :ref:`combined-table`) does this for you.

Which rows are which
~~~~~~~~~~~~~~~~~~~~

Every row of the ``beh/`` file is a configuration saved during the visit, most
with their ratings. A row can carry no ratings: a setting added from the Percept
export (see :doc:`device_exports`), or the arrival settings saved as a row of their
own when the clinician chose **Same as on arrival** as the final settings. The
initial assessment itself is not a row there: it is the run's row in
``scans.tsv``, which is why it never counts among the configurations tested.

``is_final = 1`` marks the configuration the patient goes home on, as the
clinician confirmed it; every other row is ``0``. At most one row carries it,
and none does when the clinician did not say. ``is_starred = 1`` marks
configurations the clinician starred during the visit, a clinical impression
rather than a ranking; any number of rows may.

Older files
~~~~~~~~~~~

Session files from earlier versions are in long form, one row per configuration
and scale, with ``block_id``, ``is_initial``, ``scale_name`` and
``scale_value`` columns and the visit's values repeated on every row. The app
still opens and imports them, and saves them in the tables above. Read
``is_initial`` in those files numerically (``df.is_initial.astype(float).eq(1)``),
because some write ``0.0`` and ``1.0``.

Omitted ratings
~~~~~~~~~~~~~~~

A scale that was not assessed at a configuration is written as ``n/a``, which is what
BIDS requires for a missing or non-applicable value. Read it with:

.. code-block:: python

   df = pd.read_csv(path, sep="\t", na_values=["n/a", "NaN"])

Files written by version 0.4 use ``NaN`` instead.

Timestamps
----------

Every row carries **one** time cell:

.. code-block:: python

   df["when"] = pd.to_datetime(df.acq_time)   # tz-aware, ISO-8601, one line

``acq_time`` is the whole instant with its UTC offset
(``2026-02-03T09:00:00+00:00``), and it is BIDS' own name for a timestamp
column, used in ``scans.tsv`` and ``sessions.tsv``.

.. note::

   Files written by version 0.4 store the timestamp in three cells,
   ``date``, ``time`` and ``timezone`` (for example
   ``W. Europe Daylight Time +0200``). The app reads them as one ``acq_time``.
   Reading such a file directly with pandas:

   .. code-block:: python

      when = pd.to_datetime(df.date + " " + df.time)
      offset = df.timezone.str.extract(r"([+-]\d{4})")[0]

.. warning::

   ``acq_time`` is an *instant*, and rendering an instant picks a timezone. A
   configuration saved at ``09:00:00+01:00`` in Geneva is ``03:00`` in Chicago: the
   same moment on a different clock. If you want the time the event happened
   **at the clinic**, read the wall clock out of the string rather than
   localising it:

   .. code-block:: python

      # the clinic's own clock, whatever timezone you are reading in
      clinic_time = df.acq_time.str.slice(11, 19)

      # the instant, for ordering and for measuring intervals
      when = pd.to_datetime(df.acq_time)

   The app makes the same distinction internally: reports and tables print the
   recorded wall clock, while sorting and interval arithmetic use the instant.

.. _output-amplitudes:

Amplitudes and current steering
-------------------------------

``left_amplitude`` and ``right_amplitude`` hold either a single value
(``4.5``) or, when current is shared across several cathodes, the per-contact
values joined by an underscore in cathode order:

.. code-block:: text

   left_cathode     E2b_E2c
   left_amplitude   3.3_2.2      -> 5.5 mA total, 60 % / 40 %

The split is part of the configuration, not a detail: ``3.3_2.2`` and
``2.2_3.3`` across the same two contacts stimulate different tissue. To recover
the delivered dose:

.. code-block:: python

   total = df.left_amplitude.astype(str).str.split("_").apply(
       lambda parts: sum(float(p) for p in parts if p)
   )

Contacts are written in the app's token grammar: ``case`` for the can, ``E2``
for a ring contact, ``E2b`` for one segment of a segmented level, and ``_`` to
join several. ``E2b_E2c`` therefore means two segments of level 2 are active.

This grammar is documented in the JSON sidecar as well as here, because the
sidecar is where a downstream tool will look.

Session columns
---------------

.. include:: _generated/session_columns.inc.rst

Visit columns
-------------

.. include:: _generated/sessions_columns.inc.rst

Run columns
-----------

.. include:: _generated/scans_columns.inc.rst

Participant columns
-------------------

.. include:: _generated/participants_columns.inc.rst

Notes file columns
------------------

Earlier versions could also record a separate file of timestamped notes
(``task-notes``). The app still imports them.

.. include:: _generated/annotation_columns.inc.rst

The JSON sidecar
----------------

Every TSV is written with a ``_beh.json`` beside it, carrying one entry per
column with a ``LongName``, a ``Description`` and, where the column has a
physical unit, ``Units``. It is generated from the same contract as the tables
above, so the two cannot disagree.

.. include:: _generated/sidecar_example.inc.rst

The full sidecar carries one such entry per column in the tables above.

.. _bids-relationship:

Relationship to BIDS
--------------------

These files are BIDS files, not only BIDS-*named*: the entities in the
filename, the datatype directory, the suffix and the sidecar are all what the
specification asks for.

.. _bids-naming:

Naming
~~~~~~

The suffix is ``_beh`` and the files sit in a ``beh/`` datatype directory: the
BIDS suffix for behavioural data recorded without an accompanying imaging or
electrophysiology recording.

Columns are in snake_case, as BIDS recommends (``program_id``, ``scale_mood``),
a missing value is ``n/a``, the timestamp is one ``acq_time`` cell, and lines end
in LF. A configuration's number is its row: the first row of the ``beh/`` file is
configuration 1, which is how the app and the reports number them.

.. note::

   Files written by version 0.4 open without conversion. Files written by this
   version cannot be read by version 0.4.

.. _bids-dataset-export:

Exporting a dataset
~~~~~~~~~~~~~~~~~~~

A single file with BIDS entities in its name is still not a BIDS *dataset*. The
specification wants a tree, and **BIDS folder (zip)** produces one as a zip, on
Finish for the visit just recorded, or under **Reports and exports** on the Session
step for the visits chosen there:

.. code-block:: text

   dataset_description.json
   README
   participants.tsv
   participants.json
   sub-01/
     ses-20260203/
       sub-01_ses-20260203_scans.tsv
       beh/
         sub-01_ses-20260203_task-programming_run-01_beh.tsv
         sub-01_ses-20260203_task-programming_run-01_beh.json

**Reports and exports** is the useful place to do this: it holds several visits
of one patient, which is what the ``sub-``/``ses-`` hierarchy is for.

Reports are derived documents, so they belong under ``derivatives/`` rather than
beside the raw data, and are written there with their own
``dataset_description.json`` rather than being given invented raw-data
filenames.

.. _combined-table:

The combined table
~~~~~~~~~~~~~~~~~~

One file per visit is right for recording and awkward for analysis: pooling a
patient's visits, or several patients for a study, means concatenating a folder
of files and losing the one thing that told their rows apart, the filename.

**Combined table (TSV)**, under **Reports and exports** on the Session step
(see :doc:`screens/import_export`), writes the chosen sessions as one table, one
row per configuration, with identity columns in front, and its ``.json`` sidecar
beside it:

.. code-block:: text

   participant_id  session_id     run_id  source_file                       ...
   sub-01          ses-20260203   01      sub-01_ses-20260203_..._beh.tsv   ...
   sub-07          ses-20260401   01      sub-07_ses-20260401_..._beh.tsv   ...

After the identity columns come ``is_initial``, the patient's
``dbs_indication``, the visit's target, lead and IPG models, IPG positions and
medications, then the session columns with the union of every file's ``scale_<name>``
columns, ``n/a`` where a file has no such scale. Each visit's initial
assessment is a row of its own with ``is_initial = 1``; every configuration
tried is a row with ``is_initial = 0``. So:

.. code-block:: python

   df = pd.read_csv(path, sep="\t", na_values=["n/a"])
   df.groupby(["participant_id", "session_id"]).size()

``participant_id`` uses the BIDS spelling and the BIDS value shape deliberately,
so the table joins onto ``participants.tsv`` with no transformation.

``source_file`` is a key column rather than a convenience: the task and the
acquisition have no column of their own, and runs are numbered per task and
acquisition, so a programming session and a notes file of one visit can share all
three entities above. The filename is then the only thing that separates their
rows.

.. note::

   ``session_id`` here is the **BIDS session label**, as ``sessions.tsv`` means
   it.

A notes file adds one row per note, with its time and text; the stimulation
and scale columns of those rows are ``n/a``. The sidecar documents the four key
columns and every session column, so the table can be read without this
documentation at hand.

Inside a BIDS folder the same table is a **derivative**, because a table
spanning sessions cannot sit in a tree defined as one file per session:

.. code-block:: text

   derivatives/dbs-annotator-aggregate/
     dataset_description.json     DatasetType: derivative
     desc-aggregate_beh.tsv
     desc-aggregate_beh.json      every column documented

**Export** first saves the table there, in the BIDS folder the chosen files were
:ref:`read from <load-from-dataset>`, when every one of them came from it. The
folder's ``dataset_description.json`` marks it as a derivative and names the app
that produced it; it is written once and never replaced. The table itself is
regenerated from the raw files, so exporting again replaces it, the previous
version is kept beside it with a ``.bak-`` suffix, and the BIDS folder's
``.bidsignore`` lists ``*.bak-*`` so the validator ignores the copy. Nothing in
the raw ``sub-*`` tree is written. The app then offers to save a copy somewhere
else too, as a ``.zip`` holding the table and its sidecar.

Two things it will not do, and says so rather than doing them quietly: a file
whose name carries no ``sub-`` or ``ses-`` entity is left out and named, because
guessing entities would put a wrong subject label on clinical data; and the same
filename twice is refused rather than concatenated, because duplicate rows
double every count derived from the table with nothing on the face of it to show
why.

A combined table saved this way holds only the files you chose. The next
:doc:`add to the BIDS folder <merge_rules>` replaces it with the table of every
session and notes file the folder holds. A visit recorded straight into a BIDS
folder is added to the table once, when the recording ends: on leaving the
screen, closing the window, or starting another session. The app shows a short
progress message while it does so, and names any file it had to leave out. After
an interrupted recording, for example a crash, the table leaves out that visit
until the next add from **Reports and exports** or the next visit recorded into
the folder. When the table is replaced in a folder, the previous copy is kept
beside it with a ``.bak-`` suffix.

Notes files from earlier versions join this table one row per note, with only
``acq_time`` and ``notes`` filled.

What is still not standard
~~~~~~~~~~~~~~~~~~~~~~~~~~

The columns themselves. Of those in a session file, only ``notes`` and
``acq_time`` resemble anything BIDS defines; ``left_cathode``,
``left_amplitude``, the ``scale_<name>`` columns and the rest are this
application's own. That is permitted,
since BIDS allows additional columns and asks that they be documented in a
sidecar, which is what the ``_beh.json`` is for, but it does mean no generic
BIDS tool will understand what a *configuration* is. Read this page, or the sidecar.

The placement of the combined table is the part with the least precedent: a
``desc-``-only filename at a derivative root has no ``sub-`` entity, because the
table deliberately spans subjects. ``desc-`` is the entity BIDS provides for
naming a derivative variant, and dataset-level files do exist, so the shape is
idiomatic, and it passes the BIDS validator.

Worked example
--------------

The file used throughout this documentation, and in the app's own test suite, is
**synthetic**. Every rating, stimulation parameter and timestamp in it is
invented, and no recorded session went into it, which is why it can be
published here at all. It is generated by ``tool/generate_fixtures.dart``, whose
comments explain the structure the tests depend on. It describes a visit with an
initial assessment, seven configurations tried after it, and the symptom and
side effect ratings at each:

:download:`sub-01_ses-20260203_task-programming_run-01_beh.tsv
<_generated/sub-01_ses-20260203_task-programming_run-01_beh.tsv>`
