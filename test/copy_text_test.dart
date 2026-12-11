import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ford/src/folders/folder_tree.dart';
import 'package:ford/src/model/chapter.dart';
import 'package:ford/src/model/chapter_format.dart';
import 'package:ford/src/model/plain_text.dart';
import 'package:ford/src/model/segment.dart';
import 'package:ford/src/ui/search_screen.dart';
import 'package:ford/src/settings/app_settings.dart';
import 'package:ford/src/ui/chapter_screen.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

var _nextId = 0;

/// A row with [source] and a target made from it; null makes a blank row.
Segment _row(String? source) => Segment(
  id: 'r${_nextId++}',
  source: source ?? '',
  target: source == null ? '' : source.toUpperCase(),
);

void main() {
  group('plainText', () {
    test('rows next to each other are one paragraph', () {
      final rows = [_row('One.'), _row('Two.'), _row('Three.')];
      expect(plainText(rows, Side.source), 'One. Two. Three.');
      expect(plainText(rows, Side.target), 'ONE. TWO. THREE.');
    });

    test('one blank row starts a new paragraph', () {
      final rows = [_row('One.'), _row('Two.'), _row(null), _row('Three.')];
      expect(plainText(rows, Side.source), 'One. Two.\nThree.');
    });

    test('two or more blank rows split sections', () {
      expect(
        plainText([
          _row('One.'),
          _row(null),
          _row(null),
          _row('Two.'),
        ], .source),
        'One.\n* * *\nTwo.',
      );
      expect(
        plainText([
          _row('One.'),
          _row(null),
          _row(null),
          _row(null),
          _row('Two.'),
          _row(null),
          _row('Three.'),
        ], .source),
        'One.\n* * *\nTwo.\nThree.',
      );
    });

    test('blank rows at the ends are left out', () {
      final rows = [_row(null), _row(null), _row('One.'), _row(null)];
      expect(plainText(rows, Side.source), 'One.');
      expect(plainText([_row(null)], Side.source), '');
      expect(plainText([], Side.source), '');
    });

    test('only the chosen side counts as blank', () {
      final rows = [
        Segment(id: 'a', source: 'One.', target: 'Egy.'),
        Segment(id: 'b', source: 'Two.'),
        Segment(id: 'c', source: 'Three.', target: 'Három.'),
      ];
      expect(plainText(rows, Side.source), 'One. Two. Three.');
      expect(plainText(rows, Side.target), 'Egy.\nHárom.');
    });

    test('spaces around the text are trimmed, and whitespace is blank', () {
      final rows = [
        Segment(id: 'a', source: ' One. '),
        Segment(id: 'b', source: '   '),
        Segment(id: 'c', source: 'Two.  '),
      ];
      expect(plainText(rows, Side.source), 'One.\nTwo.');
    });
  });

  group('copying from the selection bar', () {
    late Directory dir;
    late AppSettings settings;
    String? clipboard;

    setUp(() async {
      dir = Directory.systemTemp.createTempSync('ford_copy_');
      SharedPreferences.setMockInitialValues({});
      settings = await AppSettings.load();
      clipboard = null;
    });
    tearDown(() => dir.deleteSync(recursive: true));

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 8; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    testWidgets('copies one side of the selected rows', (tester) async {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            clipboard = (call.arguments as Map)['text'] as String;
          }
          return null;
        },
      );
      final file = File(p.join(dir.path, '01.txt'))
        ..writeAsStringSync(
          ChapterFormat.serialize(
            Chapter([
              Segment(id: 't', source: 'Title', target: 'Cím'),
              Segment(id: 'a', source: 'One.', target: 'Egy.'),
              Segment(id: 'b', source: 'Two.', target: 'Kettő.'),
              Segment(id: 'c'),
              Segment(id: 'd', source: 'Three.', target: 'Három.'),
            ]),
          ),
        );
      await tester.pumpWidget(
        MaterialApp(
          home: ChapterScreen(
            search: SearchSession(),
            entry: ChapterEntry(file: file, title: 'Title'),
            rootPath: dir.path,
            settings: settings,
          ),
        ),
      );
      await settle(tester);

      await tester.longPress(find.text('One.'));
      await settle(tester);
      await tester.tap(find.text('Select rows'));
      await settle(tester);
      // While selecting, a long press selects up to the row.
      await tester.longPress(find.text('Three.'), warnIfMissed: false);
      await settle(tester);
      expect(find.text('4 selected'), findsOneWidget);

      await tester.tap(find.byTooltip('Copy text'));
      await settle(tester);
      await tester.tap(find.text('Copy translation'));
      await settle(tester);

      expect(clipboard, 'Egy. Kettő.\nHárom.');
      expect(find.text('Copied the translation of 4 rows'), findsOneWidget);
      // The rows stay selected, to copy the other side too.
      expect(find.text('4 selected'), findsOneWidget);
    });
  });
}
