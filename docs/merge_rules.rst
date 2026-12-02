Adding to a BIDS folder
=======================

**Add to a BIDS folder**, under **Reports and exports** on the Session step (see
:doc:`screens/import_export`), folds the chosen visits into another BIDS folder you already
have, rather than producing a separate one to reconcile by hand. The **Single session report**
row offers the same for one run, with its report. This page describes what the app checks, what
it writes and what it leaves alone.

Two ways to add
---------------

The **Add to a BIDS folder** row offers both ways of doing it, so the choice is yours:

* **Add** writes into the folder you choose. Available on Windows, macOS and Linux; a tablet or
  phone does not let an app write into a folder you pick, so the button is disabled there and
  says why.
* **Export** takes the BIDS folder as a zip and gives a merged zip back, leaving the original
  untouched. Available everywhere, and the safe way to see what a merge produces before letting
  it near the real thing.

Filing one session and its report
---------------------------------

The **Single session report** row also offers **Add to a BIDS folder**, when the file name
carries BIDS entities (``sub-`` and ``ses-``). A dialog asks what to file:

* **Session file and sidecar**, ticked by default, goes to
  ``sub-<participant>/ses-<session>/beh/`` exactly as an add of several visits would place it
  (see :ref:`dataset-merge-rules`).
* **Report**, unticked by default, as PDF or Word. It goes under
  ``derivatives/dbs-annotator-reports/``, at the same
  ``sub-<participant>/ses-<session>/beh/`` path as its session, named like the
  exported report. The derivative's ``dataset_description.json`` is written the
  first time a report is filed there.

You then choose the BIDS folder (on a tablet or phone, the BIDS folder as a ``.zip``, which comes
back merged), and the same confirmation as every other add lists each file before anything is
written. A report already filed at that path is never overwritten: the confirmation lists its
derivatives folder under **Left unchanged**. Every derivative in the BIDS folder is treated this
way except the combined table, which is rebuilt. If the session was moved to the next free run
because its name was taken, the report follows it to that run.

.. _bids-folder-requirements:

What counts as a BIDS folder
----------------------------

The folder (or the top level of the zip) must hold a ``dataset_description.json``, with one
``sub-<participant>`` folder per participant listed in ``participants.tsv``. If the folder you
pick is empty, the app offers to start a new BIDS folder there, writing its
``dataset_description.json``, ``README`` and ``participants.tsv`` along with the first visit. A
folder with other content and no ``dataset_description.json`` is refused, with this explanation,
so BIDS files are never scattered through a folder that is not a BIDS folder.

.. figure:: _static/screenshots/dialog_bids_start.png
   :alt: The offer to start a new BIDS folder in an empty folder
   :width: 42%
   :align: center

   An empty folder: the app offers to start a BIDS folder there.

.. figure:: _static/screenshots/dialog_bids_not_dataset.png
   :alt: The refusal for a folder that is not a BIDS folder
   :width: 42%
   :align: center

   A folder with other content and no dataset_description.json.

How a visit is added
--------------------

Each visit goes to ``sub-<participant>/ses-<session>/beh/`` as a ``_beh.tsv`` with its ``.json``
sidecar. Its participant gets a row in ``participants.tsv`` and the visit a row in that session's
``sub-<participant>_ses-<session>_scans.tsv``. No recorded file already in the BIDS folder is
changed. The combined table is the one derivative that is rebuilt, as described in the rules
below.

**Nothing is written until you have seen what will happen.** Every add opens a dialog that
restates how the visit is added and lists every file that will be added, every index file that
will gain rows, any file moved to the next free run, the combined table when it will be rebuilt
(with a note that a folder merge keeps the previous copy), any recorded file left out of that
table, and everything left unchanged. This is the only operation in the app that writes to data
it did not create, and it has no undo.

.. figure:: _static/screenshots/dialog_add_to_dataset.png
   :alt: The confirmation before adding: how visits are added, and the files added, gaining rows, rebuilt and left unchanged
   :width: 47%
   :align: center

.. _dataset-merge-rules:

The rules, and why each one exists
----------------------------------

.. list-table::
   :header-rows: 1
   :widths: 34 66

   * - Files
     - What happens
   * - ``dataset_description.json``, ``README``, ``participants.json``
     - Written only if missing. Yours carry the study's authors, licence and
       DOI; the app's would replace them with a generated stub.
   * - ``participants.tsv``, ``*_scans.tsv``
     - Unioned, never replaced. Every column you have is kept, so ``age``,
       ``sex`` or ``diagnosis`` survive, and a new subject is appended with
       those cells empty.
   * - ``sub-*/ses-*/beh/*``
     - Added only, never overwritten. A file whose name the BIDS folder already
       uses for a different recording is filed under the next free run
       (``run-02``, ``run-03``) and listed as such, so any number of recordings
       per session can be added. A file identical to one already there is
       left as it is.
   * - ``derivatives/dbs-annotator-aggregate/``
     - The combined table and its sidecar are rebuilt from every session and
       notes TSV the BIDS folder holds after the merge, the ones already there as
       well as the ones just added, and replace the previous table. Each row
       is named after the file as it sits in the BIDS folder, including a run
       number the merge assigned. The table is derived data, so replacing it
       loses nothing; adding into a folder keeps the previous copy beside it
       with a ``.bak-`` suffix. A recorded TSV left out of the table is named
       in the confirmation and in the message shown afterwards, with the
       reason: it is a session or notes file that cannot be read, its name has
       no ``ses-`` entity, or another file with the same name is already in
       the table. A ``beh/`` TSV that is not this app's, such as another
       task recorded by another group, is not included and not mentioned; a
       file counts as this app's when it is a session or notes TSV, has the
       task ``programming`` or ``notes``, or has a sidecar written by this
       app. If no recording in the BIDS folder can be included, the table already
       there is left as it is and listed under **Left unchanged**. Only
       recordings in the BIDS folder's own ``sub-*`` folders count: a copy kept
       under another folder, such as ``old/`` or ``sourcedata/``, is not read.
       The derivative's own ``dataset_description.json`` is written only if missing.
   * - ``.bidsignore``
     - When adding into a folder writes a ``.bak-`` copy of any file, the
       BIDS folder's ``.bidsignore`` gets the line ``*.bak-*``, so the BIDS
       validator does not fail on the copies. The file is created if missing;
       otherwise the line is appended and the lines already there are left as
       they are. A ``.bidsignore`` inside a zip is carried over unchanged.
   * - Everything else
     - Untouched. Other datatypes, other derivatives and anything you keep
       alongside are never changed.

Merging the same files twice does nothing the second time.

A zip merge is refused above 200 MB, since a BIDS folder carrying imaging does not fit in a
tablet's or phone's memory. Adding into a folder on Windows, macOS or Linux has no such limit.
