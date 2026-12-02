# DBS Annotator

[![CI](https://github.com/WyssCenter/DBSAnnotator/actions/workflows/ci.yml/badge.svg)](https://github.com/WyssCenter/DBSAnnotator/actions/workflows/ci.yml)
[![Docs](https://readthedocs.org/projects/dbs-annotator/badge/?version=latest)](https://dbs-annotator.readthedocs.io/)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

DBS Annotator documents deep brain stimulation (DBS) programming visits in
clinic. It is for the clinicians who program DBS, and for the researchers who
analyse those visits. It is free and open source, from the Wyss Center for Bio
and Neuroengineering, Massachusetts General Hospital and Harvard Medical School.

- **Documents the visit.** For each configuration you test: the stimulation
  settings of each side, the active contacts on a drawing of the lead, symptom
  and side effect ratings, and notes, each with its time. The visit is saved in
  a BIDS folder, ready for analysis.
- **Reports for the patient record.** PDF and Word reports of one visit, or of
  a patient's visits over time.
- **Offline.** No account, no server, no network connection. The app collects
  no data.

<p align="center">
  <a href="https://dbs-annotator.readthedocs.io/en/latest/installation.html"><img alt="Download DBS Annotator" src=".github/download-button.svg" height="56"></a>
</p>
<p align="center">
  <a href="https://apps.microsoft.com/detail/9PD9QFRXZLLL"><img alt="Get it from Microsoft" src="https://get.microsoft.com/images/en-us%20dark.svg" height="48"></a>
  <a href="https://play.google.com/store/apps/details?id=ch.wysscenter.dbsannotator"><img alt="Get it on Google Play" src="https://play.google.com/intl/en_us/badges/static/images/badges/en_badge_web_generic.png" height="72"></a>
</p>

On Linux, use the
[terminal install from GitHub](https://dbs-annotator.readthedocs.io/en/latest/installation.html#install-on-linux).
macOS and iPadOS are coming.

The [documentation](https://dbs-annotator.readthedocs.io/) covers the visit
step by step, the reports, and the output format.

## What it is not

- It is not a medical device and does not carry a CE mark.
- It does not connect to or program the stimulator. Settings are typed in
  during the visit; on a computer or iPad they can also be filled in afterwards
  from a Medtronic Percept session export.
- It does not recommend settings. Where a report ranks configurations, it ranks
  only the recorded ratings, against targets it prints.

<!-- TODO (authors): a "Why" section, why the app exists and the gap it fills. -->

## For developers

### Repository layout

```
lib/                 the Flutter application (Dart)
test/                automated tests
integration_test/    docs video flows, run on a desktop build
assets/              fonts and brand images bundled with the app
android/ ios/ linux/ macos/ windows/
schema/              the machine-readable domain contract (TSV columns,
                     BIDS naming, stimulation limits, electrode models)
docs/                documentation source (Read the Docs)
tool/                fixture, screenshot, video and brand-asset scripts
paper/               JOSS paper
.github/             CI, issue templates, release runbook (RELEASING.md)
```

### Getting started

Requires the [Flutter SDK](https://docs.flutter.dev/get-started/install)
**3.47 or later** (Dart 3.13+). From the repository root:

```bash
flutter pub get
flutter test        # no device needed
flutter analyze
flutter run         # on this computer, an emulator, or a connected device
```

Nothing needs generating first. The schema contract is committed, so a fresh
clone builds and tests immediately. Platform build notes are in
[Building from source](https://dbs-annotator.readthedocs.io/en/latest/installation.html#building-from-source).

### What the app does

The app opens on **Annotate programming session**, which takes a visit through
five steps: Session, Indication and devices, Initial assessment, Programming
and Finish. The Session step also holds **Reports and exports**, which opens
earlier visits and exports a session report, a report across visits, a
combined table or a BIDS folder. A side menu holds the settings.

### Output

Every visit is saved in a BIDS folder: a `_beh.tsv` with one row per
configuration and one `scale_<name>` column per rating, each run's initial
assessment in `scans.tsv`, the visit's target, leads and IPGs in
`sessions.tsv`, and the DBS indication in `participants.tsv`, each with a JSON
sidecar documenting every column. A synthetic example folder is in
[`test/fixtures/bids`](test/fixtures/bids):

```python
import pandas as pd

path = (
    "test/fixtures/bids/sub-01/ses-20260203/beh/sub-01_ses-20260203_task-programming_run-01_beh.tsv"
)
df = pd.read_csv(path, sep="\t", na_values=["n/a"])
```

**BIDS folder (zip)**, on the Finish step and under Reports and exports, lays
a set of visits out as a `sub-XX/ses-YYYYMMDD/beh/` tree.

Reports come out as PDF and Word, both built from the same numbers so they
cannot disagree. The full format reference is in the
[documentation](https://dbs-annotator.readthedocs.io/en/latest/output_format.html).

### Contributing and releases

See [CONTRIBUTING.md](CONTRIBUTING.md). Maintainers publishing a release: see
[.github/RELEASING.md](.github/RELEASING.md).

## Citing

If you use DBS Annotator in published work, please cite it; see
[CITATION.cff](CITATION.cff).

## Acknowledgements

Reading the Medtronic Percept session export follows
[perceive](https://github.com/neuromodulation/perceive), the open research toolbox
for Percept recordings founded by Wolf-Julian Neumann, Gerd Tinkhauser and Tomas
Sieger and maintained by Jojo Vanhoecke and colleagues at Charité. No perceive code
is included.

## License

MIT. See [LICENSE](LICENSE).
