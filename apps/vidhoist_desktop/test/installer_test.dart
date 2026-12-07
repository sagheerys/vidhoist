import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vidhoist_desktop/data/firewall_data.dart';
import 'package:vidhoist_desktop/identity.dart';
import 'package:vidhoist_desktop/platform/engine_pins.dart';

/// The installer script and the app must agree on the names Windows knows
/// the app by; a mismatch shows up only on a user's computer, as an
/// "unknown app" in the media flyout, notifications that never appear, or
/// data the uninstaller cannot find.
void main() {
  final iss = File('windows/installer/vidhoist.iss').readAsStringSync();
  final runner = File('windows/runner/main.cpp').readAsStringSync();
  String? define(String name) =>
      RegExp('#define $name "([^"]*)"').firstMatch(iss)?.group(1);
  String? directive(String name) =>
      RegExp('^$name=(.*)\$', multiLine: true).firstMatch(iss)?.group(1);

  test('**the guard**: the Start menu shortcut carries the identity the '
      'app gives itself', () {
    final name = define('AppName');
    expect(name, DesktopIdentity.displayName);
    // local_notifier looks for this shortcut, by this name, in the user's
    // Programs folder, and adopts it when its identity matches.
    expect(
      iss,
      contains(
        r'Name: "{userprograms}\{#AppName}"; Filename: "{app}\{#AppExe}"; '
        'AppUserModelID: "{#AppName}"',
      ),
    );
    expect(
      runner,
      contains('SetCurrentProcessExplicitAppUserModelID(L"$name")'),
    );
  });

  test('the identity is set before the first window appears', () {
    expect(
      runner.indexOf('SetCurrentProcessExplicitAppUserModelID'),
      lessThan(runner.indexOf('window.Create(')),
    );
  });

  test('the uninstaller sees the running app by the mutex the runner '
      'creates', () {
    final mutex = define('RunningMutex');
    expect(mutex, isNotEmpty);
    expect(runner, contains('CreateMutexW(nullptr, FALSE, L"$mutex")'));
  });

  test('Windows knows the installed app by an id fixed for good', () {
    expect(define('AppIdGuid'), 'E0FBCB9C-889B-404E-AB5A-156466DC8CE4');
    expect(directive('AppId'), '{{{#AppIdGuid}}');
  });

  test('installs for the current user, with no administrator', () {
    expect(directive('PrivilegesRequired'), 'lowest');
    expect(directive('DefaultDirName'), r'{autopf}\{#AppName}');
  });

  test('the file carries the app name and version; the phone keeps to '
      'its APK by the extension (release_names_test)', () {
    final name = directive('OutputBaseFilename')!;
    expect(name, 'Vidhoist-{#AppVersion}-windows-x64-setup');
    expect(name.toLowerCase(), isNot(endsWith('.apk')));
  });

  test('vidhoist:// links open the app with the link as its argument', () {
    expect(define('Scheme'), 'vidhoist');
    expect(
      iss,
      contains(
        r'Subkey: "Software\Classes\{#Scheme}\shell\open\command"; '
        r'ValueType: string; ValueName: ""; '
        r'ValueData: """{app}\{#AppExe}"" ""%1"""',
      ),
    );
    expect(iss, contains(r'ValueName: "URL Protocol"'));
  });

  test('the uninstaller removes the data folders the app writes, and only '
      'when asked', () {
    // The folders are named after the app (lib/identity.dart).
    expect(
      iss,
      contains(r"DelTree(ExpandConstant('{userappdata}\{#AppName}')"),
    );
    expect(
      iss,
      contains(r"DelTree(ExpandConstant('{localappdata}\{#AppName}')"),
    );
    expect(iss, contains('MB_YESNO or MB_DEFBUTTON2'));
    expect(iss, contains('not UninstallSilent()'));
    // "Start with Windows" is stored under the app's name.
    expect(
      iss,
      contains(
        r"RegDeleteValue(HKCU, 'Software\Microsoft\Windows\CurrentVersion"
        r"\Run', '{#AppName}')",
      ),
    );
  });

  test("the uninstaller removes the app's firewall rule by the name the app "
      'gives it, and adds none itself', () {
    expect(define('FirewallRule'), pcFirewallRuleName);
    expect(
      iss,
      contains(
        "ShellExec('runas', ExpandConstant('{sys}\\netsh.exe'), "
        '\'advfirewall firewall delete rule name="{#FirewallRule}"\'',
      ),
    );
    expect(iss, isNot(contains('firewall add')));
  });

  test('**the guard**: it ships yt-dlp in tools, where the app looks, and '
      'neither ffmpeg nor Deno', () {
    expect(
      iss,
      contains(
        r'Source: "{#ToolsDir}\yt-dlp\*"; DestDir: "{app}\tools\yt-dlp"; '
        'Flags: ignoreversion recursesubdirs createallsubdirs',
      ),
    );
    // An update's folder build replaces the old one whole: a stale file in
    // _internal would be loaded by the new yt-dlp.
    expect(iss, contains(r'Type: filesandordirs; Name: "{app}\tools\yt-dlp"'));
    final shipped = RegExp(
      r'^Source: .*$',
      multiLine: true,
    ).allMatches(iss).map((m) => m[0]!.toLowerCase());
    expect(shipped.where((s) => s.contains('ffmpeg')), isEmpty);
    expect(shipped.where((s) => s.contains('deno')), isEmpty);
  });

  test("tool/fetch-engine.ps1 pins the app's own yt-dlp, hash and all", () {
    final script = File('../../tool/fetch-engine.ps1').readAsStringSync();
    for (final asset in enginePins.values) {
      expect(script, contains(asset.url.toString()));
      expect(script, contains(asset.sha256));
    }
  });

  /// The wizard's languages, by the name each [Languages] line gives it.
  List<String> languages() => [
    for (final m in RegExp(
      r'^Name: "(\w+)"; MessagesFile:',
      multiLine: true,
    ).allMatches(iss))
      m[1]!,
  ];

  test('**the guard**: every message the installer adds is in each of its '
      'languages, and the languages Inno Setup ships are all there', () {
    expect(
      languages(),
      containsAll([
        'english',
        'arabic',
        'spanish',
        'brazilianportuguese',
        'french',
        'german',
        'turkish',
        'russian',
      ]),
    );
    final keys = RegExp(
      r'^(\w+)\.(\w+)=',
      multiLine: true,
    ).allMatches(iss).map((m) => '${m[1]}.${m[2]}').toSet();
    final added = {
      for (final key in keys)
        if (key.startsWith('english.')) key.substring('english.'.length),
    };
    expect(added, isNotEmpty);
    // Arabic replaces more of the stock wording; the rest add the app's
    // own messages and its welcome.
    for (final language in languages()) {
      for (final key in added) {
        expect(keys, contains('$language.$key'), reason: '$language.$key');
      }
    }
  });

  test('the script is UTF-8 with a BOM, or Inno Setup garbles the Arabic', () {
    final bytes = File('windows/installer/vidhoist.iss').readAsBytesSync();
    expect(bytes.take(3), [0xEF, 0xBB, 0xBF]);
  });

  test('the wizard images exist for every display scale', () {
    final dir = Directory('windows/installer');
    final names = dir.listSync().map((f) => f.uri.pathSegments.last).toSet();
    for (final percent in [100, 125, 150, 200]) {
      expect(names, contains('wizard_large_$percent.bmp'));
    }
    for (final side in [58, 77, 97, 124]) {
      expect(names, contains('wizard_small_$side.png'));
    }
  });

  test('**the guard**: it speaks Windows\' language without asking, '
      'as the app does, then welcomes with the logo', () {
    expect(directive('ShowLanguageDialog'), 'no');
    expect(directive('LanguageDetectionMethod'), 'uilanguage');
    expect(directive('DisableWelcomePage'), 'no');
    expect(directive('WizardImageFile'), 'wizard_large_*.bmp');
  });

  test('**the guard**: the welcome page says what the program is and links '
      'to the project', () {
    expect(define('Developer'), 'VidHoist authors');
    expect(iss, contains('برنامج حرّ مفتوح المصدر، يُنزّل'));
    expect(define('ProjectPage'), 'https://github.com/sagheerys/vidhoist');
    expect(iss, contains('english.WelcomeLabel2=This will install'));
    // The welcome says what the program is, not who made it, in every
    // language.
    expect(
      RegExp(
        r'^\w+\.WelcomeLabel2=.*\{#Developer\}',
        multiLine: true,
      ).allMatches(iss),
      isEmpty,
    );
    expect(iss, contains("CustomMessage('AboutLink')"));
    expect(iss, contains("ShellExecAsOriginalUser('open', '{#ProjectPage}'"));
    expect(directive('AppCopyright'), contains('{#Developer}'));
    expect(directive('VersionInfoCompany'), '{#Developer}');
  });

  test('**the guard**: each language has its terms and license page, and '
      'each carries the GNU GPL v3 word for word', () {
    final license = const LineSplitter()
        .convert(File('../../LICENSE').readAsStringSync())
        .where((line) => line.trim().isNotEmpty);
    final pages = [
      for (final m in RegExp(
        r'LicenseFile: "license_(\w+)\.rtf"',
      ).allMatches(iss))
        m[1]!,
    ];
    expect(pages, hasLength(languages().length));
    for (final lang in pages) {
      final page = File('windows/installer/license_$lang.rtf')
          .readAsStringSync();
      expect(page, startsWith(r'{\rtf1'));
      for (final line in license) {
        expect(page, contains(line), reason: '$lang lacks: $line');
      }
    }
  });
}
