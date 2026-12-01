import 'dart:convert';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemNavigator;
import 'package:pdf/pdf.dart' show PdfPageFormat;
import 'package:window_manager/window_manager.dart';

import 'dart:io';

import '../core/bids.dart';
import '../core/bids_dataset.dart' show DatasetEntry;
import '../core/bids_merge.dart' show nextFreeRun;
import '../core/bids_sidecar.dart';
import '../core/electrode/amplitude.dart';
import '../core/electrode/contact_state.dart';
import '../core/electrode/electrode_model.dart';
import '../core/electrode/stimulation_rule.dart';
import '../core/electrode/tokens.dart';
import '../core/prefs/user_prefs.dart';
import '../core/schema_columns.dart' show isInitialValue, stimColumns;
import '../core/session/authoring.dart';
import '../core/session/bids_folder.dart';
import '../core/session/bids_session.dart';
import '../core/session/device_fill.dart';
import '../core/session/scale_presets.dart';
import '../core/session/tsv_kind.dart';
import '../core/session/scale_scoring.dart'
    show
        ScaleMode,
        ScalePref,
        computeAggregateIndex,
        parseScaleTargets,
        scaleModeFromString;
import '../core/session/session_row.dart';
import '../core/timestamps.dart' show recordedTime;
import '../report/entry_charts.dart';
import '../report/report_data.dart';
import '../report/report_sections.dart';
import '../report/session_docx.dart';
import '../report/session_pdf.dart';
import '../app_info.dart';
import 'amplitude_split.dart';
import 'bids_export.dart';
import 'bids_merge_ui.dart' show canWriteChosenFolder;
import 'electrode_view.dart';
import 'list_editor_dialog.dart';
import 'report_images.dart';
import 'report_sections_dialog.dart';
import 'session/entries_table.dart';
import 'session/entry_charts_view.dart';
import 'scale_presets_dialog.dart';
import 'scale_targets_dialog.dart';
import 'save_target.dart';
import 'scale_slider.dart';
import 'share_util.dart';
import 'bids_folders.dart';
import 'device_fill_dialog.dart';
import 'devices_dialog.dart';
import 'import_export_panel.dart';
import 'recording_file.dart';
import 'report_action_row.dart';
import 'stim_defaults_dialog.dart';
import 'wizard_parts.dart';
import 'stim_params_form.dart';
import 'theme.dart';
import 'visit_list.dart' show kAllPatients;

/// A programming session in five steps, from the session files to Finish,
/// saved into a BIDS folder.
class SessionScreen extends StatefulWidget {
  const SessionScreen({
    super.key,
    this.catalog,
    this.limits,
    this.scalePresets,
    this.authoring,
  });

  /// Injectable for headless tests; loaded from bundled assets when null.
  final ElectrodeCatalog? catalog;
  final StimLimits? limits;
  final ScalePresets? scalePresets;

  /// A session already open, so Setup does not ask for one; injectable for
  /// headless tests. A fresh one is created when null.
  final SessionAuthoring? authoring;

  @override
  State<SessionScreen> createState() => _SessionScreenState();
}

/// Desktop-identical number formatting: f"{x:.2f}".rstrip("0").rstrip(".").
String _fmtValue(double v) {
  var out = v.toStringAsFixed(2);
  while (out.endsWith('0')) {
    out = out.substring(0, out.length - 1);
  }
  if (out.endsWith('.')) out = out.substring(0, out.length - 1);
  return out;
}

/// The sentence for electrode models a file names that the catalogue lacks.
String _unknownModelsNotice(List<String> models) {
  if (models.length == 1) {
    return 'This file names an electrode model, ${models.first}, that is not '
        'in the catalogue.';
  }
  final head = models.sublist(0, models.length - 1).join(', ');
  return 'This file names electrode models $head and ${models.last} that are '
      'not in the catalogue.';
}

/// One clinical scale of the initial assessment: name and score.
class _ClinicalScaleEdit {
  final name = TextEditingController();
  final score = TextEditingController();

  void dispose() {
    name.dispose();
    score.dispose();
  }
}

/// One rating of Programming: its bounds, slider [value] and [omitted]
/// "not assessed" toggle. It starts not assessed until the slider is moved.
class _SessionScaleEdit {
  _SessionScaleEdit({
    required double min,
    required double max,
    String name = '',
    this.mode = ScaleMode.min,
    this.custom,
    this.step,
  }) : value = min,
       omitted = true {
    this.name.text = name;
    minCtrl.text = _fmtValue(min);
    maxCtrl.text = _fmtValue(max);
  }

  final name = TextEditingController();
  final minCtrl = TextEditingController();
  final maxCtrl = TextEditingController();
  double value;
  bool omitted;

  /// The rating step of an official item; null for a continuous bar.
  double? step;

  /// How this scale is scored when ranking configurations (the desktop export
  /// dialog's Min / Max / Custom radio). Seeded from the preset's contract cell
  /// and editable via [showScaleTargetsDialog].
  ScaleMode mode;
  double? custom;

  static double? _number(String text) {
    final parsed = double.tryParse(text.trim().replaceAll(',', '.'));
    return parsed != null && parsed.isFinite ? parsed : null;
  }

  double minOr(double fallback) => _number(minCtrl.text) ?? fallback;
  double maxOr(double fallback) => _number(maxCtrl.text) ?? fallback;

  /// The slider range, and [value] held inside it.
  ({double min, double max, double value}) bounds(StimLimits limits) {
    final min = minOr(limits.sessionScale.min);
    var max = maxOr(limits.sessionScale.max);
    if (max <= min) max = min + 1;
    return (min: min, max: max, value: value.clamp(min, max).toDouble());
  }

  void dispose() {
    name.dispose();
    minCtrl.dispose();
    maxCtrl.dispose();
  }
}

/// One side's stimulation inputs: form controllers and electrode contacts.
class _SideInputs {
  final freq = TextEditingController();
  final amp = TextEditingController();
  final pulseWidth = TextEditingController();
  Map<ContactKey, ContactState> states = {};
  ContactState caseState = ContactState.off;
  String validationError = '';

  /// False while the side is locked against edits.
  bool enabled = true;

  /// Amplitude split percentages, aligned to the active cathodes; used to
  /// serialize `left/right_amplitude` when >= 2 cathodes are active.
  List<double> ampSplit = const [];

  void dispose() {
    freq.dispose();
    amp.dispose();
    pulseWidth.dispose();
  }
}

const _stepNames = [
  'Session',
  'Indication and devices',
  'Initial assessment',
  'Programming',
  'Finish',
];
const _ipgPositions = [
  'Left chest',
  'Right chest',
  'Left abdomen',
  'Right abdomen',
];
const _medicationLines = 5;

/// The Patient list's entry for a patient not in the folder yet.
const _kNewPatient = '+';
const _assessmentStep = 2;
const _programmingStep = 3;
const _finishStep = 4;

const RecordingWords _words = (
  entry: 'change',
  what: 'this visit',
  thing: 'the session',
  staysInApp: 'This visit stays in the app.',
  exportUnderOtherRun: 'Export it under a different run.',
  savedInApp: 'The visit is saved in the app.',
  filedOnFirstEntry: 'The visit is filed there from the first save.',
  newDialogTitle: 'Create new session file',
  newFileSaid: 'New session',
  recoveryTitle: 'Unfinished session found',
);

