import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ptglobal_app/core/config/env.dart';
import 'package:ptglobal_app/dev/dev_config.dart';

void main() {
  group('DevConfig.normalize', () {
    test('ngrok host only -> https + /api/v1', () {
      expect(
        DevConfig.normalize('abcd-12-34.ngrok-free.app'),
        'https://abcd-12-34.ngrok-free.app/api/v1',
      );
    });
    test('trailing slash and /api are fixed', () {
      expect(
        DevConfig.normalize(' https://x.ngrok-free.app/ '),
        'https://x.ngrok-free.app/api/v1',
      );
      expect(
        DevConfig.normalize('https://x.ngrok-free.app/api'),
        'https://x.ngrok-free.app/api/v1',
      );
    });
    test('LAN ip with port -> http', () {
      expect(
        DevConfig.normalize('192.168.0.5:8000'),
        'http://192.168.0.5:8000/api/v1',
      );
      expect(
        DevConfig.normalize('localhost:8000'),
        'http://localhost:8000/api/v1',
      );
    });
    test('full url is kept', () {
      expect(
        DevConfig.normalize('https://www.ptglobaledu.com/api/v1'),
        'https://www.ptglobaledu.com/api/v1',
      );
    });
    test('empty / garbage is rejected', () {
      expect(() => DevConfig.normalize('  '), throwsFormatException);
      expect(() => DevConfig.normalize('http://'), throwsFormatException);
    });
  });

  test('Env override wins over the build default and can be cleared', () {
    final build = Env.buildApiBase;
    Env.setApiOverride('https://x.ngrok-free.app/api/v1');
    expect(Env.apiBase, 'https://x.ngrok-free.app/api/v1');
    expect(
      Env.media('http://127.0.0.1:8001/storage/a.jpg'),
      'https://x.ngrok-free.app/storage/a.jpg',
    );
    Env.setApiOverride(null);
    expect(Env.apiBase, build);
  });

  test('an override saved by an older build default is dropped', () async {
    SharedPreferences.setMockInitialValues({
      'dev.api_base_url': 'http://127.0.0.1:8000/api/v1',
    });
    final old = await SharedPreferences.getInstance();
    DevConfig.applySaved(old);
    expect(Env.apiOverride, isNull);
    expect(old.getString('dev.api_base_url'), isNull);

    await DevConfig.save(old, 'https://x.ngrok-free.app/api/v1');
    DevConfig.applySaved(old);
    expect(Env.apiOverride, 'https://x.ngrok-free.app/api/v1');
    Env.setApiOverride(null);
  });

  test('default server is beta', () {
    expect(Env.buildApiBase, 'https://beta.ptglobaledu.com/api/v1');
  });
}
