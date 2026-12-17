import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_places_sdk_flutter/google_places_sdk_flutter.dart';

void main() {
  group('PlacesApplicationIdentity', () {
    test('builds Android restriction headers and redacts the certificate', () {
      const identity = PlacesApplicationIdentity.android(
        'com.example.places',
        'BB:0D:AC:74:D3:21:E1:43:67:71:9B:62:91:AF:A1:66:6E:44:5D:75',
      );

      expect(identity.headers, <String, String>{
        'X-Android-Package': 'com.example.places',
        'X-Android-Cert':
            'BB:0D:AC:74:D3:21:E1:43:67:71:9B:62:91:AF:A1:66:6E:44:5D:75',
      });
      expect(identity.toString(), isNot(contains('BB:0D')));
    });

    test('builds iOS restriction headers', () {
      const identity = PlacesApplicationIdentity.ios('com.example.places-app');

      expect(identity.headers, <String, String>{
        'X-Ios-Bundle-Identifier': 'com.example.places-app',
      });
    });

    test('rejects invalid application identifiers and fingerprints', () {
      expect(
        () => const PlacesApplicationIdentity.android(
          'not a package',
          'BB:0D',
        ).validate(),
        throwsA(isA<PlacesException>()),
      );
      expect(
        () => const PlacesApplicationIdentity.ios('invalid').validate(),
        throwsA(
          isA<PlacesException>().having(
            (error) => error.code,
            'code',
            'invalid_ios_bundle_identifier',
          ),
        ),
      );
    });

    group('.app', () {
      const packageName = 'com.example.places';
      const fingerprint =
          'bb:0d:ac:74:d3:21:e1:43:67:71:9b:62:91:af:a1:66:6e:44:5d:75';
      const bundleId = 'com.example.places-app';
      const identity = PlacesApplicationIdentity.app(
        android: (packageName: packageName, certificateSha1: fingerprint),
        iosBundleId: bundleId,
      );
      const androidHeaders = <String, String>{
        'X-Android-Package': packageName,
        'X-Android-Cert':
            'BB:0D:AC:74:D3:21:E1:43:67:71:9B:62:91:AF:A1:66:6E:44:5D:75',
      };
      const iosHeaders = <String, String>{'X-Ios-Bundle-Identifier': bundleId};

      tearDown(() => debugDefaultTargetPlatformOverride = null);

      // On web (run with --platform chrome) every platform sends nothing,
      // including a phone's browser, where defaultTargetPlatform reports
      // Android or iOS.
      for (final (platform, expected)
          in <(TargetPlatform, Map<String, String>)>[
            (TargetPlatform.android, androidHeaders),
            (TargetPlatform.iOS, iosHeaders),
            (TargetPlatform.macOS, const <String, String>{}),
            (TargetPlatform.windows, const <String, String>{}),
            (TargetPlatform.linux, const <String, String>{}),
            (TargetPlatform.fuchsia, const <String, String>{}),
          ]) {
        test('headers on ${platform.name}', () {
          debugDefaultTargetPlatformOverride = platform;

          expect(identity.headers, kIsWeb ? isEmpty : expected);
        });
      }

      test('sends nothing for a platform whose half is absent', () {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        expect(
          const PlacesApplicationIdentity.app(
            android: (packageName: packageName, certificateSha1: fingerprint),
          ).headers,
          isEmpty,
        );
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        expect(
          const PlacesApplicationIdentity.app(iosBundleId: bundleId).headers,
          isEmpty,
        );
      });

      test('the single-platform forms send their headers everywhere', () {
        debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
        expect(
          const PlacesApplicationIdentity.ios(bundleId).headers,
          iosHeaders,
        );
        expect(
          const PlacesApplicationIdentity.android(
            packageName,
            fingerprint,
          ).headers,
          androidHeaders,
        );
      });

      test('validates every supplied half on every platform', () {
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        Matcher throwsCode(String code) => throwsA(
          isA<PlacesException>()
              .having((e) => e.kind, 'kind', PlacesErrorKind.configuration)
              .having((e) => e.code, 'code', code),
        );

        const badIos = PlacesApplicationIdentity.app(
          android: (packageName: packageName, certificateSha1: fingerprint),
          iosBundleId: 'invalid',
        );
        expect(badIos.validate, throwsCode('invalid_ios_bundle_identifier'));
        expect(
          () => badIos.headers,
          throwsCode('invalid_ios_bundle_identifier'),
        );
        expect(
          const PlacesApplicationIdentity.app(
            android: (packageName: 'invalid', certificateSha1: fingerprint),
          ).validate,
          throwsCode('invalid_android_package_name'),
        );
        expect(
          const PlacesApplicationIdentity.app(
            android: (packageName: packageName, certificateSha1: 'BB:0D'),
          ).validate,
          throwsCode('invalid_android_certificate_fingerprint'),
        );
      });

      test('requires at least one half', () {
        expect(PlacesApplicationIdentity.app, throwsAssertionError);
      });

      test('compares by value', () {
        final built = PlacesApplicationIdentity.app(
          android: (
            packageName: ['com', 'example', 'places'].join('.'),
            certificateSha1: fingerprint,
          ),
          iosBundleId: bundleId,
        );
        expect(built, identity);
        expect(built.hashCode, identity.hashCode);
        expect(
          identity,
          isNot(const PlacesApplicationIdentity.app(iosBundleId: bundleId)),
        );
        expect(
          const PlacesApplicationIdentity.ios(bundleId),
          isNot(const PlacesApplicationIdentity.app(iosBundleId: bundleId)),
        );
      });
    });

    test('no identity value appears in any diagnostic output', () {
      const values = <String>[
        'com.example.secret',
        'BB:0D:AC',
        'bb:0d:ac',
        'com.example.secret-ios',
      ];
      const fingerprint =
          'bb:0d:ac:74:d3:21:e1:43:67:71:9b:62:91:af:a1:66:6e:44:5d:75';
      final diagnostics = <String>[
        const PlacesApplicationIdentity.android(
          'com.example.secret',
          fingerprint,
        ).toString(),
        const PlacesApplicationIdentity.ios(
          'com.example.secret-ios',
        ).toString(),
        const PlacesApplicationIdentity.app(
          android: (
            packageName: 'com.example.secret',
            certificateSha1: fingerprint,
          ),
          iosBundleId: 'com.example.secret-ios',
        ).toString(),
        const PlacesClientOptions(
          applicationIdentity: PlacesApplicationIdentity.app(
            iosBundleId: 'com.example.secret-ios',
          ),
        ).toString(),
      ];
      for (final invalid in <PlacesApplicationIdentity>[
        const PlacesApplicationIdentity.app(
          android: (
            packageName: 'com.example.secret!',
            certificateSha1: fingerprint,
          ),
        ),
        const PlacesApplicationIdentity.app(
          android: (
            packageName: 'com.example.secret',
            certificateSha1: 'BB:0D:AC',
          ),
        ),
        const PlacesApplicationIdentity.app(
          iosBundleId: 'com.example.secret-ios!',
        ),
      ]) {
        try {
          invalid.validate();
          fail('expected a configuration error');
        } on PlacesException catch (error) {
          diagnostics
            ..add(error.toString())
            ..add(error.message);
        }
      }

      expect(diagnostics, hasLength(10));
      expect(
        diagnostics[2],
        'PlacesApplicationIdentity.app(android: <redacted>, '
        'iosBundleId: <redacted>)',
      );
      for (final text in diagnostics) {
        for (final value in values) {
          expect(text, isNot(contains(value)), reason: text);
        }
      }
    });
  });

  group('PlacesProxyConfiguration', () {
    test('accepts HTTPS and loopback development endpoints', () {
      PlacesProxyConfiguration(
        placesEndpoint: Uri(scheme: 'https', host: 'proxy.example', path: 'v1'),
        timeZoneEndpoint: Uri(
          scheme: 'http',
          host: 'localhost',
          port: 8080,
          path: 'timezone',
        ),
      ).validate();
    });

    test('rejects insecure or credential-bearing endpoints', () {
      for (final endpoint in <Uri>[
        Uri.parse('http://proxy.example/v1'),
        Uri.parse('https://user:secret@proxy.example/v1'),
        Uri.parse('https://proxy.example/v1?key=secret'),
        Uri.parse('/relative'),
      ]) {
        expect(
          () => PlacesProxyConfiguration(placesEndpoint: endpoint).validate(),
          throwsA(isA<PlacesException>()),
        );
      }
    });

    test('redacts endpoints and authentication from diagnostics', () {
      final configuration = PlacesProxyConfiguration(
        placesEndpoint: Uri.parse('https://secret.example/private'),
        authentication: (_) => <String, String>{
          'Authorization': 'Bearer secret',
        },
      );

      expect(configuration.toString(), isNot(contains('secret.example')));
      expect(configuration.toString(), isNot(contains('Bearer secret')));
    });
  });

  test('web options validate initialization timeout and CSP nonce', () {
    expect(
      () => const PlacesWebOptions(
        initializationTimeout: Duration.zero,
      ).validate(),
      throwsA(
        isA<PlacesException>().having(
          (error) => error.code,
          'code',
          'invalid_web_initialization_timeout',
        ),
      ),
    );
    expect(
      () => const PlacesWebOptions(cspNonce: '').validate(),
      throwsA(isA<PlacesException>()),
    );
    const PlacesWebOptions(
      versionChannel: PlacesWebVersionChannel.quarterly,
      cspNonce: 'nonce-value',
      fallbackPolicy: PlacesWebFallbackPolicy.proxyOnly,
    ).validate();
  });

  test('proxy request diagnostics redact the URI', () {
    final request = PlacesProxyRequest(
      operation: PlacesOperation.autocomplete,
      method: 'POST',
      uri: Uri.parse('https://proxy.example/v1?sessionToken=secret'),
    );

    expect(request.toString(), isNot(contains('secret')));
    expect(request.toString(), contains('autocomplete'));
  });
}
