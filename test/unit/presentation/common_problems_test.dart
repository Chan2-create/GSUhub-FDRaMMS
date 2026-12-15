import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/features/damage_reports/presentation/submission/common_problems.dart';

/// The report form's common problems, and what counts as a title
/// (2026-12-16).
void main() {
  test('a title says what is broken', () {
    for (final title in [
      ...commonProblems,
      'Leak',
      'Sira ang gripo',
      'TV no signal',
      'WiFi down',
      'Ñandú',
    ]) {
      expect(saysTheProblem(title), isTrue, reason: title);
    }
    for (final title in ['Hh', 'Gf', 'Fg', '', '   ', '204', 'aaaa', 'hjkl']) {
      expect(saysTheProblem(title), isFalse, reason: title);
    }
  });

  test('every common problem but the light is a keyword GSU sorts by', () {
    // The keywords the database starts with (Table 3.3).
    final seed = File('supabase/seed.sql').readAsStringSync();
    final json = RegExp(r"'classification_rules', '(\{.*?\})'::jsonb")
        .firstMatch(seed)!
        .group(1)!;
    final rules = jsonDecode(json) as Map<String, dynamic>;
    final keywords = {
      for (final list
          in (rules['keywordsByCategory'] as Map<String, dynamic>).values)
        ...(list as List).cast<String>(),
    };
    expect(
      [
        for (final problem in commonProblems)
          if (!keywords.contains(problem.toLowerCase())) problem,
      ],
      ['Light not working'],
    );
  });
}
