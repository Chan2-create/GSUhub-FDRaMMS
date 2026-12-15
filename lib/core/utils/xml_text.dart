/// [text] as the content of an XML element or attribute, for the Office
/// files the console writes (.xlsx, .docx): the markup characters escaped,
/// and the characters XML 1.0 does not allow dropped rather than breaking
/// the file.
String xmlText(String text) => text
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\uFFFE\uFFFF]'), '');
