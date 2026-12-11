import 'segment.dart';

/// The line that stands for a section split in [plainText].
const sectionSplit = '* * *';

/// One side of [rows] as running text, for copying elsewhere.
///
/// Rows with text next to each other are one paragraph, joined with a space. A
/// blank row between them starts a new paragraph on a new line, and two or more
/// blank rows a new section, marked with a [sectionSplit] line. Blank rows at
/// the start and end are left out.
String plainText(Iterable<Segment> rows, Side side) {
  final out = StringBuffer();
  var blanks = 0;
  for (final row in rows) {
    final text = row.text(side).trim();
    if (text.isEmpty) {
      blanks++;
      continue;
    }
    if (out.isNotEmpty) {
      out.write(switch (blanks) {
        0 => ' ',
        1 => '\n',
        _ => '\n$sectionSplit\n',
      });
    }
    out.write(text);
    blanks = 0;
  }
  return out.toString();
}
