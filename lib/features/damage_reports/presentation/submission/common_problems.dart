/// The problems GSU hears of most, to tap instead of typing (2026-12-16),
/// so a report's title says what is broken. All but the light are keywords
/// GSU's classification already sorts by, so a tap also helps it reach the
/// right trade.
const List<String> commonProblems = [
  'Light not working',
  'Power outage',
  'Faulty outlet',
  'Leaking pipe',
  'Clogged drain',
  'Aircon not cooling',
  'Broken chair',
  'Broken door',
  'Damaged ceiling',
];

/// Whether [title] says something: letters enough for a word, with a
/// vowel, and not one letter held down. "Hh" and "Gf" do not (2026-12-16).
bool saysTheProblem(String title) {
  final letters = title.toLowerCase().replaceAll(
    RegExp(r'[^\p{L}]', unicode: true),
    '',
  );
  return letters.length >= 4 &&
      RegExp('[aeiouyáéíóúñ]').hasMatch(letters) &&
      letters.split('').toSet().length > 1;
}
