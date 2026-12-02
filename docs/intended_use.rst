Intended use and limits
=======================

.. important::

   DBS Annotator is not a medical device and does not carry a CE mark.

What it is for
--------------

DBS Annotator documents deep brain stimulation programming visits. During the visit, in clinic,
the clinician records each stimulation configuration tried, the symptom and side effect ratings
taken at it, and any notes. From that record the app produces:

* PDF and Word reports that state what was recorded, for the patient record;
* BIDS data files of the same visits, for research.

It is meant for the clinicians who program the stimulator and for the researchers who analyse
the visits afterwards.

What it does not do
-------------------

**It does not connect to the stimulator or the clinician programmer**, and cannot program either.
Settings are entered in the app during the visit, or read afterwards from a Medtronic Percept
session export that you copy into the BIDS folder (see :doc:`device_exports`).

**It does not recommend settings.** Where it ranks configurations, it ranks the ratings that were
entered against targets that someone set, and the report prints those targets.

**It does not include the scale instruments.** It stores the scores you enter. Obtaining and
administering an instrument, and any licence it needs, remain yours.

**It does not check that the settings entered are the ones delivered.** Only values filled from
the Percept export come from the device, and they are marked as such in the file and in the
report.

**It does not keep your records for you.** It writes files into the folders you choose, on your
own device; how they are backed up, retained and shared follows your institution's rules (see
:doc:`privacy`).

A report states what was recorded. Check it before filing it in the patient record, in
particular the settings, the final settings and the targets the ranking used.

.. _what-the-reports-do-not-say:

What the reports do not say
---------------------------

The ranking is a computation over the saved ratings, and its limits are
worth stating here as plainly as the reports themselves state them.

**It does not account for side effects or tolerability.** A configuration that
scored well on every scale and produced an intolerable paraesthesia will be
ranked highly. The notes column is not an input.

**It is not a recommendation.** It does not say which settings to program.

**A session report made from a file will not rank without targets.** Made under
**Reports and exports** with no scale targets set in its dialog, it ranks no
configuration, shades nothing green, and says so. Defaulting every scale to
"lower is better" would silently score *falling mood* and *falling energy* as
improvements, and inventing a clinical intention is worse than declining to rank.
The session report made on Finish ranks by the targets of the session, which
start from the ratings settings.

**The report across visits ranks by the ratings settings when no targets are set.**
It uses each rating's **Better when** from the
:ref:`ratings settings <dialog-session-scales>`, and lower is better over 0 to 10
for a rating not listed there, and prints the targets under the ratings figure and
the session tables. Those printed targets are the only trace of what the ranking
assumed; where a rating should rise, check its target before exporting.

**"Last setting in the file" is not "chosen".** It is the last configuration in the
file, and a setting that was tried and rejected, or one the Percept fill added,
would appear there identically. Only settings the clinician confirmed as the
final settings (see :ref:`final-settings`) are called so, headed **Final settings**.

**A star is a clinical impression.** A configuration starred during the visit is
marked as such in the report, and the star plays no part in the ranking.

**A value read from the device is only as right as the clocks.** Values filled from
the Percept export are matched to the configurations by time, so a difference
between the clocks of the app's device and the clinician programmer moves every
match. See :doc:`device_exports`.

**The numbers carry no instrument metadata.** The file stores no scale anchors,
administration method or rater, so those cannot be reproduced from a report. A
rater named at export is printed on that report only.
