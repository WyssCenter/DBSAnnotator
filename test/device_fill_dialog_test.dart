import 'dart:convert';
import 'dart:io';

import 'package:dbs_annotator/core/bids.dart';
import 'package:dbs_annotator/core/prefs/user_prefs.dart';
import 'package:dbs_annotator/percept/therapy.dart';
import 'package:dbs_annotator/core/session/session_file.dart';
import 'package:dbs_annotator/core/session/session_row.dart';
import 'package:dbs_annotator/ui/device_fill_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'percept_fixture.dart';
import 'screen_test_helpers.dart';

final _t0 = DateTime.utc(2026, 2, 3, 9);

DateTime _at(int seconds) => _t0.add(Duration(seconds: seconds));

PerceptTimeline _visit() {
  final side = snapshotSide(electrodes: monopolar([('SenSight_00', null)]));
  return perceptTimeline(
    perceptJson(
      start: _at(0),
      end: _at(700),
      segments: [
        segment(
          _at(60),
          [(0, 1.0, 4.0), (200, 2.0, 4.0), (400, 3.0, 4.0)],
          endSeconds: 600,
          left: side,
          right: side,
        ),
      ],
    ),
  );
}

List<SessionRow> _rows() => [
  for (final (id, seconds) in [(0, 150), (1, 300)])
    ...buildInsertRows(
      blockId: id,
      appendId: 1,
      leftAmplitude: '1.5',
      leftElectrodeModel: 'Medtronic SenSight B33005',
      at: _at(seconds),
    ),
];

Widget _host(
  List<SessionRow> rows,
  List<PerceptFile> exports,
  void Function(DeviceFillChoice?) done,
) => MaterialApp(
  home: Builder(
    builder: (context) => TextButton(
      onPressed: () async => done(
        await showDeviceFillDialog(context, rows: rows, exports: exports),
      ),
      child: const Text('open'),
    ),
  ),
);

void main() {
  testWidgets('the preview lists the changes and returns what was kept', (
    tester,
  ) async {
    DeviceFillChoice? choice;
    await tester.pumpWidget(
      _host(_rows(), [
        (file: 'export.json', timeline: _visit(), error: null),
        (file: 'broken.json', timeline: null, error: 'bad JSON'),
      ], (c) => choice = c),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Read from export.json'), findsOneWidget);
    expect(find.text('Could not read broken.json: bad JSON'), findsOneWidget);
    expect(find.text('#0 at 09:02:30'), findsOneWidget);
    expect(find.textContaining('Left amplitude (mA): 1.5 → 1'), findsOneWidget);
    expect(find.textContaining('Left amplitude (mA): 1.5 → 2'), findsOneWidget);
    expect(
      find.textContaining('the device held that were not saved'),
      findsOneWidget,
    );

    await tester.tap(find.text('#0 at 09:02:30'));
    await tester.pump();
    await tester.tap(find.text('Fill'));
    await tester.pumpAndSettle();

    final accepted = choice!;
    expect(accepted.keep, {'0'});
    expect(accepted.add, isFalse, reason: 'unrated settings are opt-in');
    expect(accepted.plan.fills.map((f) => f.blockId), ['0', '1']);
  });

  testWidgets('a refused export cannot be filled', (tester) async {
    await tester.pumpWidget(
      _host(
        buildInsertRows(
          blockId: 0,
          appendId: 1,
          leftElectrodeModel: 'Medtronic 3389',
          at: _at(150),
        ),
        [(file: 'export.json', timeline: _visit(), error: null)],
        (_) {},
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.textContaining('B33005 lead on the left side'), findsOneWidget);
    final fill = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Fill'),
    );
    expect(fill.onPressed, isNull);
  });

  testWidgets('a fill that adds a setting asks for the final settings again', (
    tester,
  ) async {
    final dirs = useTempDirs();
    final dataset = Directory.systemTemp.createTempSync('dbs_fill_ds');
    final prefs = Directory.systemTemp.createTempSync('dbs_fill_prefs');
    File('${prefs.path}/dbs_user_prefs.json').writeAsStringSync(
      jsonEncode({
        'bids_folders': [
          {'name': 'Cohort', 'path': dataset.path},
        ],
      }),
    );
    debugPrefsDir = prefs;
    addTearDown(() {
      debugPrefsDir = null;
      removeQuietly(prefs);
      removeQuietly(dataset);
    });
    useFakePicker();
    await pumpScreen(tester, sessionScreen());
    await awaitRecoveryCheck(tester);
    await pumpUntilFound(tester, find.text(dataset.path));
    await tester.enterText(find.widgetWithText(TextField, 'Patient ID'), '01');
    await tapNew(tester);
    await pumpUntilFound(tester, find.textContaining('New session in Cohort.'));
    await tester.pumpAndSettle();
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Save configuration'));
    await tester.pumpAndSettle();

    final now = DateTime.now();
    final ieeg = Directory(
      '${dataset.path}/sub-01/ses-${BidsName.sessionStamp(now)}/ieeg',
    )..createSync(recursive: true);
    final contacts = monopolar([('SenSight_00', null)]);
    final side = snapshotSide(electrodes: contacts);
    File('${ieeg.path}/export.json').writeAsStringSync(
      jsonEncode(
        perceptJson(
          start: now.subtract(const Duration(minutes: 30)),
          end: now.add(const Duration(minutes: 30)),
          initial: [
            sensingGroup(
              'B',
              left: sensingSide(electrodes: contacts),
              right: sensingSide(electrodes: contacts),
            ),
          ],
          segments: [
            segment(
              now.subtract(const Duration(minutes: 20)),
              [(0, 1.0, 1.0)],
              endSeconds: 2400,
              left: side,
              right: side,
            ),
          ],
        ),
      ),
    );

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fill from Percept export'));
    await pumpUntilFound(tester, find.widgetWithText(FilledButton, 'Fill'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.textContaining('the device held that were not saved'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Fill'));
    await pumpUntilFound(
      tester,
      find.text('Which settings does the patient go home on?'),
    );
    await tester.pumpAndSettle();
    expect(
      find.text(
        'The Percept fill changed the saved settings. Confirm the final '
        'settings again before the report.',
      ),
      findsOneWidget,
    );
    expect(find.text('Same as on arrival'), findsOneWidget);
    expect(find.textContaining('Read from the Percept export'), findsWidgets);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await settleUntil(tester, dirs.working, () => true);
    await drainDatasetQueue(tester);
  });
}
