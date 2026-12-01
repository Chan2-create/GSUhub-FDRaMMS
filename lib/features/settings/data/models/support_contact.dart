import '../../../../core/data/data_record.dart';

/// Who to ask for help with GSUhub (2026-12-02; `app_config` id
/// `support_contact`): set by an administrator in Settings, shown in the
/// console's footer and on both Help pages. Empty until GSU gives the
/// details; nothing is made up.
class SupportContact {
  const SupportContact({this.office = '', this.phone = '', this.email = ''});

  factory SupportContact.fromRecord(DataRecord record) {
    final data = record.fields;
    String read(String key) => (data[key] as String?)?.trim() ?? '';
    return SupportContact(
      office: read('office'),
      phone: read('phone'),
      email: read('email'),
    );
  }

  static const SupportContact empty = SupportContact();

  static const int maxLength = 120;

  final String office;
  final String phone;
  final String email;

  bool get isEmpty => office.isEmpty && phone.isEmpty && email.isEmpty;

  /// The details given, in one line: "GSU Office · 0912 · gsu@x.edu".
  String get summary =>
      [office, phone, email].where((part) => part.isNotEmpty).join(' · ');

  Map<String, dynamic> toFields() => {
    'office': office,
    'phone': phone,
    'email': email,
  };

  /// What is wrong with a detail typed as [text], or null. [isEmail]
  /// also asks for an @.
  static String? problemWith(String text, {bool isEmail = false}) {
    final value = text.trim();
    if (value.length > maxLength) return 'At most $maxLength characters.';
    if (isEmail && value.isNotEmpty && !value.contains('@')) {
      return 'An email address needs an @.';
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is SupportContact &&
      other.office == office &&
      other.phone == phone &&
      other.email == email;

  @override
  int get hashCode => Object.hash(office, phone, email);
}
