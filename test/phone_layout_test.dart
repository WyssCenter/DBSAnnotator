/// The session's five steps on a phone: nothing overflows, the notice and the
/// bottom bar show in full, every text field has room for a value, and each
/// rating bar gets the width of the screen.
library;

import 'package:dbs_annotator/app_info.dart' show kNoticeShort;
import 'package:dbs_annotator/core/electrode/electrode_model.dart';
import 'package:dbs_annotator/core/session/authoring.dart';
import 'package:dbs_annotator/core/session/scale_presets.dart';
import 'package:dbs_annotator/ui/scale_slider.dart';
import 'package:dbs_annotator/ui/session_screen.dart';
import 'package:dbs_annotator/ui/stim_params_form.dart';
import 'package:dbs_annotator/ui/wizard_parts.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'screen_test_helpers.dart';

void _expectFits(WidgetTester tester, Size size, String what) {
  expect(tester.takeException(), isNull, reason: '$what: overflow');
  final notice = find.text(kNoticeShort);
  expect(
    tester.renderObject<RenderParagraph>(notice).didExceedMaxLines,
    isFalse,
    reason: '$what: notice cut',
  );
  final rect = tester.getRect(notice);
  expect(
    (Offset.zero & size).contains(rect.topLeft) &&
        rect.right <= size.width &&
        rect.bottom <= size.height,
    isTrue,
    reason: '$what: notice off screen ($rect)',
  );
  for (final p in tester.renderObjectList<RenderParagraph>(
    find.descendant(
      of: find.byType(StepControls),
      matching: find.byType(RichText),
    ),
  )) {
    expect(
      p.didExceedMaxLines,
      isFalse,
      reason: '$what: cut "${p.text.toPlainText()}"',
    );
  }
  for (final field in find.byType(TextField).evaluate()) {
    expect(
      (field.renderObject! as RenderBox).size.width,
      greaterThanOrEqualTo(48),
      reason: '$what: a text field too narrow',
    );
  }
}

Future<void> _next(WidgetTester tester) async {
  await tester.tap(find.text('Next'));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadTestFont);

  for (final size in const [Size(360, 640), Size(412, 915)]) {
    final label = '${size.width.toInt()}x${size.height.toInt()}';
    testWidgets('every step fits a phone at $label', (tester) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: testTheme(),
          home: SessionScreen(
            catalog: ElectrodeCatalog.fromJson(
              jsonAt('schema/electrode_models.json'),
            ),
            limits: StimLimits.fromJson(jsonAt('schema/limits.json')),
            scalePresets: ScalePresets.fromJson(
              jsonAt('schema/scale_presets.json'),
            ),
            authoring: SessionAuthoring(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      _expectFits(tester, size, '$label, Session');

      await _next(tester);
      final indication = find.widgetWithText(
        DropdownMenu<String>,
        'DBS indication',
      );
      await tester.ensureVisible(indication);
      await tester.pumpAndSettle();
      await tester.tap(indication);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Obsessive-compulsive disorder').last);
      await tester.pumpAndSettle();
      _expectFits(tester, size, '$label, Indication and devices');

      await _next(tester);
      _expectFits(tester, size, '$label, Initial assessment');

      await _next(tester);
      _expectFits(tester, size, '$label, Programming');
      final sliders = find.byType(ScaleSlider);
      expect(sliders, findsWidgets);
      for (final slider in sliders.evaluate()) {
        expect(
          (slider.renderObject! as RenderBox).size.width,
          greaterThanOrEqualTo(280),
        );
      }

      await tester.tap(find.text('Save configuration'));
      await tester.pumpAndSettle();
      _expectFits(tester, size, '$label, Programming, saved');
      final edit = find.widgetWithText(TextButton, 'Edit');
      await tester.ensureVisible(edit);
      await tester.pumpAndSettle();
      await tester.tap(edit);
      await tester.pumpAndSettle();
      _expectFits(tester, size, '$label, Programming, editing');

      await _next(tester);
      _expectFits(tester, size, '$label, Finish');
    });
  }
}
