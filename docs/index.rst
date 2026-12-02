DBS Annotator
=============

.. important::

   DBS Annotator is not a medical device and does not carry a CE mark.

**Annotate deep brain stimulation programming visits, and get analysis-ready
data out.**

Once the electrodes are implanted, the patient comes back to see a neurologist or
psychiatrist, who tries stimulation configurations and settles on one that works.
That takes a visit or several, and the parameters go on being adapted over months
or years.

DBS Annotator documents those visits, in clinic, as they happen: the stimulation
parameters tried on each contact, the clinical and session scale ratings at every
configuration, side effects, and free-text notes. They are written to tab-separated
files laid out to :doc:`BIDS <output_format>` (the Brain Imaging Data Structure, a
community standard for organising neuroscience data), so they go straight into
analysis. It also produces clinician-readable :doc:`PDF and Word reports <reports>`
for the patient record. New to the terms? See :doc:`glossary`.

DBS Annotator is from the Wyss Center for Bio and Neuroengineering, Massachusetts
General Hospital and Harvard Medical School. It runs **fully offline**: no account,
no server, no telemetry. It is in the Microsoft Store for Windows and in Google Play
for Android, and installs on Linux with one terminal command from GitHub. macOS and
iPadOS are coming. See :doc:`installation`.

.. note::

   This is research software. It documents what was recorded; it does not
   connect to or program the stimulator, and it does not recommend stimulation
   settings. See :doc:`intended_use`.

At a glance
-----------


.. list-table::
   :header-rows: 1
   :widths: 30 70

   * - Aspect
     - Detail
   * - Platforms
     - Windows from the Microsoft Store and Android from Google Play; Linux with
       a one-line terminal install from GitHub; macOS and iPadOS coming
   * - Data files
     - A BIDS folder: ``_beh.tsv`` with one row per configuration, the visit in
       ``sessions.tsv``, the patient in ``participants.tsv``, each with a JSON
       sidecar
   * - Reports
     - PDF and Word, both built from the same numbers
   * - Connectivity
     - None required, ever
   * - Licence
     - MIT

.. toctree::
   :maxdepth: 2
   :caption: Getting started

   overview
   installation
   quickstart
   glossary

.. toctree::
   :maxdepth: 2
   :caption: Using it

   screens/programming_session
   device_exports
   screens/import_export
   reports
   screens/settings

.. toctree::
   :maxdepth: 2
   :caption: For your institution

   intended_use
   privacy
   faq

.. toctree::
   :maxdepth: 2
   :caption: For researchers

   output_format
   merge_rules
   default_lists
   developers
   changelog

What changed in each version is in the :doc:`changelog`; the downloads for each
release are on `GitHub <https://github.com/WyssCenter/DBSAnnotator/releases>`_.
