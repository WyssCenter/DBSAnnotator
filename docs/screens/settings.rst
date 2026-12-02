Settings and picklists
======================

The settings apply to every session on this device. They are kept in the app's own
preferences, never in a session file, so changing one changes nothing already saved.

.. _settings-menu:

The settings menu
-----------------

.. figure:: ../_static/screenshots/session_drawer.png
   :alt: The settings menu: Storage folders (BIDS), the picklists, scale targets, report
         sections, dark theme, text size, and help and about
   :width: 40%
   :align: center

The menu button at the top left of the app opens the settings:

* **Storage folders (BIDS)**: the BIDS folders offered on the Session step, each with a name
  such as the cohort. See :ref:`dialog-bids-folders`.
* **DBS indications**, **Anatomical targets** and **Leads and IPGs**: the choices offered in
  Indication and devices.
* **Stimulation defaults**, **Programs**, **Clinical scales** and **Symptom and side effect
  ratings**: the starting values and the lists used in Initial assessment and Programming.
* **Scale targets**: what "better" means for each rating in the open session. See
  :ref:`dialog-scale-targets`.
* **Restore default lists**: puts every picklist back as it comes with the app. See
  :ref:`dialog-restore-lists`.
* **Report sections**: the sections of the session report. See
  :ref:`dialog-report-sections`.
* **Dark theme** and **Text size**, kept for the next time the app opens.
* **Help and about**: the full notice, the version, and links to this documentation and the
  repository.

Picklists
---------

The lists the app offers choices from are picklists: the DBS indications, the anatomical
targets, the leads and IPGs, the stimulation defaults, the programs, the clinical scales, and
the symptom and side effect ratings. Each is edited from the settings menu, or with the button
beside the list on the step that uses it. Your edits apply to every future session and are never
saved in a session file, so editing a picklist changes nothing already recorded.

In every picklist dialog, **Restore defaults** fills the dialog with the list as it comes with
the app, kept only when you press **Save**, and the question mark beside the title opens that
list in :doc:`../default_lists`.

.. _dialog-indications:

DBS indications and anatomical targets
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

.. figure:: ../_static/screenshots/dialog_indications.png
   :alt: The DBS indications dialog, one editable row per indication with a remove button, Add
         below the rows, and Restore defaults, Cancel and Save at the bottom
   :width: 36%
   :align: center

Opened by the button beside **DBS indication** or **Anatomical target** in Indication and
devices, or by **DBS indications** or **Anatomical targets** in the settings menu. Both lists use
the same dialog.

Each row is one choice offered in the list, as it will be written in the session file:
indications in full, such as Parkinson's disease, and targets as their usual abbreviation, such
as STN. Edit a row in place, remove it with the button beside it, or add one with **Add**: an
indication or target is chosen from this list, so one your centre uses that is not listed is
added here first.

.. _dialog-devices:

Leads and IPGs
~~~~~~~~~~~~~~

.. figure:: ../_static/screenshots/dialog_devices.png
   :alt: The Leads and IPGs dialog, manufacturers with their lead and IPG models
   :width: 64%
   :align: center

Opened by the button beside **Devices** in Indication and devices, or by **Leads and IPGs** in
the settings menu.

The lead and IPG models offered in Indication and devices, grouped by manufacturer. Add a
manufacturer, a lead model or an IPG model, or remove one.

.. figure:: ../_static/screenshots/dialog_lead_design.png
   :alt: The lead design panel beside the lead list, drawing the selected Medtronic 3387 lead
   :width: 80%
   :align: center

   The lead design of a Medtronic 3387.

The button beside each lead opens its design: the number of levels, which levels are directional
and split into three contacts, and whether there is a contact at the tip. The drawing beside it is
the one the contact diagrams will use, so a lead added here can be checked before it is used.

.. _dialog-programs:

Programs
~~~~~~~~

.. figure:: ../_static/screenshots/dialog_programs.png
   :alt: The Programs dialog, a simple editable list of program labels
   :width: 36%
   :align: center

Opened by the button beside **Active program (group)** in Initial assessment and Programming, or
by **Programs** in the settings menu.

The program labels offered by the list: ``A``, ``B``, ``C`` and so on, or whatever your centre
uses.

.. _dialog-parameter-presets:

Stimulation defaults
~~~~~~~~~~~~~~~~~~~~

.. figure:: ../_static/screenshots/dialog_parameter_presets.png
   :alt: The Stimulation defaults dialog, one row per indication with a frequency, an
         amplitude and a pulse width
   :width: 56%
   :align: center

Opened by the button beside **Parameters** in Initial assessment and Programming, or by
**Stimulation defaults** in the settings menu.

