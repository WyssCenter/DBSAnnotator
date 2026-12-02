Key terms
=========

The words the rest of this documentation uses, in the order you meet them.

**Visit (session)**
   One programming appointment, named by its **Session ID**, which is the visit date unless you
   type another label such as ``preop``. A visit holds one run, or several when a new session
   was started with the same session ID.

**Run**
   One recording within a visit, numbered ``run-01``, ``run-02`` and so on. The app numbers runs
   per patient, session ID, task and acquisition: a new session with the same four is saved as
   the next run, so nothing is overwritten. Each run keeps its own initial assessment.

**Storage folder (BIDS)**
   A BIDS folder the app saves visits into, chosen on the Session step and listed under
   **Storage folders (BIDS)** in the settings menu. You can keep several, for example one per
   cohort.

**Picklists**
   The choices the app offers in lists: DBS indications, anatomical targets, leads and IPGs,
   stimulation defaults, programs, clinical scales, and symptom and side effect ratings, with
   the range, steps and target of each rating. They are edited in the settings menu or beside
   each list, apply to every future session, and are never saved in a session file.
   **Restore defaults** in a list's dialog, or **Restore default lists** in the settings
   menu, puts them back to the ones that come with the app, which are listed in
   :doc:`default_lists`. See :doc:`screens/settings`.

**Contacts**
   The electrodes on a lead, numbered by level from the tip (``E0``, ``E1``...). On a segmented
   (directional) lead a level is split into three contacts, ``a``, ``b`` and ``c``. The case of
   the IPG can also take part.

**Anode and cathode**
   The two roles an active contact can take. The cathode (-) is where the current is delivered to
   the tissue; the anode (+) is where it returns, often the case. A contact that is neither is
   off.

**Configuration (setting)**
   One set of stimulation parameters on both leads, as saved: which contacts are anodes and
   cathodes, the amplitude, frequency and pulse width, the active program, the symptom and side
   effect ratings and the notes, stamped with the time it was saved. A visit is a series of
   configurations, numbered in order.

**Current fractionalization**
   How the current of one side is shared between its cathodes, as a percentage per contact, when
   more than one is active. The app shows the milliamps each share works out to.

**Active program (group)**
   The label of the stimulation program (A, B, C...) the configuration belongs to. Reports call it
   the *group*, the term the device manufacturers use.

**Initial assessment**
   The first configuration, entered in the *Initial assessment* step: the settings the patient
   arrived with and the clinical scale scores before anything was changed. It is not counted among
   the configurations tested.

**Stimulation defaults**
   A frequency, amplitude and pulse width per indication, shown as hints under the fields and
   filled in only when you press **Use stimulation defaults**.

**Clinical scales**
   Validated assessments typed once per visit in the initial assessment, such as Y-BOCS or MADRS.
   Some, such as the MDS-UPDRS, need a licence from their owner; the app does not bundle them.

**Symptom and side effect ratings**
   Quick ratings taken at *every* configuration, each on a range you define (for example
   Obsessions 0 to 10, or rigidity on the right 0 to 4), so configurations can be compared
   within the visit. In the file and in some report headings they are called session scales.

**Rating steps**
   A rating moves in whole points, such as a 0 to 4 item, in half points, or takes any value on
   the slider. Each rating is set to one of these in its settings.

**Star**
   A mark the clinician puts on a configuration during the visit. It records a clinical
   impression and plays no part in the ranking.

**Final settings**
   The settings the patient goes home on. They are marked while programming and confirmed on
   Finish, where they can also be the settings the patient arrived on, or **Not recorded**.
   Reports head them *Final settings*; when none were confirmed, they show the last setting in
   the file and say so.

**Contact notation**
   How reports write a configuration: ``2b(60%) 2c(40%)- / case+`` means contacts 2b and 2c are
   cathodes (-) sharing the current 60/40, and the case is the anode (+).

**Scale targets**
   What "better" means for each symptom and side effect rating: lower, higher, closest to a
   value, or not ranked. Each rating comes with one in its settings, as **Better when**; it can
   be changed there, or for one session or report.

**Aggregate index**
   A score from 0 to 1 per configuration, computed from the ratings against the targets, where 1
   is the highest score. Only a configuration rated on every ranked rating gets one. It is what
   the green highlighting ranks by. See :ref:`scale-targets`.

**BIDS**
   The Brain Imaging Data Structure, a community standard for naming and organising neuroscience
   data. The app names and lays out its files to it, so they can be pooled and validated with
   standard tools. See :doc:`output_format`.

``sub-`` **and** ``ses-``
   The two levels of a BIDS folder: ``sub-<label>/`` holds one patient, named after the Patient
   ID, and ``ses-<label>/`` inside it holds one visit, named after the Session ID. The same
   labels begin every file name, as in ``sub-01_ses-20260203_task-programming_run-01_beh.tsv``.

**TSV and sidecar**
   Each visit is a tab-separated text file (``.tsv``) with a JSON file of the same name beside
   it, the *sidecar*, which describes every column.

**Derivatives**
   The ``derivatives/`` folder of a BIDS folder holds files computed from the recordings rather
   than recorded: the reports, and the combined table of every visit under
   ``derivatives/dbs-annotator-aggregate/``.
