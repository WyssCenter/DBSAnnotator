Your first visit
================

This page follows one programming visit, from setting up the app to filing the report. Each
step is described in full in :doc:`screens/programming_session`, and the words used here are
explained in :doc:`glossary`.

.. raw:: html

   <video controls playsinline preload="metadata" width="100%"
          poster="_static/videos/record_block.png">
     <source src="_static/videos/record_block.mp4" type="video/mp4">
     <track kind="captions" src="_static/videos/record_block.vtt" srclang="en"
            label="English" default>
   </video>

A whole visit from start to end: the patient, the indication and devices, and the initial
assessment; configurations rated and saved, with the stimulation settings folded away because
they are set on the Percept programmer; then Finish, where the export fills in what the device
delivered, the final settings are confirmed, and the session report is made.

Before the visit
----------------

1. **Install the app.** See :doc:`installation`.

2. **Add a BIDS folder**, where the visits will be saved: the button beside the folder list on
   the Session step, or **Storage folders (BIDS)** in the settings menu at the top left. On a
   computer, choose or create an empty folder, or one the app already saves into. On a tablet or
   phone you only give it a name, and the app creates it in its own storage. You can keep
   several, for example one per cohort.

3. **Check the picklists** for the indications you will see: the clinical scales, the symptom
   and side effect ratings with the range and **Better when** of each, and the stimulation
   defaults. **Better when** decides which configurations are ranked highest, in the app and in
   the reports. See :doc:`screens/settings`.

4. **With a Medtronic Percept**, if the stimulation settings are to be filled afterwards from
   its session export: plan to run BrainSense streaming while you test configurations, since
   only streamed stretches are known in detail, and check that the clinician programmer and the
   device running the app show the same time. Filling works on a computer or an iPad, not on
   Android. See :doc:`device_exports`.

During the visit
----------------

1. **Session.** Choose the BIDS folder, then choose the patient from the list or type the
   **Patient ID** of a new one: a study code, not a name or a hospital number. Leave the
   **Session ID** (the visit date) and **Research file naming** as they are unless your
   protocol names them otherwise. Press **New session**.

   .. figure:: _static/screenshots/session_step0_file.png
      :alt: The Session step: the BIDS folder bar at the top; on the left the patient list,
            This session with the patient ID, session ID and research file naming, the
            patient's visits and the reports and exports; on the right the preview of the
            visits chosen
      :width: 100%

      The Session step, with the patient's earlier visits listed and previewed.

2. **Indication and devices.** Choose the DBS indication, the anatomical target, the leads and
   the IPGs. For a known patient they are filled in from the last visit; check them, since a
   reimplantation changes them. They stay editable for the whole visit.

3. **Initial assessment.** How the patient arrived: the clinical scales, the medications, the
   notes, and the stimulation they arrived on, with its contacts. Enter the settings, press
   **Use stimulation defaults** to fill in the indication's defaults, or fold the settings away
   to fill them from the Percept export afterwards. The step is saved when you press **Next**.

4. **Programming.** For each configuration: set the parameters, select the contacts on the lead
   diagram, rate the symptoms and side effects, add any note, and press **Save configuration**.
   Repeat. Mark the configuration the patient goes home on with **Final settings**, the house on
   a phone. **Star this configuration** records a clinical impression and plays no part in the
   ranking.

   .. figure:: _static/screenshots/session_step3_recording.png
      :alt: The Programming step: program, parameters and contacts above; symptom and side
            effect ratings and notes below; the bar with Star this configuration, Final
            settings and Save configuration above Back and Next
      :width: 100%

      One configuration set and rated, ready to save.

After the visit
---------------

1. **Finish.** With a Percept export, copy it into the visit's ``ieeg/`` folder and choose
   **Fill from Percept export**; a preview shows every change before anything is written.

2. **Final settings.** Confirm which settings the patient goes home on. The app asks before the
   first report, and again after a Percept fill that changed the saved settings. **Not
   recorded** is an answer too; the report then says the settings it shows are the last in the
   file.

3. **Reports.** Under **For the patient record**, choose **Report (PDF)** or **Report (Word)**,
   and check the targets it ranked by before filing it (see
   :ref:`Before you export <before-you-export>`). Under **For research**, **BIDS folder
   (zip)** exports the
   visit for analysis.

   .. figure:: _static/screenshots/session_finish.png
      :alt: The Finish step: the session summary, the button that fills the stimulation from
            the Percept export, the final settings, the report buttons for the patient record,
            the BIDS folder for research, and the Close button
      :width: 100%

      Finish: the device fill, the final settings and the exports.

4. **Close.** The app asks whether to keep the recovery copy, then closes. The visit is already
   in the BIDS folder.

Things worth knowing early
--------------------------

**Every configuration is saved immediately.** There is no separate save step at the end. Each
configuration is written to the BIDS folder and to a working copy inside the app, so a crash or a
closed window loses nothing: the next time you open the app, it offers the unfinished session
back.

**Notes belong to a configuration.** They are attached to the configuration they were typed for,
not to the session as a whole, which is what makes it possible afterwards to say *which* setting
caused the paraesthesia.

**Scale targets are yours to check.** The app highlights the highest-scoring configurations by
what "better" means for each rating: lower, higher, or closest to a value. Each rating comes
with a target in the symptom and side effect ratings settings; change it there, or for one
session under **Scale targets**. See :ref:`what-the-reports-do-not-say`.

**Earlier visits** are on the Session step: choose the patient, and their visits are listed with
the reports and exports made from them. See :doc:`screens/import_export`.

**Text size and theme** are in the settings menu at the top left.
