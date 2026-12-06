import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/services/storage/phone_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The phones remember small choices, such as the theme, on the device
/// (2026-12-07); before, they were forgotten when the app closed.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('a choice is read back at once', () async {
    final storage = (await PhoneStorage.open())!;

    storage.write('mobile_theme.choice', 'light');

    expect(storage.read('mobile_theme.choice'), 'light');
  });

  test('and is still there when the app opens again', () async {
    (await PhoneStorage.open())!.write('mobile_theme.choice', 'dark');
    await pumpEventQueue();

    final saved = await SharedPreferences.getInstance();
    await saved.reload();

    expect(saved.getString('mobile_theme.choice'), 'dark');
    expect((await PhoneStorage.open())!.read('mobile_theme.choice'), 'dark');
  });

  test('nothing saved reads as nothing', () async {
    expect((await PhoneStorage.open())!.read('mobile_theme.choice'), isNull);
  });

  test('a value of another kind reads as nothing, not an error', () async {
    SharedPreferences.setMockInitialValues({'mobile_theme.choice': 3});

    expect((await PhoneStorage.open())!.read('mobile_theme.choice'), isNull);
  });
}