One row per DBS indication, with a frequency, an amplitude and a pulse width. In Initial
assessment and Programming they are shown as hints under the fields, and **Use stimulation
defaults** fills both sides with them; they are never entered without that press. A row left
blank has no defaults. These are a starting point, not limits: each field accepts any value
within the permitted range for that parameter. A value that is not a number, or that falls
outside the permitted range, is refused, with the permitted range shown under the field, rather
than being silently dropped.

.. _dialog-clinical-scales:

Clinical scales
~~~~~~~~~~~~~~~

.. figure:: ../_static/screenshots/dialog_clinical_scales.png
   :alt: The Clinical scales dialog: the DBS indication chosen at the top, then one line per
         scale with its minimum and maximum
   :width: 56%
   :align: center

Opened by the button on the **Clinical scales** card in Initial assessment, or by **Clinical
scales** in the settings menu.

Edits the clinical scales offered per DBS indication. The **DBS indication** list at the top
chooses which indication's scales are shown, starting on the indication of the session; **Add
indication** adds scales for an indication that has none yet, and the delete button beside the
list removes an indication's scales, after asking. Below it, one line per scale gives its name, its
**Min** and its **Max**, under a header that names the columns. The range is optional and
is used only to draw the clinical figure of the report across visits on the scale's own axis; it
is never printed. The bundled scales come with their published total ranges where a name
identifies one instrument (Y-BOCS 0 to 40, MADRS 0 to 60, and so on). Names that stand for more
than one, such as HAM-D, or UPDRS, which can mean the total or the motor part, are left blank for
you to fill in. For Parkinson's disease the bundled scales are UPDRS and CGI-S.

The dialog reminds you that you can add other scales, and that some, such as the MDS-UPDRS, need
a licence from their owner. The app bundles no scale known to need a licence, and names its
Parkinson's ratings plainly (Rigidity R) rather than after a licensed instrument: you are
responsible for the scales you add and use.

.. _dialog-session-scales:

Symptom and side effect ratings
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

.. figure:: ../_static/screenshots/dialog_session_scales.png
   :alt: The Symptom and side effect ratings dialog: the DBS indication chosen at the top, then
         one line per rating with its minimum, maximum, steps, the target it is better towards
         and its value
   :width: 75%
   :align: center

Opened by the button on **Symptom and side effect ratings** in Programming, or by the same name
in the settings menu.

The same shape as the clinical scales dialog, one line per rating, with more columns:

* **Min** and **Max**, the range of the slider the rating is taken on at every configuration.
  Min must be below Max.
* **Steps**: **Whole points**, as for a 0 to 4 item, **Half points**, or **Any value** on the bar.
* **Better when**, what "better" means for that rating: **Lower**, **Higher**, **Closest to** the
  **Value** beside it, which must lie within the range, or **Not ranked**.

On a narrow window each rating takes two lines, with its fields labelled. The licence reminder sits
under the table.

**Better when** is where every ranking starts. Programming ranks and shades its configurations by
it, and so does the session report made on Finish, until you change it for that session under
:ref:`dialog-scale-targets`. On the Session step, the preview of earlier visits and the report
across visits rank by it too. Saving updates the ratings of the open session, but does not bring
back a rating removed from it. The targets each rating comes with are in
:doc:`../default_lists`.

.. _dialog-bids-folders:

Storage folders (BIDS)
----------------------

.. figure:: ../_static/screenshots/dialog_bids_folders.png
   :alt: The storage folders dialog, two named BIDS folders with their locations, the first
         chosen as the default, each with a button to remove it, and Add folder and Close below
   :width: 47%
   :align: center

The BIDS folders offered in the bar at the top of the Session step, each under the name you gave
it, such as the cohort, with its location below. The chosen one is the folder Session starts on.
**Add folder** asks for a name and, on a computer, for the folder; on a tablet or phone the
folder is created in the app's own storage. The cross beside a
folder removes it from this list only: the folder and its files stay where they are. Changes
apply at once, and **Close** closes the dialog.

.. _dialog-restore-lists:

Restore default lists
---------------------

.. figure:: ../_static/screenshots/dialog_restore_lists.png
   :alt: The question asked before restoring the default lists, with Cancel and Restore
   :width: 42%
   :align: center

Asked before every picklist goes back to the one that comes with the app. **Restore** removes
your own additions from all of them at once; **Cancel** changes nothing. Saved sessions are not
changed. To put back a single list, use **Restore defaults** in that list's dialog instead. A list
you have edited stays as you left it when the app is updated, so this is also how to take an
updated list. The storage folders, scale targets, report sections and appearance are not
picklists and stay as they are.
