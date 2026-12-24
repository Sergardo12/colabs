import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('lib dart files no contienen secuencias corruptas', () {
    final libDir = Directory('lib');
    final dartFiles = libDir
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'))
        .toList()
      ..sort((a, b) => a.path.compareTo(b.path));

    final corruptPattern = RegExp(
      '\u00C3[^\u0000-\u007F]'
      '|\u00C2[^\u0000-\u007F]'
      '|\u00C7'
      '|\u01ED'
      '|\u00E2\u20AC'
      '|\u00E2\u0153'
      '|\uFEFF'
      '|\uFFFD',
    );

    final findings = <String>[];

    for (final file in dartFiles) {
      final String content;
      try {
        content = utf8.decode(file.readAsBytesSync(), allowMalformed: false);
      } on FormatException {
        findings.add('${file.path}: UTF-8 inválido');
        continue;
      }

      final lines = const LineSplitter().convert(content);
      for (var index = 0; index < lines.length; index++) {
        final line = lines[index];
        if (corruptPattern.hasMatch(line)) {
          final matches = corruptPattern
              .allMatches(line)
              .map((match) => match.group(0)!)
              .toSet()
              .join(' ');
          findings.add('${file.path}:${index + 1}: $matches');
        }
      }
    }

    expect(findings, isEmpty, reason: findings.join('\n'));
  });
}