class _SessionScreenState extends State<SessionScreen>
    with RecordingFile<SessionScreen, SessionAuthoring> {
  late SessionAuthoring _authoring = widget.authoring ?? SessionAuthoring();
  final _ids = BidsEntries('programming');
  // Notes are per-context: the initial-config notes persist across inserts (the
  // user keeps refining them); recording notes clear after each block.
  final _notesInitCtrl = TextEditingController();
  final _pathologyCtrl = TextEditingController();
  final _targetCtrl = TextEditingController();
  final _leftIpgCtrl = TextEditingController(text: kDefaultIpg);
  final _rightIpgCtrl = TextEditingController();
  final _leftIpgPositionCtrl = TextEditingController();
  final _rightIpgPositionCtrl = TextEditingController();

  /// Whether one IPG drives both leads, so the right field is hidden.
  bool _sameIpg = true;
  final _medicationsCtrl = TextEditingController();
  final _notesRecCtrl = TextEditingController();

  final _leftInit = _SideInputs();
  final _rightInit = _SideInputs();
  final _leftRec = _SideInputs();
  final _rightRec = _SideInputs();

  /// The leads and initial sides Programming was last filled from.
  String? _seededFrom;

  /// The BIDS folder chosen when the open file was started or opened.
  String? _startedIn;
  int? _initialBlock;
  String? _initialSaved;
  final _clinicalScales = <_ClinicalScaleEdit>[];
  final _sessionScales = <_SessionScaleEdit>[];
  // Removed rows are kept here so their controllers outlive the frame in
  // which their TextField unmounts; disposed with the screen.
  final _removedClinical = <_ClinicalScaleEdit>[];
  final _removedSession = <_SessionScaleEdit>[];

  int _currentStep = 0;
  final _stepScroll = ScrollController();

  /// The rows as they were when the final settings were last confirmed.
  String? _finalConfirmed;

  /// Shown on the Patient ID field when a session is started without one.
  String? _subjectError;
  String? _modelName;

  /// The right lead's model when it differs from the left one; null while
  /// both leads are [_modelName].
  String? _rightModelName;

  /// Whether the block about to be inserted is the one the patient leaves on.
  bool _leavesOn = false;

  /// Whether the block about to be inserted is starred.
  bool _starNext = false;

  /// The saved configuration being edited, when one is.
  String? _editingBlock;

  /// The Programming inputs as last saved or loaded, to tell unsaved changes.
  String _savedSignature = '';
  // The indication whose scales are loaded.
  String? _selectedClinicalPreset;
  // Selected program name (desktop program combo).
  String? _selectedProgram;
  // Per-user overrides (programs + presets), loaded async.
  UserPrefs _prefs = UserPrefs();
  late final Future<(ElectrodeCatalog, StimLimits, ScalePresets)> _contracts;

  /// The BIDS folder new sessions are saved in, and the patients it holds.
  BidsFolder? _folder;
  List<String> _patients = const [];
  String? _browsed;

  /// The patient whose last visit filled the clinical details, and that
  /// visit's date; null when nothing was filled.
  String? _prefilledFor;
  String _prefilledVisit = '';

  @override
  void initState() {
    super.initState();
    _contracts = _loadContracts();
    _ids.subject.addListener(() {
      final typed = _ids.subject.text.trim();
      if (_subjectError != null && typed.isNotEmpty) {
        setState(() => _subjectError = null);
      }
      if (!_started && _prefilledFor != null && typed != _prefilledFor) {
        setState(_clearVisitInputs);
      }
    });
    loadUserPrefs().then((p) {
      if (!mounted) return;
      setState(() {
        _prefs = p;
        _folder = p.startFolder;
      });
      _loadPatients();
      themeMode.addListener(_rememberAppearance);
      textScale.addListener(_rememberAppearance);
    });
    if (widget.authoring case final a?) {
      _fillSessionDetails(a.rows);
      _loadPathologyScales();
    }
  }

  // Chart data is derived from every inserted row, so it is cached and rebuilt
  // only when the rows actually change. Without this it would be recomputed on
  // every setState -- i.e. on every slider tick in this step -- and, because
  // EntryChartData holds maps with no value equality, every panel would repaint
  // too.
  EntryChartData? _entryChartsCache;
  List<ScalePref>? _entryChartsPrefs;

  EntryChartData _entryCharts() {
    final prefs = _scalePrefs();
    // Also rebuild when the TARGETS change, not only the rows: the bounds set
    // the scales panel's y axis and the modes decide which block is banded, so
    // caching on rows alone left the figure stale after editing either.
    if (_entryChartsCache == null || !listEquals(_entryChartsPrefs, prefs)) {
      _entryChartsPrefs = prefs;
      _entryChartsCache = buildEntryChartData(
        _authoring.rows,
        scalePrefs: prefs,
      );
    }
    return _entryChartsCache!;
  }

  /// Call wherever [_authoring] is mutated, or the figure goes stale.
  void _invalidateEntryCharts() => _entryChartsCache = null;

  /// The optimisation targets for every named session scale: the single input
  /// to both the on-screen ranking and the report's, so the green bands on the
  /// charts and in the document can never point at different blocks.
  List<ScalePref> _scalePrefs() => [
    for (final s in _sessionScales)
      if (s.name.text.trim().isNotEmpty)
        (
          name: s.name.text.trim(),
          min: s.minOr(0),
          max: s.maxOr(10),
          mode: s.mode,
          custom: s.custom,
        ),
  ];

  /// Edit the targets, then push them back onto the ratings so they, the
  /// figure and the report all stay in agreement.
  Future<void> _editScaleTargets() async {
    final updated = await showScaleTargetsDialog(context, _scalePrefs());
    if (updated == null || !mounted) return;
    final byName = {for (final p in updated) p.name: p};
    setState(() {
      for (final s in _sessionScales) {
        final p = byName[s.name.text.trim()];
        if (p == null) continue;
        s.minCtrl.text = _fmtValue(p.min);
        s.maxCtrl.text = _fmtValue(p.max);
        s.mode = p.mode;
        s.custom = p.custom;
      }
    });
  }

  /// Put every picklist back to the bundled one, after asking.
  Future<void> _restoreDefaultLists() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Restore default lists?'),
        content: const Text(
          'The DBS indications, anatomical targets, leads and IPGs, '
          'stimulation defaults, programs, clinical scales and ratings go back '
          'to the ones that come with the app, and your own additions are '
          'removed. Saved sessions are not changed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Restore'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    setState(() {
      _prefs.restoreDefaultLists();
      if (!_programs.contains(_selectedProgram)) _selectedProgram = null;
    });
    await saveUserPrefs(_prefs);
  }

  /// The report content, computed ONCE per export and shared by the graphics
  /// step and both builders, so the two formats cannot disagree and
  /// `DateTime.now()` is read a single time.
  ///
  /// The rating bounds and optimisation modes go through as [ScalePref]s.
  /// Without them the report falls back to a 0-10 default, and the chart's
  /// y-axis clamp and the whole ranking ignore what the user typed.
  SessionReportData _reportData() => buildSessionReportData(
    rows: _authoring.rows,
    scalePrefs: _scalePrefs(),
    // Provenance: the report prints which file it came from, so it can be
    // tied back to one run among several of the same session.
    sourceFile: savePath == null
        ? _ids.name.filename
        : pickedBasename(savePath!),
  );

  /// Report paper size from the user preference, applied to BOTH formats so the
  /// PDF and the Word document always agree.
  bool get _reportLetter =>
      (_prefs.reportPageSize ?? kDefaultReportPageSize) == 'letter';

  /// Effective program names (user override, else the desktop defaults).
  List<String> get _programs => _prefs.programs ?? kDefaultPrograms;

  /// Desktop default electrode (step1_view: preselect "Medtronic SenSight
  /// B33005"), so the L/R canvases render immediately instead of a placeholder.
  static const String kDefaultModel = 'Medtronic SenSight B33005';

  /// The IPG Setup starts from, like [kDefaultModel] for the lead.
  static const String kDefaultIpg = 'Medtronic Percept RC';

  Future<(ElectrodeCatalog, StimLimits, ScalePresets)> _loadContracts() async {
    final catalog = widget.catalog ?? await loadElectrodeCatalog();
    final limits = widget.limits ?? await loadStimLimits();
    final presets = widget.scalePresets ?? await loadScalePresets();
    if (_modelName == null && catalog.models.containsKey(kDefaultModel)) {
      _modelName = kDefaultModel;
    }
    return (catalog, limits, presets);
  }

  @override
  void dispose() {
    themeMode.removeListener(_rememberAppearance);
    textScale.removeListener(_rememberAppearance);
    _ids.dispose();
    _stepScroll.dispose();
    _notesInitCtrl.dispose();
    _notesRecCtrl.dispose();
    _pathologyCtrl.dispose();
    _targetCtrl.dispose();
    _leftIpgCtrl.dispose();
    _rightIpgCtrl.dispose();
    _leftIpgPositionCtrl.dispose();
    _rightIpgPositionCtrl.dispose();
    _medicationsCtrl.dispose();
    _leftInit.dispose();
    _rightInit.dispose();
    _leftRec.dispose();
    _rightRec.dispose();
    for (final s in [..._clinicalScales, ..._removedClinical]) {
      s.dispose();
    }
    for (final s in [..._sessionScales, ..._removedSession]) {
      s.dispose();
    }
    super.dispose();
  }

  void _snack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  /// The `left_amplitude`/`right_amplitude` cell to WRITE for a side: '' when
  /// blank, otherwise the total encoded by encodeAmplitude.
  ///
  /// Named `_encodeAmplitudeCell`, not `_amplitudeCell`, because
  /// report_data.dart has an unrelated `_amplitudeCell` that RENDERS a stored
  /// cell for a report table. Two functions with one name on opposite sides of
  /// the same column invite exactly the wrong assumption.
  static String _encodeAmplitudeCell(String text) {
    final t = text.trim();
    if (t.isEmpty) return '';
    final v = double.tryParse(t);
    return v == null ? t : encodeAmplitude(v, const []);
  }

  /// True when every stim field is blank or within limits; otherwise shows
  /// the blocking snackbar.
  bool _stimInRange(StimLimits limits, _SideInputs left, _SideInputs right) {
    final outOfRange = [
      rangeError(left.freq.text, limits.frequency),
      rangeError(left.amp.text, limits.amplitude),
      rangeError(left.pulseWidth.text, limits.pulseWidth),
      rangeError(right.freq.text, limits.frequency),
      rangeError(right.amp.text, limits.amplitude),
      rangeError(right.pulseWidth.text, limits.pulseWidth),
    ].whereType<String>();
    if (outOfRange.isNotEmpty) {
      _snack('Fix out-of-range stimulation values before inserting.');
      return false;
    }
    return true;
  }

  /// The 10 stimulation TSV cells from the given L/R inputs (initial or
  /// recording pair).
  Map<String, String> _stimCells(
    ElectrodeCatalog catalog,
    _SideInputs left,
    _SideInputs right,
  ) {
    final leads = _leads(catalog);
    var leftTokens = (anode: '', cathode: '');
    var rightTokens = (anode: '', cathode: '');
    if (leads.left case final model?) {
      leftTokens = encodeTokens(left.states, left.caseState, model);
    }
    if (leads.right case final model?) {
      rightTokens = encodeTokens(right.states, right.caseState, model);
    }
    return {
      'left_stim_freq': left.freq.text.trim(),
      'left_anode': leftTokens.anode,
      'left_cathode': leftTokens.cathode,
      'left_amplitude': _amplitudeFor(left, leftTokens),
      'left_pulse_width': left.pulseWidth.text.trim(),
      'right_stim_freq': right.freq.text.trim(),
      'right_anode': rightTokens.anode,
      'right_cathode': rightTokens.cathode,
      'right_amplitude': _amplitudeFor(right, rightTokens),
      'right_pulse_width': right.pulseWidth.text.trim(),
    };
  }

  /// Serialize a side's amplitude: an "a_b" split across cathodes when >= 2 are
  /// active (using the amplitude-split percentages), else the plain total.
  String _amplitudeFor(
    _SideInputs side,
    ({String anode, String cathode}) tokens,
  ) {
    final cathodes = tokens.cathode
        .split('_')
        .where((t) => t.isNotEmpty && t != 'case')
        .toList();
    final total = double.tryParse(side.amp.text.trim());
    if (cathodes.length >= 2 &&
        total != null &&
        side.ampSplit.length == cathodes.length) {
      return encodeAmplitude(total, side.ampSplit);
    }
    return _encodeAmplitudeCell(side.amp.text);
  }

  /// Copy one side's electrode + param state (for seeding recording from
  /// initial). Maps/lists are copied so the two pairs stay independent.
  void _copySide(_SideInputs from, _SideInputs to) {
    to.freq.text = from.freq.text;
    to.amp.text = from.amp.text;
    to.pulseWidth.text = from.pulseWidth.text;
    to.states = Map.of(from.states);
    to.caseState = from.caseState;
    to.enabled = from.enabled;
    to.ampSplit = List.of(from.ampSplit);
  }

  /// Write the initial assessment as one is_initial block when leaving its
  /// step, rewriting that block on later visits. False when values are invalid.
  bool _saveInitial(ElectrodeCatalog catalog, StimLimits limits) {
    final stim = _stimCells(catalog, _leftInit, _rightInit);
    final scales = [
      for (final s in _clinicalScales)
        (name: s.name.text.trim(), value: s.score.text.trim()),
    ];
    final notes = _notesInitCtrl.text.trim();
    final medications = _medicationsCtrl.text.trim();
    final models = (_modelName ?? '', _rightModelName ?? _modelName ?? '');
    final details = _sessionDetails;
    final signature = _initialSignature(catalog);
    if (signature == _initialSaved) return true;
    final empty =
        stim.values.every((v) => v.isEmpty) &&
        scales.every((s) => s.value.isEmpty) &&
        notes.isEmpty &&
        medications.isEmpty;
    if (empty && _initialBlock == null) return true;
    if (!_stimInRange(limits, _leftInit, _rightInit)) return false;
    _invalidateEntryCharts();
    final before = _authoring.rows
        .where((r) => r.blockId == '$_initialBlock')
        .firstOrNull;
    final inserted = _authoring.addInsert(
      isInitial: true,
      stim: stim,
      scales: scales,
      programId: _selectedProgram ?? '',
      leftElectrodeModel: models.$1,
      rightElectrodeModel: models.$2,
      pathology: details.pathology,
      target: details.target,
      leftIpgModel: details.leftIpg,
      rightIpgModel: details.rightIpg,
      leftIpgPosition: details.leftIpgPosition,
      rightIpgPosition: details.rightIpgPosition,
      medications: medications,
      notes: notes,
      replacing: _initialBlock,
    );
    _initialBlock = int.parse(inserted.first.blockId);
    if (before != null && before.fromDevice.isNotEmpty) {
      _authoring.setOnBlock(inserted.first.blockId, {
        'from_device': keptDeviceColumns(before, inserted.first),
      });
    }
    _initialSaved = signature;
    autosave();
    _snack(
      stim.values.every((v) => v.isEmpty)
          ? 'Initial assessment saved without stimulation settings. Enter '
                'them, or fill them from the Percept export on Finish.'
          : 'Initial assessment saved.',
    );
    return true;
  }

  /// Everything the initial assessment saves, to tell whether it changed.
  String _initialSignature(ElectrodeCatalog catalog) {
    final d = _sessionDetails;
    return jsonEncode([
      _stimCells(catalog, _leftInit, _rightInit),
      [
        for (final s in _clinicalScales)
          '${s.name.text.trim()}=${s.score.text.trim()}',
      ],
      _notesInitCtrl.text.trim(),
      _medicationsCtrl.text.trim(),
      _selectedProgram,
      _modelName ?? '',
      _rightModelName ?? _modelName ?? '',
      d.pathology,
      d.target,
      d.leftIpg,
      d.rightIpg,
      d.leftIpgPosition,
      d.rightIpgPosition,
    ]);
  }

  /// Pathology, target and IPGs as chosen in Setup, written on every row.
  ({
    String pathology,
    String target,
    String leftIpg,
    String rightIpg,
    String leftIpgPosition,
    String rightIpgPosition,
  })
  get _sessionDetails => (
    pathology: _pathologyCtrl.text.trim(),
    target: _targetCtrl.text.trim(),
    leftIpg: _leftIpgCtrl.text.trim(),
    rightIpg: (_sameIpg ? _leftIpgCtrl : _rightIpgCtrl).text.trim(),
    leftIpgPosition: _leftIpgPositionCtrl.text.trim(),
    rightIpgPosition: (_sameIpg ? _leftIpgPositionCtrl : _rightIpgPositionCtrl)
        .text
        .trim(),
  );

  /// Write the indication, target, leads and IPGs into every saved row when
  /// they were changed after the first entry, and save.
  void _syncVisitDetails() {
    if (_authoring.rows.isEmpty) return;
    final d = _sessionDetails;
    final cells = {
      'dbs_indication': d.pathology,
      'target': d.target,
      'left_ipg_model': d.leftIpg,
      'right_ipg_model': d.rightIpg,
      'left_ipg_position': d.leftIpgPosition,
      'right_ipg_position': d.rightIpgPosition,
      'left_electrode_model': _modelName ?? '',
      'right_electrode_model': _rightModelName ?? _modelName ?? '',
    };
    final changed = _authoring.rows.any((r) {
      final m = r.toMap();
      return cells.entries.any((e) => m[e.key] != e.value);
    });
    if (!changed) return;
    _authoring.setOnEveryRow(cells);
    _invalidateEntryCharts();
    autosave();
  }

  /// Fill pathology, target and IPG from an opened or recovered file.
  void _fillSessionDetails(List<SessionRow> rows) {
    _pathologyCtrl.text = sessionValueIn(rows, (r) => r.pathology);
    _targetCtrl.text = sessionValueIn(rows, (r) => r.target);
    _fillIpgs(
      sessionValueIn(rows, (r) => r.leftIpgModel),
      sessionValueIn(rows, (r) => r.rightIpgModel),
      sessionValueIn(rows, (r) => r.leftIpgPosition),
      sessionValueIn(rows, (r) => r.rightIpgPosition),
    );
  }

  /// Fill both IPGs, shown as one when the right one repeats the left.
  void _fillIpgs(String left, String right, String leftAt, String rightAt) {
    _leftIpgCtrl.text = left;
    _rightIpgCtrl.text = right;
    _leftIpgPositionCtrl.text = leftAt;
    _rightIpgPositionCtrl.text = rightAt;
    _sameIpg = right.isEmpty || (right == left && rightAt == leftAt);
  }

  /// Edit and save one of the Setup lists with the shared list editor.
  /// [defaults] is the bundled list, shown in [section] of the user guide.
  Future<void> _editList(
    String title,
    List<String> items,
    void Function(List<String>) keep, {
    required List<String> defaults,
    required String section,
    required String addLabel,
  }) async {
    final result = await showDialog<List<String>>(
      context: context,
      builder: (_) => ListEditorDialog(
        title: title,
        items: List.of(items),
        defaults: defaults,
        section: section,
        addLabel: addLabel,
      ),
    );
    if (result == null || !mounted) return;
    setState(() => keep(result));
    await saveUserPrefs(_prefs);
  }

  Future<void> _editIndications(ScalePresets presets) => _editList(
    'DBS indications',
    _prefs.pathologies ?? presets.pathologies,
    (l) => _prefs.pathologies = l,
    defaults: presets.pathologies,
    section: 'dbs-indications',
    addLabel: 'Add indication',
  );

  Future<void> _editTargets(ScalePresets presets) => _editList(
    'Anatomical targets',
    _prefs.targets ?? presets.targets,
    (l) => _prefs.targets = l,
    defaults: presets.targets,
    section: 'anatomical-targets',
    addLabel: 'Add target',
  );

  bool get _started => hasFile || widget.authoring != null;

  /// Move to [step], saving the initial assessment when leaving it, and show
  /// the step from its top.
  Future<void> _goTo(int step) async {
    if (step == _currentStep) return;
    if (_currentStep == 0 && _started && !await _followNewName()) return;
    if (step > 0 && !_started) {
      if (_ids.subject.text.trim().isEmpty) {
        setState(() => _subjectError = 'Enter or choose the patient ID');
        _snack(
          'Enter or choose the patient ID, so the data has somewhere to be '
          'saved.',
        );
        return;
      }
      if (!await _newSession() || !mounted) return;
    }
    if (_currentStep == _assessmentStep) {
      final (rawCatalog, limits, _) = await _contracts;
      final catalog = rawCatalog.withDevices(_prefs.devices);
      if (!mounted || !_saveInitial(catalog, limits)) return;
    }
    if (!mounted) return;
    setState(() {
      if (step == _programmingStep) _seedProgramming();
      _currentStep = step;
    });
    if (_stepScroll.hasClients) _stepScroll.jumpTo(0);
  }

  /// Fill Programming from the initial assessment whenever that or a lead
  /// changed since the last fill; runs inside setState.
  void _seedProgramming() {
    final from = [
      _modelName,
      _rightModelName,
      ..._sideParts(_leftInit),
      ..._sideParts(_rightInit),
    ].join('|');
    if (from == _seededFrom || _editingBlock != null) return;
    final replacing = _seededFrom != null;
    _copySide(_leftInit, _leftRec);
    _copySide(_rightInit, _rightRec);
    _seededFrom = from;
    _savedSignature = _recSignature();
    if (replacing) {
      _snack('Programming starts from the updated initial assessment.');
    }
  }

  List<Object> _sideParts(_SideInputs s) => [
    s.freq.text,
    s.amp.text,
    s.pulseWidth.text,
    s.enabled,
    s.caseState,
    ...[for (final e in s.states.entries) '${e.key}=${e.value}']..sort(),
    ...s.ampSplit,
  ];

  /// Everything the Programming step would save, as one comparable string.
  String _recSignature() => [
    for (final s in [_leftRec, _rightRec]) ..._sideParts(s),
    for (final s in _sessionScales) ...[s.name.text, s.value, s.omitted],
    _notesRecCtrl.text,
    _selectedProgram,
    _starNext,
    _leavesOn,
  ].join('|');

  /// One Programming block (is_initial=0); omitted ratings write the
  /// contract's omitted literal.
  void _insertRecording(ElectrodeCatalog catalog, StimLimits limits) {
    if (!_stimInRange(limits, _leftRec, _rightRec)) return;
    _invalidateEntryCharts();
    final editing = _editingBlock;
    final previous = editing == null
        ? null
        : _authoring.rows.firstWhere((r) => r.blockId == editing);
    final inserted = _authoring.addInsert(
      replacing: editing == null ? null : int.parse(editing),
      isInitial: false,
      stim: _stimCells(catalog, _leftRec, _rightRec),
      scales: [
        for (final s in _sessionScales)
          (
            name: s.name.text.trim(),
            value: s.omitted
                ? limits.sessionScaleOmittedTsv
                : _fmtValue(s.bounds(limits).value),
          ),
      ],
      programId: _selectedProgram ?? '',
      leftElectrodeModel: _modelName ?? '',
      rightElectrodeModel: _rightModelName ?? _modelName ?? '',
      pathology: _sessionDetails.pathology,
      target: _sessionDetails.target,
      leftIpgModel: _sessionDetails.leftIpg,
      rightIpgModel: _sessionDetails.rightIpg,
      leftIpgPosition: _sessionDetails.leftIpgPosition,
      rightIpgPosition: _sessionDetails.rightIpgPosition,
      starred: _starNext,
      notes: _notesRecCtrl.text.trim(),
    );
    final id = inserted.first.blockId;
    if (previous != null) {
      _authoring.setOnBlock(id, {
        'acq_time': previous.acqTime,
        'append_id': previous.appendId,
        'from_device': keptDeviceColumns(previous, inserted.first),
      });
    }
    if (_leavesOn) {
      _authoring.markFinalBlock(id);
    } else if (previous?.isFinal == '1') {
      _authoring.markFinalBlock(null);
    }
    setState(() {
      _notesRecCtrl.clear();
      _leavesOn = false;
      _starNext = false;
      _editingBlock = null;
      _savedSignature = _recSignature();
    });
    autosave();
    _snack(
      editing == null
          ? 'Configuration #$id saved.'
          : 'Changes to configuration #$id saved.',
    );
  }

  /// Load a saved configuration into the Programming inputs, to change it and
  /// save it in place.
  Future<void> _editBlock(String blockId) async {
    final (rawCatalog, rawLimits, _) = await _contracts;
    if (!mounted) return;
    final limits = rawLimits.withDefaults(_prefs.stimDefaults);
    final leads = _leads(rawCatalog.withDevices(_prefs.devices));
    final block = [
      for (final r in _authoring.rows)
        if (r.blockId == blockId) r,
    ];
    if (block.isEmpty) return;
    final first = block.first;
    setState(() {
      _fillSide(_leftRec, first, left: true, model: leads.left);
      _fillSide(_rightRec, first, left: false, model: leads.right);
      for (final scale in _sessionScales) {
        final rated = block
            .where((r) => r.scaleName.trim() == scale.name.text.trim())
            .firstOrNull;
        final value = double.tryParse(rated?.scaleValue ?? '');
        scale.omitted =
            value == null || rated!.scaleValue == limits.sessionScaleOmittedTsv;
        if (value != null) scale.value = value;
      }
      _notesRecCtrl.text = first.notes;
      if (_programs.contains(first.programId)) {
        _selectedProgram = first.programId;
      }
      _starNext = first.isStarred == '1';
      _leavesOn = first.isFinal == '1';
      _editingBlock = blockId;
      _savedSignature = _recSignature();
    });
  }

  /// Stop editing without saving; the configuration stays as it was saved.
  void _cancelEdit() => setState(() {
    _editingBlock = null;
    _notesRecCtrl.clear();
    _starNext = false;
    _leavesOn = false;
    _savedSignature = _recSignature();
  });

  /// Delete a saved configuration after asking.
  Future<void> _deleteBlock(String blockId) async {
    final isFinal = _authoring.rows.any(
      (r) => r.blockId == blockId && r.isFinal == '1',
    );
    final yes =
        await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text('Delete configuration #$blockId?'),
            content: Text(
              'Its stimulation settings, ratings and notes are removed from '
              'this session and from the reports. This cannot be undone.'
              '${isFinal ? '\n\nThis is the configuration the patient leaves '
                        'on.' : ''}',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Delete'),
              ),
            ],
          ),
        ) ??
        false;
    if (!yes || !mounted) return;
    final gone = int.parse(blockId);
    int? shifted(int? id) => id == null || id < gone ? id : id - 1;
    setState(() {
      _authoring.removeBlock(blockId);
      _initialBlock = shifted(_initialBlock);
      final editing = _editingBlock == null ? null : int.parse(_editingBlock!);
      _editingBlock = editing == gone ? null : shifted(editing)?.toString();
    });
    _invalidateEntryCharts();
    autosave();
    _snack(
      'Configuration #$blockId deleted. The ones after it moved up by one.',
    );
  }

  void _toggleStar(String blockId) {
    final on = starredBlocksIn(_authoring.rows).contains(blockId);
    setState(() => _authoring.setStarred(blockId, !on));
    _invalidateEntryCharts();
    autosave();
  }

  @override
  RecordingWords get words => _words;

  @override
  TsvKind get tsvKind => TsvKind.programming;

  @override
  BidsName get bidsName => datasetName ?? _ids.name;

  @override
  String serialise() => _authoring.serialize();

  @override
  bool get hasEntries => _authoring.rows.isNotEmpty;

  @override
  String get firstAcqTime => _authoring.rows.first.acqTime;

  @override
  SessionAuthoring readTsv(String content) =>
      SessionAuthoring()..loadExisting(parseAnySessionTsv(content));

  @override
  DatasetEntry datasetEntry(BidsName name, Map<String, dynamic> contract) =>
      sessionEntry(name: name, rows: _authoring.rows, contract: contract);

  @override
  bool isBlank(SessionAuthoring content) => content.rows.isEmpty;

  @override
  String recoveredCount(SessionAuthoring content) =>
      _configurations(testedCount(content.rows));

  @override
  void show(SessionAuthoring content, {required bool reopened}) {
    _invalidateEntryCharts();
    _authoring = content;
    _initialBlock = null;
    _initialSaved = null;
    _seededFrom = null;
    _fillSessionDetails(content.rows);
    _selectedClinicalPreset = null;
    if (reopened) _currentStep = _programmingStep;
    _editingBlock = null;
    _savedSignature = _recSignature();
  }

  @override
  void fillLabels(BidsName name) => _ids.fill(name);

  @override
  Future<void> announceLoaded(String message) async {
    await _loadPathologyScales();
    final unknownModels = await _syncModelsToRows();
    final catalog = (await _contracts).$1.withDevices(_prefs.devices);
    if (!mounted) return;
    setState(() {
      _startedIn = _folder?.path;
      if (_prefillInitial(_authoring.rows, catalog) case final initial?) {
        _initialBlock = int.tryParse(initial.blockId);
        _initialSaved = _initialSignature(catalog);
      }
      _seedProgramming();
    });
    _snack(message);
    if (unknownModels.isNotEmpty) {
      _snack(
        '${_unknownModelsNotice(unknownModels)} The diagrams show '
        '${_modelName ?? 'the selected model'} instead.',
      );
    }
  }

  /// Keep the theme and text size chosen in the side menu for the next start.
  void _rememberAppearance() {
    _prefs
      ..darkTheme = themeMode.value == ThemeMode.dark
      ..textScale = textScale.value;
    saveUserPrefs(_prefs);
  }

  /// The side menu: the settings that apply to every session.
  Widget _drawer((ElectrodeCatalog, StimLimits, ScalePresets)? contracts) {
    final theme = Theme.of(context);
    Widget item(IconData icon, String label, Future<void> Function()? run) =>
        ListTile(
          leading: Icon(icon),
          title: Text(label),
          enabled: run != null,
          onTap: run == null
              ? null
              : () {
                  Navigator.pop(context);
                  run();
                },
        );
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(text, style: theme.textTheme.titleSmall),
    );
    final catalog = contracts?.$1.withDevices(_prefs.devices);
    final limits = contracts?.$2.withDefaults(_prefs.stimDefaults);
    final presets = contracts == null
        ? null
        : mergeScalePresets(contracts.$3, _prefs);
    return Drawer(
      child: SafeArea(
        child: ListView(
          children: [
            heading('Saving'),
            item(Icons.folder_outlined, 'Storage folders (BIDS)', () async {
              await showBidsFoldersDialog(context, _prefs);
              if (!mounted) return;
              final kept = _prefs.bidsFolders ?? const <BidsFolder>[];
              setState(() {
                if (!kept.contains(_folder)) _folder = _prefs.startFolder;
              });
              _loadPatients();
            }),
            heading('Picklists'),
            item(
              Icons.medical_information_outlined,
              'DBS indications',
              presets == null ? null : () => _editIndications(presets),
            ),
            item(
              Icons.my_location_outlined,
              'Anatomical targets',
              presets == null ? null : () => _editTargets(presets),
            ),
            item(
              Icons.memory_outlined,
              'Leads and IPGs',
              catalog == null ? null : () => _editDevices(catalog),
            ),
            heading('Stimulation and scales'),
            item(
              Icons.tune,
              'Stimulation defaults',
              limits == null ? null : () => _editStimDefaults(limits),
            ),
            item(Icons.list_alt, 'Programs', _editPrograms),
            item(
              Icons.assignment_outlined,
              'Clinical scales',
              presets == null ? null : () => _editClinicalPresets(presets),
            ),
            item(
              Icons.star_rate_outlined,
              'Symptom and side effect ratings',
              presets == null ? null : () => _editSessionPresets(presets),
            ),
            item(Icons.flag_outlined, 'Scale targets', _editScaleTargets),
            item(
              Icons.restart_alt,
              'Restore default lists',
              _restoreDefaultLists,
            ),
            heading('Reports'),
            item(Icons.description_outlined, 'Report sections', () async {
              await _askSections(confirm: 'Save');
            }),
            heading('Appearance'),
            ValueListenableBuilder<ThemeMode>(
              valueListenable: themeMode,
              builder: (context, mode, _) => SwitchListTile(
                secondary: const Icon(Icons.dark_mode_outlined),
                title: const Text('Dark theme'),
                value: mode == ThemeMode.dark,
                onChanged: (dark) =>
                    themeMode.value = dark ? ThemeMode.dark : ThemeMode.light,
              ),
            ),
            const ListTile(
              leading: Icon(Icons.format_size),
              title: Text('Text size'),
              trailing: TextSizeButtons(),
            ),
            const Divider(),
            item(Icons.help_outline, 'Help and about', () async {
              showAppAbout(context);
            }),
          ],
        ),
      ),
    );
  }

  Future<void> _loadPatients() async {
    final root = _folder?.path;
    final found = root == null ? const <String>[] : await participantsIn(root);
    if (!mounted) return;
    setState(() {
      _patients = found;
      if (found.isEmpty ||
          _browsed != kAllPatients && !found.contains(_browsed)) {
        _browsed = null;
      }
    });
  }

  /// Put back what a new patient's visit starts from: no indication, target,
  /// stimulation, scales or notes, the default lead and IPG. Call inside
  /// setState, before a new patient's session starts.
  void _clearVisitInputs() {
    _pathologyCtrl.clear();
    _targetCtrl.clear();
    _fillIpgs(kDefaultIpg, '', '', '');
    _modelName = kDefaultModel;
    _rightModelName = null;
    for (final s in [_leftInit, _rightInit, _leftRec, _rightRec]) {
      s.freq.clear();
      s.amp.clear();
      s.pulseWidth.clear();
      s.states = {};
      s.caseState = ContactState.off;
      s.ampSplit = const [];
      s.enabled = true;
    }
    _medicationsCtrl.clear();
    _notesInitCtrl.clear();
    _notesRecCtrl.clear();
    _removedClinical.addAll(_clinicalScales);
    _clinicalScales.clear();
    _removedSession.addAll(_sessionScales);
    _sessionScales.clear();
    _selectedClinicalPreset = null;
    _selectedProgram = null;
    _seededFrom = null;
    _leavesOn = false;
    _starNext = false;
    _prefilledFor = null;
    _prefilledVisit = '';
  }

  /// Fill the DBS indication, target, leads and IPGs from [subject]'s last
  /// visit in the chosen folder, after clearing whatever another patient left.
  /// Each stays editable: a lead can be replaced.
  Future<void> _prefillFromHistory(String subject) async {
    final root = _folder?.path;
    if (root == null || subject.isEmpty || _started) return;
    final history = await patientHistory(root, subject);
    final catalog = (await _contracts).$1.withDevices(_prefs.devices);
    if (!mounted || _started || _ids.subject.text.trim() != subject) return;
    final last = history.lastVisit;
    final known = history.indication.isNotEmpty || last.isNotEmpty;
    String cell(String c) => last[c] ?? '';
    setState(() {
      _clearVisitInputs();
      if (!known) return;
      _pathologyCtrl.text = history.indication;
      _targetCtrl.text = cell('target');
      _fillIpgs(
        cell('left_ipg_model'),
        cell('right_ipg_model'),
        cell('left_ipg_position'),
        cell('right_ipg_position'),
      );
      final left = cell('left_electrode_model');
      final right = cell('right_electrode_model');
      if (catalog.models.containsKey(left)) {
        _modelName = left;
        _rightModelName = right.isEmpty || right == left ? null : right;
      }
      _prefilledFor = subject;
      final at = cell('acq_time');
      _prefilledVisit = at.length >= 10
          ? at.substring(0, 10)
          : cell('session_id').replaceFirst('ses-', '');
    });
    if (known) _loadPathologyScales();
  }

  /// Start a new visit in the chosen BIDS folder; true when it started. [ask]
  /// false when the user already agreed to leave the open file.
  Future<bool> _newSession({bool ask = true}) async {
    final subject = _ids.subject.text.trim();
    if (subject.isEmpty) {
      setState(() => _subjectError = 'Enter or choose the patient ID');
      _snack('Enter the patient ID first.');
      return false;
    }
    final folder = _folder ?? await addBidsFolder(context, _prefs);
    if (folder == null || !mounted) return false;
    if (_folder == null) setState(() => _folder = folder);
    final root = folder.path;
    final dir = Directory(root);
    await dir.create(recursive: true);
    final taken = <String>{
      for (final e in dir.listSync(recursive: true, followLinks: false))
        e.path
            .substring(root.length)
            .replaceAll(r'\', '/')
            .replaceAll(RegExp('^/+'), ''),
    };
    final hidden = RegExp(r'(^|/)\.');
    if (!taken.contains('dataset_description.json') &&
        taken.any((p) => !hidden.hasMatch(p) && !p.startsWith('derivatives'))) {
      _snack(
        '$root has other content and is not a BIDS folder. Choose an empty '
        'folder or one this app saved into.',
      );
      return false;
    }
    final name = nextFreeRun(_ids.name, taken);
    final history = await patientHistory(root, subject);
    final indication = _pathologyCtrl.text.trim();
    if (!mounted) return false;
    if (history.indication.isNotEmpty &&
        indication.isNotEmpty &&
        history.indication != indication &&
        !await _confirm(
          'Change the DBS indication?',
          'This BIDS folder records ${history.indication} for $subject. '
              'Saving this visit changes it to $indication.',
          'Change it',
        )) {
      return false;
    }
    final earlier = await earlierInitial(root, name);
    final catalog = (await _contracts).$1.withDevices(_prefs.devices);
    if (!mounted) return false;
    final started = await newInFolder(
      root: root,
      name: name,
      ask: ask,
      start: () {
        _invalidateEntryCharts();
        _authoring = SessionAuthoring();
        _editingBlock = null;
        _ids.run.text = name.run;
        _initialBlock = null;
        _initialSaved = null;
        _seededFrom = null;
        _startedIn = root;
      },
    );
    if (!started || !mounted) return started;
    if (earlier.isNotEmpty) setState(() => _prefillInitial(earlier, catalog));
    _snack(
      'New session in ${folder.name}. Run ${name.run} is saved there from '
      'the first save.'
      '${earlier.isEmpty ? '' : ' The initial assessment is filled in from '
                'the earlier run; check it before Next.'}',
    );
    return true;
  }

  /// When the patient, visit or folder no longer match the open file, start
  /// a new file for them, asking first when the open one holds entries. False
  /// to stay on the first step.
  Future<bool> _followNewName() async {
    final opened = datasetName;
    final renamed =
        opened != null && opened.filename != _ids.name.filename ||
        _startedIn != null && _folder?.path != _startedIn;
    if (!renamed) return true;
    final kept = savePath == null
        ? 'is kept in the app as a recovery copy'
        : 'stays saved as ${pickedBasename(savePath!)}';
    final otherPatient = opened != null && opened.subject != _ids.name.subject;
    final carry = otherPatient
        ? await _askSamePatient(kept)
        : !hasEntries ||
              await _confirm(
                'Start a new session file?',
                'The session ID or BIDS folder no longer matches the open '
                    'session. The session recorded so far $kept. A new file '
                    'starts for session ${_ids.name.session}, with the '
                    'devices and initial assessment on screen.',
                'Start new file',
                no: 'Keep current file',
              );
    if (carry == null || (!otherPatient && !carry)) {
      if (!mounted) return false;
      setState(() {
        if (opened != null) _ids.fill(opened);
        _folder =
            _prefs.bidsFolders
                ?.where((f) => f.path == _startedIn)
                .firstOrNull ??
            _folder;
      });
      _loadPatients();
      return false;
    }
    if (!carry && mounted) setState(_clearVisitInputs);
    return mounted && await _newSession(ask: false);
  }

  /// Asked when the patient ID of an open session changed: true for the same
  /// patient under a corrected ID, whose devices and initial assessment carry
  /// over, false for a different patient, who starts empty, null to keep the
  /// current file. [kept] says what happens to the session so far.
  Future<bool?> _askSamePatient(String kept) => showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Same patient, or a different one?'),
      scrollable: true,
      content: SizedBox(
        width: 480,
        child: Text(
          'The patient ID no longer matches the open session, which $kept. '
          'A new file starts for patient ${_ids.name.subject}. For the same '
          'patient under a corrected ID, it keeps the devices and initial '
          'assessment on screen; for a different patient, it starts empty.',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Keep current file'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Different patient'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Same patient'),
        ),
      ],
    ),
  );

  /// Fill one side's inputs from the stimulation [row] holds for it.
  void _fillSide(
    _SideInputs s,
    SessionRow row, {
    required bool left,
    required ElectrodeModel? model,
  }) {
    final amp = left ? row.leftAmplitude : row.rightAmplitude;
    final parsed = parseAmplitude(amp);
    s.freq.text = left ? row.leftStimFreq : row.rightStimFreq;
    s.pulseWidth.text = left ? row.leftPulseWidth : row.rightPulseWidth;
    s.amp.text = amp.isEmpty ? '' : presetLabel(parsed.total);
    s.ampSplit = parsed.percentages.length > 1 ? parsed.percentages : const [];
    if (model != null) {
      final decoded = decodeTokens(
        left ? row.leftAnode : row.rightAnode,
        left ? row.leftCathode : row.rightCathode,
        model,
      );
      s.states = decoded.states;
      s.caseState = decoded.caseState;
    }
  }

  /// Fill the initial assessment from [rows], to check and change; nothing is
  /// saved until Next. Returns the initial row used, if any.
  SessionRow? _prefillInitial(List<SessionRow> rows, ElectrodeCatalog catalog) {
    final initial = [
      for (final r in rows)
        if (isInitialValue(r.isInitial)) r,
    ];
    if (initial.isEmpty) return null;
    final first = initial.first;
    final leads = _leads(catalog);
    _fillSide(_leftInit, first, left: true, model: leads.left);
    _fillSide(_rightInit, first, left: false, model: leads.right);
    _medicationsCtrl.text = first.medications;
    _notesInitCtrl.text = first.notes;
    if (_programs.contains(first.programId)) _selectedProgram = first.programId;
    _removedClinical.addAll(_clinicalScales);
    _clinicalScales
      ..clear()
      ..addAll([
        for (final r in initial)
          if (r.scaleName.trim().isNotEmpty)
            _ClinicalScaleEdit()
              ..name.text = r.scaleName
              ..score.text = r.scaleValue,
      ]);
    return first;
  }

  Future<bool> _confirm(
    String title,
    String message,
    String yes, {
    String no = 'Cancel',
  }) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(no),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(yes),
            ),
          ],
        ),
      ) ??
      false;

  /// The file names its own electrode model, so the dropdown follows it. A
  /// mismatch is not cosmetic: it labels one lead's contacts with another
  /// lead's geometry, in the diagrams here and in the report.
  Future<List<String>> _syncModelsToRows() async {
    final catalog = (await _contracts).$1.withDevices(_prefs.devices);
    final named = electrodeModelIn(_authoring.rows);
    final namedRight = electrodeModelIn(_authoring.rows, right: true);
    final unknown = {
      for (final n in [named, namedRight])
        if (n.isNotEmpty && !catalog.models.containsKey(n)) '"$n"',
    }.toList();
    if (mounted && named.isNotEmpty && unknown.isEmpty) {
      setState(() {
        _modelName = named;
        _rightModelName = namedRight.isEmpty || namedRight == named
            ? null
            : namedRight;
      });
    }
    return unknown;
  }

  /// Report sections the user last chose (all of them, by default).
  Set<ReportSection> get _sections {
    final saved = _prefs.reportSections;
    if (saved == null) return kAllReportSections;
    final on = {
      for (final s in ReportSection.values)
        if (saved.contains(s.name)) s,
    };
    // An empty saved list would silently produce a title page and nothing else.
    return on.isEmpty ? kAllReportSections : on;
  }

  /// Ask which sections to include, offering the scale targets alongside, since
  /// they are what the ranking inside two of those sections is measured
  /// against. Returns null if the user cancelled the export.
  Future<Set<ReportSection>?> _askSections({String confirm = 'Next'}) async {
    final chosen = await showReportSectionsDialog(
      context,
      _sections,
      onEditTargets: _editScaleTargets,
      confirm: confirm,
    );
    if (chosen == null) return null;
    setState(() => _prefs.reportSections = [for (final s in chosen) s.name]);
    saveUserPrefs(_prefs);
    return chosen;
  }

  /// Export this session as a one-subject BIDS dataset (zipped).
  ///
  /// The TSV on its own carries BIDS entities in its *name*; this is the tree
  /// those entities describe (`sub-XX/ses-YYYYMMDD/beh/` with the sidecar, a
  /// `dataset_description.json`, a `README`, `participants.tsv` and
  /// `scans.tsv`), which is what a validator and a colleague pooling several
  /// patients actually need.
  Future<void> _exportBids() async {
    if (_authoring.rows.isEmpty) {
      _snack('Save the initial assessment or a configuration first.');
      return;
    }
    if (!await _finalSettled() || !mounted) return;
    final Map<String, dynamic> contract;
    try {
      contract = await loadTsvContract();
    } catch (e) {
      if (mounted) _snack('BIDS export failed: $e');
      return;
    }
    if (!mounted) return;
    await countExport(
      () => exportBidsDataset(
        context,
        anchor: exportKey,
        entries: [
          sessionEntry(
            name: _ids.name,
            rows: _authoring.rows,
            contract: contract,
          ),
        ],
      ),
    );
  }

  /// Build the session report in [format] and share it (mobile) or save it
  /// (desktop). Both formats are built from ONE [SessionReportData] and one
  /// section selection, so they cannot disagree about content.
  Future<void> _exportReport(_Leads leads, {required bool docx}) async {
    if (_authoring.rows.isEmpty) {
      _snack(
        'Save the initial assessment or a configuration before exporting a '
        'report.',
      );
      return;
    }
    if (!await _finalSettled() || !mounted) return;
    final sections = await _askSections();
    if (sections == null || !mounted) return;
    final attestation = await askAttestation(context, rated: true);
    if (attestation == null || !mounted) return;

    // A report is a derivative, not raw data: `_report` is not a BIDS suffix.
    final l = _ids.name;
    final filename = l
        .withSuffix('report', extension: docx ? 'docx' : 'pdf')
        .filename;

    await exportFile(
      context,
      filename: filename,
      anchor: exportKey,
      failureLabel: 'Report export failed',
      initialDirectory: reportFolderFor(
        _prefs,
        root: datasetRoot ?? _folder?.path,
        subject: l.subject,
      ),
      onSaved: (path) => rememberReportFolder(_prefs, path),
      build: () async {
        final data = _reportData();
        // Only rasterise what the chosen sections will actually embed.
        final gfx = await renderReportGraphics(
          data,
          leads.left,
          sections,
          right: leads.right,
        );
        if (docx) {
          return (
            bytes: buildSessionDocx(
              data: data,
              subjectId: l.subject,
              electrodeImages: gfx.electrodes,
              chartPng: gfx.chart,
              pageSize: _reportLetter ? DocxPageSize.letter : DocxPageSize.a4,
              sections: sections,
              attestation: attestation,
            ),
            warning: null,
          );
        }
        final report = await buildSessionPdf(
          data: data,
          subjectId: l.subject,
          electrodeImages: gfx.electrodes,
          chartPng: gfx.chart,
          pageFormat: _reportLetter ? PdfPageFormat.letter : PdfPageFormat.a4,
          sections: sections,
          attestation: attestation,
        );
        return (
          bytes: report.bytes,
          // Silently altering a clinical note is worse than saying so.
          warning: report.lostCharacters
              ? 'Some characters could not be rendered in the PDF and were '
                    'replaced with "?". Add the IBM Plex fonts to assets/fonts/ '
                    'for full Unicode, or export to Word instead.'
              : null,
        );
      },
    );
  }

  Future<void> _fillFromDevice() async {
    final root = datasetRoot;
    final name = datasetName;
    if (root == null || name == null) {
      _snack(
        'Save this session into a BIDS folder first: the export is read '
        "from the visit's ieeg/ folder.",
      );
      return;
    }
    final exports = await perceptExportsIn(root, name);
    if (!mounted) return;
    if (exports.isEmpty) {
      _snack(
        'No Percept export in sub-${BidsName.label(name.subject)}/'
        'ses-${BidsName.label(name.session)}/ieeg/.',
      );
      return;
    }
    final choice = await showDeviceFillDialog(
      context,
      rows: _authoring.rows,
      exports: exports,
    );
    if (choice == null || !mounted) return;
    final catalog = (await _contracts).$1.withDevices(_prefs.devices);
    if (!mounted) return;
    final confirmed = _finalConfirmed == _authoring.serialize();
    final finalBefore = _finalState();
    setState(() {
      _invalidateEntryCharts();
      applyDeviceFill(
        _authoring,
        choice.plan,
        keep: choice.keep,
        add: choice.add,
      );
      _editingBlock = null;
      if (_prefillInitial(_authoring.rows, catalog) case final initial?) {
        _initialBlock = int.tryParse(initial.blockId);
        _initialSaved = _initialSignature(catalog);
      }
    });
    await autosave();
    if (!mounted) return;
    _snack('Stimulation filled from the Percept export.');
    if (_finalState() == finalBefore) {
      if (confirmed) _finalConfirmed = _authoring.serialize();
      return;
    }
    await _confirmFinal(
      note:
          'The Percept fill changed the saved settings. Confirm the final '
          'settings again before the report.',
    );
  }

  /// The number of blocks and the marked block's settings, which a fill
  /// changes when the final settings need confirming again.
  String _finalState() {
    final marked = finalBlockIn(_authoring.rows);
    final row = _authoring.rows
        .where((r) => r.blockId == marked)
        .firstOrNull
        ?.toMap();
    return jsonEncode([
      {for (final r in _authoring.rows) r.blockId}.length,
      for (final c in ['program_id', ...stimColumns]) row?[c] ?? '',
    ]);
  }

  /// The last step: what was recorded, then the exports grouped by reader.
  Widget _finishView(_Leads leads) {
    final configs = testedCount(_authoring.rows);
    final leftOn = finalBlockIn(_authoring.rows);
    final open = _finalOpen;
    final saved = savedLocation;
    Widget action(IconData icon, String label, VoidCallback onTap) =>
        OutlinedButton.icon(
          onPressed: onTap,
          icon: Icon(icon),
          label: Text(label),
        );
    return Column(
      key: exportKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TitledSection(
          title: 'Session summary',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Configurations tested: $configs'),
              if (saved != null) Text('Saved to: $saved'),
            ],
          ),
        ),
        const Divider(height: 48),
        TitledSection(
          title: 'From the device',
          child: Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              action(
                Icons.sensors,
                'Fill from Percept export',
                _fillFromDevice,
              ),
            ],
          ),
        ),
        const Divider(height: 48),
        TitledSection(
          title: 'Final settings',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                leftOn != null
                    ? _settingsOf(leftOn)
                    : open
                    ? 'Not chosen yet'
                    : 'Not recorded',
              ),
              if (open)
                Text(
                  'Asked before the first report or export, and at Close.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              const SizedBox(height: 8),
              action(Icons.home_outlined, 'Choose', _confirmFinal),
            ],
          ),
        ),
        const Divider(height: 48),
        TitledSection(
          title: 'For the patient record',
          child: Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              action(
                Icons.picture_as_pdf,
                'Report (PDF)',
                () => _exportReport(leads, docx: false),
              ),
              action(
                Icons.description_outlined,
                'Report (Word)',
                () => _exportReport(leads, docx: true),
              ),
              PageSizeMenu(prefs: _prefs),
            ],
          ),
        ),
        const Divider(height: 48),
        TitledSection(
          title: 'For research',
          child: Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              action(
                Icons.folder_zip_outlined,
                'BIDS folder (zip)',
                _exportBids,
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Two rows: the stimulation settings (parameters beside electrodes), which
  /// fold away, and the observations (scales beside notes), the observations
  /// first when [observationsFirst]. Narrow screens stack everything.
  /// Wide, the notes end where the scales end, and are never shorter than
  /// three lines.
  Widget _stepBody(
    Widget params,
    Widget electrodes,
    Widget scalesCard,
    Widget notes, {
    bool observationsFirst = false,
    Widget? aboveNotes,
  }) {
    return LayoutBuilder(
      builder: (context, c) {
        final wide = c.maxWidth >= 900;
        Widget pair(Widget a, Widget b) => wide
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: a),
                  const SizedBox(width: 12),
                  Expanded(child: b),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [a, const SizedBox(height: 12), b],
              );
        double field(int lines) =>
            MediaQuery.textScalerOf(context).scale(24.0 * lines) + 28;
        final noteColumn = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (aboveNotes != null) ...[aboveNotes, const SizedBox(height: 12)],
            wide ? Expanded(child: notes) : notes,
          ],
        );
        final observations = wide
            ? Table(
                columnWidths: const {1: FixedColumnWidth(12)},
                children: [
                  TableRow(
                    children: [
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: aboveNotes == null
                              ? field(3)
                              : field(_medicationLines) + 12 + field(3),
                        ),
                        child: scalesCard,
                      ),
                      const SizedBox(),
                      TableCell(
                        verticalAlignment: TableCellVerticalAlignment.fill,
                        child: noteColumn,
                      ),
                    ],
                  ),
                ],
              )
            : pair(scalesCard, noteColumn);
        final stimulation = ExpansionTile(
          title: Text(
            'Stimulation settings',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          initiallyExpanded: _prefs.stimulationExpanded ?? true,
          onExpansionChanged: (open) {
            _prefs.stimulationExpanded = open;
            saveUserPrefs(_prefs);
          },
          tilePadding: EdgeInsets.zero,
          shape: const Border(),
          collapsedShape: const Border(),
          expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
          childrenPadding: const EdgeInsets.only(top: 8),
          children: [pair(params, electrodes)],
        );
        final rows = [stimulation, observations];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            observationsFirst ? rows[1] : rows[0],
            const Divider(height: 28, thickness: 1.2),
            observationsFirst ? rows[0] : rows[1],
          ],
        );
      },
    );
  }

  Future<void> _editDevices(ElectrodeCatalog catalog) async {
    final bundled = (await _contracts).$1;
    if (!mounted) return;
    final result = await showDevicesDialog(
      context,
      devices: catalog.devices,
      defaults: bundled.devices,
    );
    if (result == null || !mounted) return;
    setState(() => _prefs.devices = result);
    await saveUserPrefs(_prefs);
  }

  Widget _modelCard(ElectrodeCatalog catalog) {
    // ElectrodeView resets on model change; mirror it in every captured pair
    // of the side whose lead changed (initial and recording).
    void reset(List<_SideInputs> sides) {
      for (final s in sides) {
        s.states = {};
        s.caseState = ContactState.off;
      }
    }

    Widget menu(
      String label,
      Map<String, List<String>> groups, {
      String? value,
      TextEditingController? controller,
      ValueChanged<String>? onSelected,
    }) => DropdownMenu<String>(
      key: controller == null ? ValueKey('$label $value') : null,
      controller: controller,
      initialSelection: value,
      label: Text(label),
      expandedInsets: EdgeInsets.zero,
      requestFocusOnTap: false,
      onSelected: (name) {
        if (name != null) onSelected?.call(name);
        _syncVisitDetails();
      },
      dropdownMenuEntries: [
        for (final group in groups.entries) ...[
          DropdownMenuEntry(
            value: '#${group.key}',
            label: group.key,
            enabled: false,
            labelWidget: Text(
              group.key,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          for (final name in group.value)
            DropdownMenuEntry(
              value: name,
              label: name,
              leadingIcon: const SizedBox(width: 12),
            ),
        ],
      ],
    );

    Widget sameBox(String title, bool value, ValueChanged<bool>? onChanged) =>
        CheckboxListTile(
          value: value,
          dense: true,
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          title: Text(title),
          onChanged: onChanged == null
              ? null
              : (v) {
                  onChanged(v ?? true);
                  _syncVisitDetails();
                },
        );

    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 8),
      child: Text(text, style: Theme.of(context).textTheme.labelLarge),
    );

    void setOneIpg(bool one) {
      setState(() {
        _sameIpg = one;
        if (!one && _rightIpgCtrl.text.isEmpty) {
          _rightIpgCtrl.text = _leftIpgCtrl.text;
        }
      });
      _syncVisitDetails();
    }

    final narrow = MediaQuery.sizeOf(context).width < 600;
    Widget ipg(
      String label,
      TextEditingController model,
      TextEditingController position, {
      VoidCallback? remove,
    }) {
      final ipgField = menu(label, catalog.ipgs, controller: model);
      final positionField = _choiceField(
        controller: position,
        label: 'Position',
        options: _ipgPositions,
      );
      return Row(
        children: [
          if (narrow)
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [ipgField, const SizedBox(height: 12), positionField],
              ),
            )
          else ...[
            Expanded(flex: 3, child: ipgField),
            const SizedBox(width: 12),
            Expanded(flex: 2, child: positionField),
          ],
          if (remove != null)
            IconButton(
              icon: const Icon(Icons.remove_circle_outline),
              tooltip: 'Remove this IPG',
              onPressed: remove,
            ),
        ],
      );
    }

    final same = _rightModelName == null;
    return TitledSection(
      title: 'Devices',
      action: IconButton(
        icon: const Icon(Icons.edit_note),
        tooltip: 'Edit leads and IPGs',
        onPressed: () => _editDevices(catalog),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          heading('Leads'),
          menu(
            same ? 'Lead model' : 'Left lead model',
            catalog.manufacturers,
            value: _modelName,
            onSelected: (name) => setState(() {
              if (name == _modelName) return;
              _modelName = name;
              reset(
                same
                    ? [_leftInit, _rightInit, _leftRec, _rightRec]
                    : [_leftInit, _leftRec],
              );
            }),
          ),
          sameBox(
            'Same lead on both sides',
            same,
            (v) => setState(() {
              if (v && _rightModelName != _modelName) {
                reset([_rightInit, _rightRec]);
              }
              _rightModelName = v ? null : _modelName;
            }),
          ),
          if (!same)
            menu(
              'Right lead model',
              catalog.manufacturers,
              value: _rightModelName,
              onSelected: (name) => setState(() {
                if (name == _rightModelName) return;
                _rightModelName = name;
                reset([_rightInit, _rightRec]);
              }),
            ),
          const Divider(height: 24),
          heading('Implanted pulse generator (IPG)'),
          ipg(
            _sameIpg ? 'IPG model' : 'IPG for the left lead',
            _leftIpgCtrl,
            _leftIpgPositionCtrl,
          ),
          if (_sameIpg)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => setOneIpg(false),
                icon: const Icon(Icons.add),
                label: const Text('Add IPG'),
              ),
            )
          else ...[
            const SizedBox(height: 12),
            ipg(
              'IPG for the right lead',
              _rightIpgCtrl,
              _rightIpgPositionCtrl,
              remove: () => setOneIpg(true),
            ),
          ],
        ],
      ),
    );
  }

  /// A pick-only field offering [options]. A change after the first entry is
  /// written into every saved row.
  Widget _choiceField({
    required TextEditingController controller,
    required String label,
    required List<String> options,
    ValueChanged<String?>? onSelected,
  }) => DropdownMenu<String>(
    controller: controller,
    label: Text(label),
    expandedInsets: EdgeInsets.zero,
    requestFocusOnTap: false,
    onSelected: (v) {
      onSelected?.call(v);
      _syncVisitDetails();
    },
    dropdownMenuEntries: [
      for (final o in options) DropdownMenuEntry(value: o, label: o),
    ],
  );

  /// Both leads' models, the right falling back to the left when they match.
  _Leads _leads(ElectrodeCatalog catalog) => (
    left: _modelName == null ? null : catalog.models[_modelName],
    right: catalog.models[_rightModelName ?? _modelName],
  );

  /// A configuration's stimulation as values: "Left 130 Hz, 3.5 mA, 60 µs;
  /// Right 130 Hz, 4 mA, 60 µs". A side with nothing set reads "off".
  String _settingsOf(String blockId) {
    final r = _authoring.rows.firstWhere((r) => r.blockId == blockId);
    String side(String name, String freq, String amp, String pulseWidth) {
      if ([freq, amp, pulseWidth].every((v) => v.trim().isEmpty)) {
        return '$name off';
      }
      String part(String v, String unit, String Function(String) fmt) =>
          v.trim().isEmpty ? '' : '${fmt(v)} $unit';
      return '$name ${[part(freq, 'Hz', numCell), part(amp, 'mA', amplitudeCell), part(pulseWidth, 'µs', numCell)].where((p) => p.isNotEmpty).join(', ')}';
    }

    return '${side('Left', r.leftStimFreq, r.leftAmplitude, r.leftPulseWidth)}; '
        '${side('Right', r.rightStimFreq, r.rightAmplitude, r.rightPulseWidth)}';
  }

  /// The initial assessment, when it holds stimulation settings.
  SessionRow? get _arrival => _authoring.rows
      .where(
        (r) =>
            isInitialValue(r.isInitial) &&
            stimColumns.any((c) => (r.toMap()[c] ?? '').isNotEmpty),
      )
      .firstOrNull;

  /// Whether the final settings are still to be confirmed: there is a choice,
  /// and the rows changed since the last answer.
  bool get _finalOpen =>
      (testedCount(_authoring.rows) > 0 || _arrival != null) &&
      _finalConfirmed != _authoring.serialize();

  /// True once the final settings are confirmed, asking first while they are
  /// open; false when cancelled.
  Future<bool> _finalSettled() async => !_finalOpen || await _confirmFinal();

  /// Ask which settings the patient goes home on, under [note] when given, and
  /// write the answer into the file. False when cancelled.
  Future<bool> _confirmFinal({String? note}) async {
    final blocks = <String, SessionRow>{};
    for (final r in _authoring.rows) {
      if (!isInitialValue(r.isInitial)) blocks.putIfAbsent(r.blockId, () => r);
    }
    final arrival = _arrival;
    String details(SessionRow r) {
      final tokens = tokensOf(r)!;
      return [
        'Contacts: left ${lateralText(tokens, left: true)}, right '
            '${lateralText(tokens, left: false)}',
        if (r.programId.isNotEmpty) 'Program ${r.programId}',
        if (r.fromDevice.isNotEmpty) 'Read from the Percept export',
      ].join('\n');
    }

    const sameAsArrival = 'arrival';
    String? choice = finalBlockIn(_authoring.rows);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Which settings does the patient go home on?'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: RadioGroup<String>(
                groupValue: choice,
                onChanged: (v) => setState(() => choice = v),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (note != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(note),
                      ),
                    for (final MapEntry(key: id, value: r) in blocks.entries)
                      RadioListTile<String>(
                        value: id,
                        dense: true,
                        title: Text(_settingsOf(id)),
                        subtitle: Text(
                          '#$id${recordedTime(r.acqTime).isEmpty ? '' : ', ${recordedTime(r.acqTime)}'}'
                          '\n${details(r)}',
                        ),
                      ),
                    if (arrival != null)
                      RadioListTile<String>(
                        value: sameAsArrival,
                        dense: true,
                        title: const Text('Same as on arrival'),
                        subtitle: Text(
                          '${_settingsOf(arrival.blockId)}\n'
                          '${details(arrival)}',
                        ),
                      ),
                    const RadioListTile<String>(
                      value: '',
                      dense: true,
                      title: Text('Not recorded'),
                      subtitle: Text(
                        'The report then shows the last setting in the file, '
                        'and says so.',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: choice == null
                  ? null
                  : () => Navigator.pop(context, true),
              child: const Text('Confirm'),
            ),
          ],
        ),
      ),
    );
    final picked = choice;
    if (confirmed != true || picked == null || !mounted) return false;
    final before = _authoring.serialize();
    setState(() {
      if (picked == sameAsArrival) {
        _markArrivalFinal(arrival!);
      } else {
        _authoring.markFinalBlock(picked.isEmpty ? null : picked);
      }
      _finalConfirmed = _authoring.serialize();
    });
    if (_finalConfirmed != before) {
      _invalidateEntryCharts();
      autosave();
    }
    return true;
  }

  /// Mark the configuration with the same settings as [arrival], adding one
  /// with them and no ratings when none has them: the BIDS tables carry no
  /// mark on the initial assessment.
  void _markArrivalFinal(SessionRow arrival) {
    final cells = {for (final c in stimColumns) c: arrival.toMap()[c] ?? ''};
    final same = _authoring.rows.where((r) {
      final m = r.toMap();
      return !isInitialValue(r.isInitial) &&
          cells.entries.every((e) => m[e.key] == e.value);
    }).firstOrNull;
    final id =
        same?.blockId ??
        _authoring
            .addInsert(
              isInitial: false,
              stim: cells,
              programId: arrival.programId,
              leftElectrodeModel: arrival.leftElectrodeModel,
              rightElectrodeModel: arrival.rightElectrodeModel,
              pathology: arrival.pathology,
              target: arrival.target,
              leftIpgModel: arrival.leftIpgModel,
              rightIpgModel: arrival.rightIpgModel,
              leftIpgPosition: arrival.leftIpgPosition,
              rightIpgPosition: arrival.rightIpgPosition,
              fromDevice: arrival.fromDevice,
            )
            .first
            .blockId;
    _authoring.markFinalBlock(id);
  }

  Widget _programCard() {
    final items = _programs;
    final value = items.contains(_selectedProgram) ? _selectedProgram : null;
    return Row(
      children: [
        Expanded(
          child: DropdownMenu<String>(
            key: ValueKey(value),
            initialSelection: value,
            label: const Text('Active program (group)'),
            hintText: 'Not specified',
            expandedInsets: EdgeInsets.zero,
            requestFocusOnTap: false,
            dropdownMenuEntries: [
              for (final p in items) DropdownMenuEntry(value: p, label: p),
            ],
            onSelected: (p) => setState(() => _selectedProgram = p),
          ),
        ),
        IconButton(
          icon: const Icon(Icons.edit_note),
          tooltip: 'Edit programs',
          onPressed: _editPrograms,
        ),
      ],
    );
  }

  Future<void> _editPrograms() => _editList(
    'Programs',
    _programs,
    (l) {
      _prefs.programs = l;
      if (!l.contains(_selectedProgram)) _selectedProgram = null;
    },
    defaults: kDefaultPrograms,
    section: 'programs',
    addLabel: 'Add program',
  );

  /// Active cathode labels for [side] (from the encoded cathode string), which
  /// drive the amplitude-split rows.
  List<String> _cathodesFor(_SideInputs side, ElectrodeModel? model) {
    if (model == null) return const [];
    final cathode = encodeTokens(side.states, side.caseState, model).cathode;
    return cathode
        .split('_')
        .where((t) => t.isNotEmpty && t != 'case')
        .toList();
  }

  /// One side's parameters and amplitude split, with the lock that freezes
  /// them and the side's contacts.
  Widget _paramsCard(
    String title,
    _SideInputs side,
    ElectrodeModel? model,
    StimLimits limits,
    List<num>? defaults,
  ) {
    final locked = !side.enabled;
    final name = title.toLowerCase();
    return TitledSection(
      title: locked ? '$title (locked)' : title,
      action: IconButton(
        isSelected: locked,
        icon: const Icon(Icons.lock_open),
        selectedIcon: const Icon(Icons.lock),
        tooltip: locked ? 'Unlock the $name side' : 'Lock the $name side',
        onPressed: () => setState(() => side.enabled = locked),
      ),
      child: Opacity(
        opacity: locked ? 0.6 : 1,
        child: IgnorePointer(
          ignoring: locked,
          child: ExcludeFocus(
            excluding: locked,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                StimParamsForm(
                  limits: limits,
                  frequency: side.freq,
                  amplitude: side.amp,
                  pulseWidth: side.pulseWidth,
                  defaults: defaults,
                ),
                ListenableBuilder(
                  listenable: side.amp,
                  builder: (context, _) => AmplitudeSplit(
                    key: ValueKey(_editingBlock),
                    cathodes: _cathodesFor(side, model),
                    total: double.tryParse(side.amp.text.trim()) ?? 0,
                    decimals: limits.amplitudeDecimals,
                    initial: side.ampSplit,
                    onChanged: (pct) => side.ampSplit = pct,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Column 1: program + Left/Right param groups.
  Widget _paramsColumn(
    _Leads leads,
    StimLimits limits, {
    required _SideInputs left,
    required _SideInputs right,
  }) {
    final indication = _pathologyCtrl.text.trim();
    final defaults = limits.defaults[indication];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _programCard(),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text(
                'Parameters',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            IconButton(
              icon: const Icon(Icons.edit_note),
              tooltip: 'Edit stimulation defaults',
              onPressed: () => _editStimDefaults(limits),
            ),
          ],
        ),
        if (defaults != null)
          Align(
            alignment: Alignment.centerLeft,
            child: Tooltip(
              message: 'Fill both sides with the defaults for $indication.',
              child: TextButton.icon(
                onPressed: () {
                  for (final s in [left, right]) {
                    if (!s.enabled) continue;
                    s.freq.text = presetLabel(defaults[0]);
                    s.amp.text = presetLabel(defaults[1]);
                    s.pulseWidth.text = presetLabel(defaults[2]);
                  }
                },
                icon: const Icon(Icons.tune),
                label: const Text('Use stimulation defaults'),
              ),
            ),
          ),
        _paramsCard('Left', left, leads.left, limits, defaults),
        const SizedBox(height: 12),
        _paramsCard('Right', right, leads.right, limits, defaults),
      ],
    );
  }

  /// Edit and keep the starting settings of each DBS indication.
  Future<void> _editStimDefaults(StimLimits limits) async {
    final (_, bundled, presets) = await _contracts;
    if (!mounted) return;
    final result = await showStimDefaultsDialog(
      context,
      limits: limits,
      indications: _prefs.pathologies ?? presets.pathologies,
      defaults: bundled.defaults,
    );
    if (result == null) return;
    setState(() => _prefs.stimDefaults = result);
    await saveUserPrefs(_prefs);
  }

  /// Desktop validation box: green "valid" or a red-bordered "invalid".
  Widget _validationBox(_SideInputs side) {
    final ok = side.validationError.isEmpty;
    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: ok
          ? null
          : BoxDecoration(
              border: Border.all(color: DbsColors.invalid, width: 2),
              borderRadius: BorderRadius.circular(4),
            ),
      // An Icon, not a literal U+2713 in the string. A bare tick renders only
      // if the active font happens to carry that codepoint; on the platforms
      // this app targets it is often supplied by an OS fallback font, so it can
      // come out as an empty box. The icon font is bundled with the app.
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            ok ? Icons.check_circle_outline : Icons.error_outline,
            size: 14,
            color: ok
                ? Theme.of(context).colorScheme.primary
                : DbsColors.invalid,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              ok ? 'Contacts set' : 'Invalid: ${side.validationError}',
              style: TextStyle(
                color: ok
                    ? Theme.of(context).colorScheme.primary
                    : DbsColors.invalid,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// One electrode pane: the side's name, the canvas, dimmed and frozen while
  /// the side is locked, and the validation box.
  Widget _electrodePane(String title, _SideInputs side, ElectrodeModel? model) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(side.enabled ? title : '$title (locked)'),
        ),
        SizedBox(
          height: (MediaQuery.sizeOf(context).height * 0.55).clamp(
            320.0,
            900.0,
          ),
          child: model == null
              ? const Center(child: Text('Select an electrode model'))
              : Opacity(
                  opacity: side.enabled ? 1 : 0.3,
                  child: IgnorePointer(
                    ignoring: !side.enabled,
                    child: ElectrodeView(
                      key: ValueKey(_editingBlock),
                      model: model,
                      initialStates: side.states,
                      initialCaseState: side.caseState,
                      onChanged: (states, caseState) => setState(() {
                        side.states = states;
                        side.caseState = caseState;
                      }),
                      onValidation: (valid, error) => setState(
                        () => side.validationError = valid ? '' : error,
                      ),
                    ),
                  ),
                ),
        ),
        _validationBox(side),
      ],
    );
  }

  Widget _legend() {
    Widget swatch(Color base, Color border, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 16,
          height: 12,
          decoration: BoxDecoration(
            color: base,
            border: Border.all(color: border),
          ),
        ),
        const SizedBox(width: 6),
        Text(label),
      ],
    );
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 18,
      runSpacing: 4,
      children: [
        swatch(DbsColors.offBase, DbsColors.offBorder, 'Off'),
        swatch(DbsColors.anodicBase, DbsColors.anodicBorder, 'Anode (+)'),
        swatch(DbsColors.cathodicBase, DbsColors.cathodicBorder, 'Cathode (-)'),
      ],
    );
  }

  /// Column 2: the two electrode canvases side by side + legend.
  Widget _electrodesColumn(_Leads leads, _SideInputs left, _SideInputs right) {
    return TitledSection(
      title: 'Contacts',
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _electrodePane('Left', left, leads.left)),
              const SizedBox(width: 8),
              Expanded(child: _electrodePane('Right', right, leads.right)),
            ],
          ),
          const SizedBox(height: 8),
          _legend(),
        ],
      ),
    );
  }

  /// The Notes field: filling the height it is given, else three lines that
  /// grow with the text.
  Widget _notesField(TextEditingController notesCtrl) => LayoutBuilder(
    builder: (context, c) => TextField(
      controller: notesCtrl,
      minLines: c.hasBoundedHeight ? null : 3,
      maxLines: null,
      expands: c.hasBoundedHeight,
      textAlignVertical: TextAlignVertical.top,
      decoration: const InputDecoration(
        labelText: 'Notes',
        alignLabelWithHint: true,
      ),
    ),
  );

  Widget _setupStep(ElectrodeCatalog catalog) {
    final started = _started;
    final thisSession = TitledSection(
      title: 'This session',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 12),
          BidsNameFields(entries: _ids, subjectError: _subjectError),
          if (started) ...[
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                onPressed: _newSession,
                icon: const Icon(Icons.note_add_outlined),
                label: const Text('New session'),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(
                started ? Icons.check_circle_outline : Icons.info_outline,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  started
                      ? 'Session started for patient ${_ids.name.subject}, '
                            'session ${_ids.name.session}'
                            '${_ids.name.run == '01' ? '' : ', run ${_ids.name.run}'}'
                      : 'Enter or choose the patient ID and press New '
                            'session.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ],
      ),
    );
    final leading = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_patients.isNotEmpty) ...[
          DropdownMenu<String>(
            key: ValueKey('${_folder?.path}/$_browsed'),
            expandedInsets: EdgeInsets.zero,
            label: const Text('Patient'),
            initialSelection: _browsed ?? _kNewPatient,
            dropdownMenuEntries: [
              const DropdownMenuEntry(
                value: _kNewPatient,
                label: 'New patient',
              ),
              const DropdownMenuEntry(
                value: kAllPatients,
                label: 'All patients',
              ),
              for (final p in _patients) DropdownMenuEntry(value: p, label: p),
            ],
            onSelected: (p) {
              if (p == null) return;
              if (p == _kNewPatient) {
                setState(() {
                  _browsed = null;
                  if (_started) return;
                  _ids.subject.clear();
                  _clearVisitInputs();
                });
                return;
              }
              setState(() {
                _browsed = p;
                if (p != kAllPatients) _ids.subject.text = p;
              });
              if (p != kAllPatients) _prefillFromHistory(p);
            },
          ),
          const SizedBox(height: 24),
        ],
        thisSession,
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: DropdownMenu<String>(
                key: ValueKey(_folder?.name),
                expandedInsets: EdgeInsets.zero,
                label: const Text('BIDS folder'),
                initialSelection: _folder?.name,
                dropdownMenuEntries: [
                  for (final f in _prefs.bidsFolders ?? const <BidsFolder>[])
                    DropdownMenuEntry(value: f.name, label: f.name),
                ],
                onSelected: (name) {
                  setState(
                    () => _folder = _prefs.bidsFolders
                        ?.where((f) => f.name == name)
                        .firstOrNull,
                  );
                  _loadPatients();
                },
              ),
            ),
            IconButton(
              icon: const Icon(Icons.create_new_folder_outlined),
              tooltip: 'Add a BIDS folder',
              onPressed: () async {
                final added = await addBidsFolder(context, _prefs);
                if (added == null || !mounted) return;
                setState(() => _folder = added);
                _loadPatients();
              },
            ),
          ],
        ),
        if (_folder case final f?)
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 8),
            child: Text(f.path, style: Theme.of(context).textTheme.bodySmall),
          ),
        const Divider(height: 48),
        ImportExportPanel(
          catalog: catalog,
          folder: _folder?.path,
          patient: _browsed,
          prefs: _prefs,
          leading: leading,
        ),
      ],
    );
  }

  /// The patient's DBS indication and target, and the implanted devices.
  Widget _devicesStep(
    ElectrodeCatalog catalog,
    ScalePresets presets,
    StimLimits limits,
  ) {
    final pathologies = _prefs.pathologies ?? presets.pathologies;
    final targets = _prefs.targets ?? presets.targets;
    Widget gear(String tooltip, VoidCallback onPressed) => IconButton(
      icon: const Icon(Icons.edit_note),
      tooltip: tooltip,
      onPressed: onPressed,
    );
    final clinical = TitledSection(
      title: 'DBS indication and target',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_prefilledFor case final patient?)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'Filled from patient $patient'
                '${_prefilledVisit.isEmpty ? '' : ', visit of $_prefilledVisit'}. '
                'Check each value: a reimplantation changes the target, '
                'leads or IPG.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          Row(
            children: [
              Expanded(
                child: _choiceField(
                  controller: _pathologyCtrl,
                  label: 'DBS indication',
                  options: pathologies,
                  onSelected: (p) {
                    if (p == null) return;
                    setState(() {});
                    if (_selectedClinicalPreset == null &&
                        presets.buttons.contains(p)) {
                      _applyClinicalPreset(p, presets, limits);
                    }
                  },
                ),
              ),
              gear('Edit DBS indications', () => _editIndications(presets)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _choiceField(
                  controller: _targetCtrl,
                  label: 'Anatomical target',
                  options: targets,
                ),
              ),
              gear('Edit anatomical targets', () => _editTargets(presets)),
            ],
          ),
        ],
      ),
    );
    return _twoColumns(clinical, _modelCard(catalog));
  }

  /// [a] beside [b] on a wide window, [a] above [b] otherwise.
  Widget _twoColumns(Widget a, Widget b) => LayoutBuilder(
    builder: (context, c) => c.maxWidth < 900
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [a, const Divider(height: 48), b],
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: a),
              const SizedBox(width: 48),
              Expanded(child: b),
            ],
          ),
  );

  /// Load the session pathology's clinical scales and ratings.
  void _applyClinicalPreset(
    String preset,
    ScalePresets presets,
    StimLimits limits,
  ) {
    setState(() {
      _selectedClinicalPreset = preset;
      _addClinicalScales(preset, presets);
      _loadSessionPresetRows(preset, presets, limits);
    });
  }

  /// Add a group's clinical scales, skipping names already listed. Call
  /// inside setState.
  void _addClinicalScales(String group, ScalePresets presets) {
    final listed = {for (final s in _clinicalScales) s.name.text.trim()};
    for (final name in clinicalRows(presets, group)) {
      if (listed.add(name)) {
        _clinicalScales.add(_ClinicalScaleEdit()..name.text = name);
      }
    }
  }

  /// Load the scales of the pathology recorded in an opened file.
  Future<void> _loadPathologyScales() async {
    final pathology = _pathologyCtrl.text.trim();
    if (pathology.isEmpty || _selectedClinicalPreset != null) return;
    final (_, limits, raw) = await _contracts;
    final presets = mergeScalePresets(raw, _prefs);
    if (mounted && presets.buttons.contains(pathology)) {
      _applyClinicalPreset(pathology, presets, limits);
    }
  }

  /// A "+" menu with one submenu per pathology, the session's own first, in
  /// which a ticked scale is one currently listed; ticking adds it, unticking
  /// removes it. [onEmpty] adds a blank row.
  Widget _addScalesMenu({
    required ScalePresets presets,
    required String tooltip,
    required List<String> Function(String group) namesOf,
    required bool Function(String name) listed,
    required void Function(String group, String name, bool on) onToggle,
    VoidCallback? onEmpty,
  }) {
    final own = _selectedClinicalPreset;
    final groups = [
      if (own != null && presets.buttons.contains(own)) own,
      for (final g in presets.buttons)
        if (g != own) g,
    ];
    return MenuAnchor(
      builder: (context, controller, _) => IconButton(
        icon: const Icon(Icons.add),
        tooltip: tooltip,
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
      ),
      menuChildren: [
        for (final g in groups)
          SubmenuButton(
            menuChildren: [
              for (final name in namesOf(g))
                CheckboxMenuButton(
                  value: listed(name),
                  closeOnActivate: false,
                  onChanged: (on) =>
                      setState(() => onToggle(g, name, on ?? false)),
                  child: Text(name),
                ),
            ],
            child: Text('Scales for $g'),
          ),
        if (onEmpty != null) ...[
          const Divider(height: 8),
          MenuItemButton(
            onPressed: onEmpty,
            child: const Text('One empty scale'),
          ),
        ],
      ],
    );
  }

  /// Edit + persist the clinical scale presets via the desktop-style group
  /// editor (all disease groups → scale names). [presets] is the effective
  /// (defaults + overrides) set; the result replaces `UserPrefs.clinical` and
  /// is merged live via mergeScalePresets in build().
  Future<void> _editClinicalPresets(ScalePresets presets) async {
    final (_, _, raw) = await _contracts;
    if (!mounted) return;
    final edited = await showClinicalPresetsDialog(
      context,
      presets: presets.clinical,
      ranges: presets.clinicalRanges,
      defaults: raw,
      indications: _prefs.pathologies ?? presets.pathologies,
      initial: _selectedClinicalPreset,
    );
    if (edited == null) return;
    setState(() {
      _prefs.clinical = edited.groups;
      _prefs.clinicalRanges = edited.ranges;
    });
    await saveUserPrefs(_prefs);
    if (!mounted) return;
    _snack('Clinical scales saved.');
  }

  /// Edit and persist the symptom and side effect ratings per indication; the
  /// ratings already in this session take the new ranges and targets.
  Future<void> _editSessionPresets(ScalePresets presets) async {
    final (_, limits, raw) = await _contracts;
    if (!mounted) return;
    final edited = await showSessionPresetsDialog(
      context,
      presets: presets.session,
      defaults: raw,
      indications: _prefs.pathologies ?? presets.pathologies,
      initial: _selectedClinicalPreset,
    );
    if (edited == null) return;
    setState(() => _prefs.session = edited);
    await saveUserPrefs(_prefs);
    if (!mounted) return;
    final pathology = _selectedClinicalPreset;
    if (pathology != null) {
      setState(
        () => _loadSessionPresetRows(
          pathology,
          mergeScalePresets(raw, _prefs),
          limits,
          addMissing: false,
        ),
      );
    }
    _snack('Symptom and side effect ratings saved.');
  }

  Widget _clinicalScalesCard(ScalePresets presets, StimLimits limits) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Clinical scales',
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.edit_note),
              tooltip: 'Edit clinical scales',
              onPressed: () => _editClinicalPresets(presets),
            ),
            _addScalesMenu(
              presets: presets,
              tooltip: 'Add clinical scales',
              namesOf: (g) => clinicalRows(presets, g),
              listed: (name) =>
                  _clinicalScales.any((s) => s.name.text.trim() == name),
              onToggle: (_, name, on) {
                if (on) {
                  _clinicalScales.add(_ClinicalScaleEdit()..name.text = name);
                  return;
                }
                final gone = _clinicalScales
                    .where((s) => s.name.text.trim() == name)
                    .toList();
                _clinicalScales.removeWhere(gone.contains);
                _removedClinical.addAll(gone);
              },
              onEmpty: () =>
                  setState(() => _clinicalScales.add(_ClinicalScaleEdit())),
            ),
          ],
        ),
        for (final scale in _clinicalScales)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Row(
              children: [
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: scale.name,
                    decoration: const InputDecoration(
                      labelText: 'Scale name',
                      isDense: true,
                    ),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 12),
                    child: TextField(
                      controller: scale.score,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Score',
                        isDense: true,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.remove_circle_outline),
                  tooltip: 'Remove clinical scale',
                  onPressed: () => setState(() {
                    _clinicalScales.remove(scale);
                    _removedClinical.add(scale);
                  }),
                ),
              ],
            ),
          ),
        if (_clinicalScales.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text(
              'No scales. The insert writes one scale-less '
              'row (like the desktop).',
            ),
          ),
      ],
    );
  }

  Widget _initialStep(StimLimits limits, ScalePresets presets, _Leads leads) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _phaseHint(
          'How the patient is on arrival, before any change. '
          'Saved when you press Next.',
        ),
        _stepBody(
          _paramsColumn(leads, limits, left: _leftInit, right: _rightInit),
          _electrodesColumn(leads, _leftInit, _rightInit),
          _clinicalScalesCard(presets, limits),
          _notesField(_notesInitCtrl),
          observationsFirst: true,
          aboveNotes: TextField(
            controller: _medicationsCtrl,
            minLines: 3,
            maxLines: _medicationLines,
            decoration: const InputDecoration(
              labelText: 'Medications',
              alignLabelWithHint: true,
            ),
          ),
        ),
      ],
    );
  }

  Widget _phaseHint(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
  );

  /// Refresh the range, step and target of the ratings already listed from a
  /// group's rows, and add the others unless [addMissing] is false, so a
  /// rating removed from this session stays removed. Call inside setState.
  void _loadSessionPresetRows(
    String preset,
    ScalePresets presets,
    StimLimits limits, {
    bool addMissing = true,
  }) {
    final fallback = limits.sessionScale;
    final listed = {for (final s in _sessionScales) s.name.text.trim(): s};
    for (final row in sessionRows(presets, preset)) {
      final min = double.tryParse(row.min) ?? fallback.min;
      final max = double.tryParse(row.max) ?? fallback.max;
      if (listed[row.name] case final s?) {
        s.minCtrl.text = _fmtValue(min);
        s.maxCtrl.text = _fmtValue(max);
        s.mode = scaleModeFromString(row.mode);
        s.custom = double.tryParse(row.custom);
        s.step = double.tryParse(row.step);
        continue;
      }
      if (addMissing) _sessionScales.add(_sessionScaleFrom(row, limits));
    }
  }

  _SessionScaleEdit _sessionScaleFrom(SessionScaleRow row, StimLimits limits) =>
      _SessionScaleEdit(
        min: _SessionScaleEdit._number(row.min) ?? limits.sessionScale.min,
        max: _SessionScaleEdit._number(row.max) ?? limits.sessionScale.max,
        name: row.name,
        mode: scaleModeFromString(row.mode),
        custom: double.tryParse(row.custom),
        step: double.tryParse(row.step),
      );

  /// One rating row: name, a bar bounded by the scale's min/max, and the
  /// not-assessed switch, written as the contract's omitted literal.
  Widget _ratingRow(_SessionScaleEdit scale, StimLimits limits) {
    final bounds = scale.bounds(limits);
    final name = scale.name.text.trim();
    final label = Text(name.isEmpty ? '(unnamed scale)' : name);
    final slider = ScaleSlider(
      value: bounds.value,
      min: bounds.min,
      max: bounds.max,
      step: scale.step ?? 0.25,
      omitted: scale.omitted,
      quality: scale.mode == ScaleMode.ignore
          ? null
          : computeAggregateIndex(
              {
                name: {0: bounds.value},
              },
              const [0],
              parseScaleTargets([
                (
                  name: name,
                  min: bounds.min,
                  max: bounds.max,
                  mode: scale.mode,
                  custom: scale.custom,
                ),
              ]),
            )[0],
      onChanged: (v) => setState(() {
        scale.value = v;
        scale.omitted = false;
      }),
      onOmitToggle: () => setState(() => scale.omitted = !scale.omitted),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: MediaQuery.sizeOf(context).width < 600
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [label, slider],
            )
          : Row(
              children: [
                Expanded(flex: 2, child: label),
                Expanded(flex: 5, child: slider),
              ],
            ),
    );
  }

  Widget _ratingsCard(StimLimits limits, ScalePresets presets) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Symptom and side effect ratings',
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.edit_note),
              tooltip: 'Edit symptom and side effect ratings',
              onPressed: () => _editSessionPresets(presets),
            ),
            _addScalesMenu(
              presets: presets,
              tooltip: 'Add ratings',
              namesOf: (g) => [for (final r in sessionRows(presets, g)) r.name],
              listed: (name) =>
                  _sessionScales.any((s) => s.name.text.trim() == name),
              onToggle: (g, name, on) {
                if (on) {
                  _sessionScales.add(
                    _sessionScaleFrom(
                      sessionRows(presets, g).firstWhere((r) => r.name == name),
                      limits,
                    ),
                  );
                  return;
                }
                final gone = _sessionScales
                    .where((s) => s.name.text.trim() == name)
                    .toList();
                _sessionScales.removeWhere(gone.contains);
                _removedSession.addAll(gone);
              },
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_sessionScales.isEmpty)
          const Text(
            'No ratings yet. Choose the DBS indication in Indication '
            'and devices, or add ratings with +.',
          )
        else
          for (final scale in _sessionScales) _ratingRow(scale, limits),
      ],
    );
  }

  /// Review table of every inserted TSV row (one row per scale), so the user
  /// can check what has been recorded instead of only the transient snackbars.
  Widget _recordingStep(
    ElectrodeCatalog catalog,
    StimLimits limits,
    ScalePresets presets,
    _Leads leads,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _phaseHint('Test configurations and rate each one.'),
        _stepBody(
          _paramsColumn(leads, limits, left: _leftRec, right: _rightRec),
          _electrodesColumn(leads, _leftRec, _rightRec),
          _ratingsCard(limits, presets),
          _notesField(_notesRecCtrl),
        ),
        const Divider(height: 32),
        Row(
          children: [
            Expanded(
              child: Text(
                'Configurations tested (${testedCount(_authoring.rows)})',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            OutlinedButton.icon(
              onPressed: _editScaleTargets,
              icon: const Icon(Icons.adjust, size: 18),
              label: const Text('Scale targets'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: Column(
            children: [
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                initiallyExpanded: _prefs.entryChartsExpanded ?? false,
                onExpansionChanged: (open) {
                  _prefs.entryChartsExpanded = open;
                  saveUserPrefs(_prefs);
                },
                title: Text(
                  'Comparison charts',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                children: [
                  EntryChartsView(
                    data: _entryCharts(),
                    order: _prefs.entryPanelOrder,
                    onOrderChanged: (ids) {
                      setState(() => _prefs.entryPanelOrder = ids);
                      saveUserPrefs(_prefs);
                    },
                    visibleConfigs:
                        _prefs.entryVisibleConfigs ?? kDefaultVisibleConfigs,
                    onVisibleConfigsChanged: (n) {
                      setState(() => _prefs.entryVisibleConfigs = n);
                      saveUserPrefs(_prefs);
                    },
                    bestXs: _entryCharts().bestXs,
                    secondXs: _entryCharts().secondXs,
                  ),
                ],
              ),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                initiallyExpanded: _prefs.entryTableExpanded ?? true,
                onExpansionChanged: (open) {
                  _prefs.entryTableExpanded = open;
                  saveUserPrefs(_prefs);
                },
                title: Text(
                  'All configurations',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                childrenPadding: const EdgeInsets.only(bottom: 8),
                children: [
                  SessionEntriesTable(
                    rows: _authoring.rows,
                    onToggleStar: _toggleStar,
                    onEdit: _editBlock,
                    onDelete: _deleteBlock,
                    bestBlocks: _entryCharts().bestXs,
                    secondBlocks: _entryCharts().secondXs,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) async {
      if (!didPop) await leaveOnBack();
    },
    child: _page(context),
  );

  Widget _page(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Annotate programming session')),
      drawer: FutureBuilder<(ElectrodeCatalog, StimLimits, ScalePresets)>(
        future: _contracts,
        builder: (context, snapshot) => _drawer(snapshot.data),
      ),
      body: FutureBuilder<(ElectrodeCatalog, StimLimits, ScalePresets)>(
        future: _contracts,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Text(
                'Could not load schema contracts: '
                '${snapshot.error}',
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final (rawCatalog, rawLimits, rawPresets) = snapshot.data!;
          final catalog = rawCatalog.withDevices(_prefs.devices);
          final limits = rawLimits.withDefaults(_prefs.stimDefaults);
          final presets = mergeScalePresets(rawPresets, _prefs);
          final leads = _leads(catalog);
          // Only the active step builds its (heavy) content: keeps one
          // ElectrodeView / one Notes field per side in the tree at a time,
          // so state lives in _SessionScreenState, not in step widgets.
          Widget when(int step, Widget Function() builder) =>
              _currentStep == step ? builder() : const SizedBox.shrink();
          final contents = <Widget Function()>[
            () => _setupStep(catalog),
            () => _devicesStep(catalog, presets, limits),
            () => _initialStep(limits, presets, leads),
            () => _recordingStep(catalog, limits, presets, leads),
            () => _finishView(leads),
          ];
          final l = _ids.name;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_currentStep >= _assessmentStep)
                SessionStrip(
                  parts: [
                    _ids.subject.text.trim().isEmpty
                        ? 'Patient ID not entered'
                        : 'Patient ${l.subject}',
                    if (l.run != '01') 'Run ${l.run}',
                    for (final detail in [
                      _sessionDetails.pathology,
                      _sessionDetails.target,
                    ])
                      if (detail.isNotEmpty) detail,
                    if (_modelName case final left?)
                      'Lead $left'
                          '${_rightModelName == null ? '' : ' / $_rightModelName'}',
                    if (_sessionDetails.leftIpg.isNotEmpty)
                      _sessionDetails.rightIpg == _sessionDetails.leftIpg
                          ? 'IPG ${_sessionDetails.leftIpg}'
                          : 'IPG ${_sessionDetails.leftIpg} / '
                                '${_sessionDetails.rightIpg}',
                  ],
                  onTap: () => _goTo(0),
                ),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1200),
                    child: LayoutBuilder(
                      builder: (context, c) => Stepper(
                        controller: _stepScroll,
                        type: c.maxWidth >= 900
                            ? StepperType.horizontal
                            : StepperType.vertical,
                        contentPadding: MediaQuery.sizeOf(context).width < 600
                            ? const EdgeInsetsDirectional.only(
                                start: 16,
                                end: 16,
                                bottom: 24,
                              )
                            : null,
                        connectorThickness:
                            MediaQuery.sizeOf(context).width < 600 ? 0 : null,
                        currentStep: _currentStep,
                        onStepTapped: _goTo,
                        controlsBuilder: (context, details) =>
                            const SizedBox.shrink(),
                        steps: [
                          for (var i = 0; i < contents.length; i++)
                            Step(
                              title: Text(
                                _stepNames[i],
                                style: Theme.of(context).textTheme.labelLarge,
                              ),
                              isActive: _currentStep == i,
                              content: when(i, contents[i]),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_currentStep == _programmingStep) _saveBar(),
          StepControls(
            label: _stepNames[_currentStep],
            onBack: _currentStep > 0 ? () => _goTo(_currentStep - 1) : null,
            onNext: _currentStep < _finishStep
                ? () => _goTo(_currentStep + 1)
                : null,
            action: switch (_currentStep) {
              0 when !_started => (
                icon: Icons.note_add_outlined,
                text: 'New session',
                onPressed: () => _goTo(1),
              ),
              _finishStep => (
                icon: Icons.power_settings_new,
                text: 'Close',
                onPressed: _closeApp,
              ),
              _ => null,
            },
          ),
        ],
      ),
    );
  }

  /// Close the app after the usual question about the recovery copy. On the
  /// desktop the window's close handler asks it.
  Future<void> _closeApp() async {
    if (!await _finalSettled()) return;
    if (canWriteChosenFolder) {
      await windowManager.close();
      return;
    }
    if (await mayLeave(closingWindow: true)) await SystemNavigator.pop();
  }

  /// Save the configuration on screen, always in reach while programming.
  Widget _saveBar() => Material(
    color: Theme.of(context).colorScheme.surfaceContainer,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: ListenableBuilder(
        listenable: Listenable.merge([
          for (final s in [_leftRec, _rightRec]) ...[
            s.freq,
            s.amp,
            s.pulseWidth,
          ],
          _notesRecCtrl,
        ]),
        builder: (context, _) {
          final unsaved = _recSignature() != _savedSignature;
          if (MediaQuery.sizeOf(context).width >= 600) {
            return Row(
              children: [
                Expanded(child: _saveState(unsaved)),
                Flexible(flex: 3, child: _saveActions()),
              ],
            );
          }
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _saveState(unsaved),
              Row(
                children: [
                  IconButton(
                    isSelected: _starNext,
                    icon: const Icon(Icons.star_border),
                    selectedIcon: const Icon(Icons.star),
                    tooltip: 'Star this configuration',
                    onPressed: () => setState(() => _starNext = !_starNext),
                  ),
                  IconButton(
                    isSelected: _leavesOn,
                    icon: const Icon(Icons.home_outlined),
                    selectedIcon: const Icon(Icons.home),
                    tooltip: 'Final settings (patient goes home on this)',
                    onPressed: () => setState(() => _leavesOn = !_leavesOn),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: _saveButton()),
                ],
              ),
            ],
          );
        },
      ),
    ),
  );

  /// The left of the save bar: which configuration is being edited, and
  /// whether what is on screen is saved.
  Widget _saveState(bool unsaved) {
    final editing = _editingBlock;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final style = Theme.of(context).textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w700,
      color: dark ? const Color(0xFFFFC56B) : const Color(0xFF9A5B00),
    );
    final text = [
      if (editing != null) 'Editing configuration #$editing',
      if (unsaved) editing == null ? 'Not saved yet' : 'not saved',
    ].join(', ');
    if (text.isEmpty) return const SizedBox.shrink();
    return Row(
      children: [
        Icon(
          unsaved ? Icons.error_outline : Icons.edit_outlined,
          color: style?.color,
        ),
        const SizedBox(width: 8),
        Flexible(child: Text(text, style: style)),
        if (editing != null)
          TextButton(onPressed: _cancelEdit, child: const Text('Cancel edit')),
      ],
    );
  }

  Widget _saveActions() => Wrap(
    spacing: 12,
    runSpacing: 8,
    alignment: WrapAlignment.end,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Tooltip(
        message: "Clinician's impression; does not affect the ranking.",
        child: FilterChip(
          avatar: Icon(_starNext ? Icons.star : Icons.star_border),
          showCheckmark: false,
          label: const Text('Star this configuration'),
          selected: _starNext,
          onSelected: (v) => setState(() => _starNext = v),
        ),
      ),
      Tooltip(
        message: 'Confirmed on Finish.',
        child: FilterChip(
          label: const Text('Final settings (patient goes home on this)'),
          selected: _leavesOn,
          onSelected: (v) => setState(() => _leavesOn = v),
        ),
      ),
      _saveButton(),
    ],
  );

  Widget _saveButton() => FilledButton.icon(
    onPressed: () async {
      final (rawCatalog, rawLimits, _) = await _contracts;
      if (!mounted) return;
      _insertRecording(
        rawCatalog.withDevices(_prefs.devices),
        rawLimits.withDefaults(_prefs.stimDefaults),
      );
    },
    style: FilledButton.styleFrom(
      backgroundColor: DbsColors.green,
      foregroundColor: DbsColors.black,
      minimumSize: const Size(0, 52),
      textStyle: Theme.of(context).textTheme.titleMedium,
    ),
    icon: Icon(_editingBlock == null ? Icons.add : Icons.save_outlined),
    label: Text(_editingBlock == null ? 'Save configuration' : 'Save changes'),
  );
}

/// "1 configuration tested", "3 configurations tested".
String _configurations(int n) => '$n configuration${n == 1 ? '' : 's'} tested';

/// The left and right leads' models; either is null when none is selected.
typedef _Leads = ({ElectrodeModel? left, ElectrodeModel? right});
