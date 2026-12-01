---
title: 'DBS Annotator: documenting deep brain stimulation programming visits in an analysis-ready format'
tags:
  - deep brain stimulation
  - neuromodulation
  - clinical data capture
  - BIDS
  - Dart
  - Flutter
authors:
  - name: Lucia Poma
    orcid: 0000-0000-0000-0000   # TODO (authors): real ORCID; a placeholder fails editorialbot
    corresponding: true
    affiliation: 1
  - name: Richard M. Köhler
    orcid: 0000-0000-0000-0000   # TODO (authors): real ORCID
    affiliation: 1
affiliations:
  - name: Wyss Center for Bio and Neuroengineering, Geneva, Switzerland
    index: 1
date: 31 August 2026   # TODO (authors): the submission date
bibliography: paper.bib
---

<!--
Outline only; the authors write the text. JOSS asks for 750 to 1750 words in total,
written for a non-specialist reader, with these sections. See
https://joss.readthedocs.io/en/latest/paper.html and paper/AUTHORS_TODO.md.
-->

# Summary

TODO (authors):

- What the software does: documents DBS programming visits in clinic, configuration by
  configuration (settings, contacts, symptom and side effect ratings, notes, times).
- What comes out: a session report (PDF and Word) for the patient record, a report across
  visits, and the visits as a BIDS folder for research.
- Where it runs: Windows (Microsoft Store), Android (Google Play), Linux (terminal install
  from GitHub); macOS and iPadOS coming.
- Offline by design; collects no data; not a medical device.

# Statement of need

TODO (authors):

- Who it is for: clinicians who program DBS, and researchers who analyse programming visits.
- The gap: vendor programmers keep device state, not ratings or the reason a setting was
  chosen; the rest ends up in free-text notes, paper or local spreadsheets. Needs citations.
- What it makes possible: the link between what was delivered and what happened, with
  timestamps, in one format that can be pooled across patients and sites.

# State of the field

TODO (authors):

- Lead-DBS [@Horn2019]: electrode localisation and imaging, not visit documentation.
- General data capture such as REDCap [@Harris2009]: a form per site, no electrode model,
  no BIDS output.
- Percept export readers (perceive): see AUTHORS_TODO.md on how to cite it.
- Any other DBS programming tool, registry or common data element effort a reviewer would
  expect.
- The "build versus contribute" justification JOSS requires.

# Software design

TODO (authors); facts checked against the code:

- One Flutter code base for five platforms; no network calls, analytics or telemetry.
- The output format is a contract in `schema/`, bundled by the app, rendered by the docs
  and pinned by tests (`test/schema_columns_test.dart`).
- Formats: the working session file is long (one row per configuration and scale); the
  BIDS export [@Gorgolewski2016] writes a wide `_beh.tsv` (one column per rating), the
  arrival assessment in `scans.tsv`, the visit in `sessions.tsv`, the indication in
  `participants.tsv`, each with a JSON sidecar; a Percept export sits in `ieeg/`
  [@Holdgraf2019].
- What the reports refuse to assert: the session report ranks only with targets set; the
  report across visits ranks by each rating's "Better when" and prints the targets it used;
  settings are "Final settings" only when the clinician confirmed them on Finish, otherwise
  "Last setting in the file"; stimulation defaults are never saved as observations.
- Lead geometry for segmented leads from five manufacturers; settings can be filled after
  the visit from a Medtronic Percept session export (computers and iPad).
- Trade-offs worth discussing: offline versus sync, long versus wide format, ranking without
  recommending.

# Research impact statement

TODO (authors):

- Evidence of realized impact a reviewer can check (sites, visits documented, studies,
  datasets), or credible near-term significance (a named study that will use it).
- What the repository shows: releases on the Microsoft Store, Google Play and GitHub, the
  documentation, the synthetic example dataset and the schema.

# AI usage disclosure

TODO (authors): required by JOSS. Whether generative AI was used for code, documentation
or the paper; if so, which tools, for what, and how the output was checked.

# Acknowledgements

TODO (authors): funding with grant numbers, and contributors who are not authors (the git
history shows commits from Matteo Vissani and Alan Bush).

# References
