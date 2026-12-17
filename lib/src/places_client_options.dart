import 'dart:async';

import 'package:flutter/foundation.dart';

import 'models/place_models.dart';

/// Determines who closes an injected `package:http` client.
enum PlacesHttpClientOwnership {
  /// The caller retains ownership and closes the injected client.
  caller,

  /// `PlacesClient.close()` closes the injected client.
  placesClient,
}

/// Identifies the app to Google, so an API key restricted to Android or iOS
/// apps accepts its requests.
///
/// In the Google Cloud console an API key can carry an *application
/// restriction*: it then works only for the Android apps (package name and
/// signing-certificate SHA-1) or iOS apps (bundle ID) listed on it. Google
/// checks this through request headers, which this value supplies.
///
/// For an app that runs on several platforms, use [PlacesApplicationIdentity.app]:
///
/// ```dart
/// const identity = PlacesApplicationIdentity.app(
///   android: (
///     packageName: 'com.example.app',
///     certificateSha1: 'BB:0D:AC:74:D3:21:E1:43:67:71:9B:62:91:AF:A1:66:6E:44:5D:75',
///   ),
///   iosBundleId: 'com.example.app',
/// );
/// ```
///
/// Platform behaviour of an identity made with [PlacesApplicationIdentity.app]:
///
/// | Running on | Headers sent |
/// | --- | --- |
/// | Android | `X-Android-Package` and `X-Android-Cert` |
/// | iOS | `X-Ios-Bundle-Identifier` |
/// | Web, including a phone's browser | none |
/// | macOS, Windows, Linux | none |
///
/// No header is sent for a platform whose half is not supplied. Nothing is
/// ever sent to a proxy. The platform is read from `kIsWeb` and
/// `defaultTargetPlatform`.
///
/// [PlacesApplicationIdentity.android] and [PlacesApplicationIdentity.ios]
/// always send their own headers, whatever the platform, and the web backend
/// rejects them with the configuration code
/// `unsupported_web_application_identity`.
///
/// Identity values never appear in [toString] or in error messages.
@immutable
class PlacesApplicationIdentity {
  /// Creates an Android package and SHA-1 certificate identity, sent on every
  /// platform. Prefer [PlacesApplicationIdentity.app] in a cross-platform app.
  const PlacesApplicationIdentity.android(
    String packageName,
    String sha1CertificateFingerprint,
  ) : _android = (
        packageName: packageName,
        certificateSha1: sha1CertificateFingerprint,
      ),
      iosBundleIdentifier = null,
      _byPlatform = false;

  /// Creates an iOS bundle-identifier identity, sent on every platform.
  /// Prefer [PlacesApplicationIdentity.app] in a cross-platform app.
  const PlacesApplicationIdentity.ios(String bundleIdentifier)
    : _android = null,
      iosBundleIdentifier = bundleIdentifier,
      _byPlatform = false;

  /// Creates one identity for every platform the app runs on.
  ///
  /// The [android] half is sent only on Android and [iosBundleId] only on
  /// iOS; on web and desktop nothing is sent and no error is raised. Supply
  /// at least one of them. `certificateSha1` is the colon-separated SHA-1
  /// fingerprint of the app's signing certificate.
  ///
  /// Every supplied half is validated when the client is created, on any
  /// platform, so a malformed iOS value is reported on Android too. A widget
  /// given `apiKey:` creates its client when first built, so a malformed
  /// value throws there, not through `onError`.
  const PlacesApplicationIdentity.app({
    ({String packageName, String certificateSha1})? android,
    String? iosBundleId,
  }) : assert(
         android != null || iosBundleId != null,
         'Pass android, iosBundleId, or both.',
       ),
       _android = android,
       iosBundleIdentifier = iosBundleId,
       _byPlatform = true;

  final ({String packageName, String certificateSha1})? _android;

  /// Android application package name, when supplied.
  String? get androidPackageName => _android?.packageName;

  /// Android SHA-1 signing-certificate fingerprint, when supplied.
  String? get androidCertificateFingerprint => _android?.certificateSha1;

  /// iOS bundle identifier, when supplied.
  final String? iosBundleIdentifier;

  /// Whether the headers depend on the running platform (`.app`).
  final bool _byPlatform;

  /// Throws a [PlacesException] of kind [PlacesErrorKind.configuration] when
  /// a supplied package name, certificate fingerprint, or bundle identifier
  /// is not in a valid format. Called before any request is sent with this
  /// identity.
  void validate() {
    final android = _android;
    if (android != null) {
      if (!_androidPackageName.hasMatch(android.packageName)) {
        throw const PlacesException.configuration(
          'The Android package name is not valid.',
          code: 'invalid_android_package_name',
        );
      }
      if (!_sha1Fingerprint.hasMatch(android.certificateSha1)) {
        throw const PlacesException.configuration(
          'The Android SHA-1 certificate fingerprint is not valid.',
          code: 'invalid_android_certificate_fingerprint',
        );
      }
    }
    final bundleIdentifier = iosBundleIdentifier;
    if (bundleIdentifier != null &&
        !_iosBundleIdentifier.hasMatch(bundleIdentifier)) {
      throw const PlacesException.configuration(
        'The iOS bundle identifier is not valid.',
        code: 'invalid_ios_bundle_identifier',
      );
    }
  }

  /// The request headers that identify the app to Google on the running
  /// platform: `X-Android-Package` and `X-Android-Cert`,
  /// `X-Ios-Bundle-Identifier`, or none. See the class documentation for the
  /// platform table.
  ///
  /// Throws as [validate] does when the identity is not valid.
  Map<String, String> get headers {
    validate();
    final platform = kIsWeb ? null : defaultTargetPlatform;
    final sendAndroid = !_byPlatform || platform == TargetPlatform.android;
    final sendIos = !_byPlatform || platform == TargetPlatform.iOS;
    return <String, String>{
      if (_android case final half? when sendAndroid) ...<String, String>{
        'X-Android-Package': half.packageName,
        'X-Android-Cert': half.certificateSha1.toUpperCase(),
      },
      if (sendIos && iosBundleIdentifier != null)
        'X-Ios-Bundle-Identifier': iosBundleIdentifier!,
    };
  }

  @override
  bool operator ==(Object other) =>
      other is PlacesApplicationIdentity &&
      other._android == _android &&
      other.iosBundleIdentifier == iosBundleIdentifier &&
      other._byPlatform == _byPlatform;

  @override
  int get hashCode => Object.hash(_android, iosBundleIdentifier, _byPlatform);

  /// Names the constructor and which platforms are configured; the identity
  /// values themselves are always redacted.
  @override
  String toString() {
    if (!_byPlatform) {
      return _android != null
          ? 'PlacesApplicationIdentity.android(<redacted>)'
          : 'PlacesApplicationIdentity.ios(<redacted>)';
    }
    final halves = [
      if (_android != null) 'android: <redacted>',
      if (iosBundleIdentifier != null) 'iosBundleId: <redacted>',
    ];
    return 'PlacesApplicationIdentity.app(${halves.join(', ')})';
  }

  static final RegExp _androidPackageName = RegExp(
    r'^[A-Za-z][A-Za-z0-9_]*(?:\.[A-Za-z][A-Za-z0-9_]*)+$',
  );
  static final RegExp _iosBundleIdentifier = RegExp(
    r'^[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+$',
  );
  static final RegExp _sha1Fingerprint = RegExp(
    r'^[0-9A-Fa-f]{2}(?::[0-9A-Fa-f]{2}){19}$',
  );
}

/// Maps JavaScript release channel used when the package injects the script.
enum PlacesWebVersionChannel {
  /// The most current channel, updated weekly by Google.
  weekly,

  /// The more predictable channel, updated once per quarter.
  quarterly,
}

/// Controls HTTP behavior for operations not completed by Maps JavaScript.
enum PlacesWebFallbackPolicy {
  /// Allows direct client-side Google REST calls when no proxy is configured.
  ///
  /// This compatibility policy is deprecated because web-service credentials
  /// cannot be kept secret in client applications. It remains the default
  /// through `0.x` and is scheduled to stop being the default in `1.0.0`.
  @Deprecated(
    'Direct client-side REST fallback is insecure and is deprecated in 0.6.0. '
    'Use PlacesWebFallbackPolicy.proxyOnly with an authenticated proxy.',
  )
  direct,

  /// Allows HTTP operations only through a configured authenticated proxy.
  proxyOnly,

  /// Disables every HTTP operation, including proxy requests.
  disabled,
}

@immutable
/// Browser-specific loading and HTTP fallback behavior.
class PlacesWebOptions {
  /// Creates browser options; every default works without configuration.
  const PlacesWebOptions({
    this.versionChannel = PlacesWebVersionChannel.weekly,
    this.cspNonce,
    this.initializationTimeout = const Duration(seconds: 10),
    this.fallbackPolicy = PlacesWebFallbackPolicy.direct,
  });

  /// Maps JavaScript release channel used for injected scripts.
  final PlacesWebVersionChannel versionChannel;

  /// Optional Content Security Policy nonce copied to the injected script.
  ///
  /// This value is never included in errors or diagnostics.
  final String? cspNonce;

  /// Maximum duration for loading and initializing Maps JavaScript.
  final Duration initializationTimeout;

  /// Policy for REST operations and JavaScript-to-HTTP fallback.
  final PlacesWebFallbackPolicy fallbackPolicy;

  /// Throws a [PlacesException] of kind [PlacesErrorKind.configuration] when
  /// [initializationTimeout] is not positive or [cspNonce] is empty.
  void validate() {
    if (initializationTimeout <= Duration.zero) {
      throw const PlacesException.configuration(
        'web.initializationTimeout must be greater than zero.',
        operation: PlacesOperation.clientInitialization,
        code: 'invalid_web_initialization_timeout',
      );
    }
    if (cspNonce != null && cspNonce!.isEmpty) {
      throw const PlacesException.configuration(
        'web.cspNonce cannot be empty.',
        operation: PlacesOperation.clientInitialization,
        code: 'invalid_csp_nonce',
      );
    }
  }
}

/// Describes a request before proxy authentication headers are requested.
@immutable
class PlacesProxyRequest {
  /// Creates the description of one proxied request.
  const PlacesProxyRequest({
    required this.operation,
    required this.method,
    required this.uri,
  });

  /// Places operation being sent through the proxy.
  final PlacesOperation operation;

  /// Uppercase HTTP method.
  final String method;

  /// Final proxy URI. This may contain request parameters and should not be
  /// logged indiscriminately.
  final Uri uri;

  @override
  String toString() =>
      'PlacesProxyRequest(operation: $operation, method: $method, uri: <redacted>)';
}

/// Supplies fresh authentication headers for an outgoing proxy request.
typedef PlacesProxyAuthenticationProvider =
    FutureOr<Map<String, String>> Function(PlacesProxyRequest request);

@immutable
/// Keyless proxy endpoints and their client-to-proxy authentication hook.
class PlacesProxyConfiguration {
  /// Creates a keyless proxy configuration.
  const PlacesProxyConfiguration({
    required this.placesEndpoint,
    this.timeZoneEndpoint,
    this.authentication,
  });

  /// Base endpoint to which Places API v1 resource paths are appended.
  final Uri placesEndpoint;

  /// Exact Time Zone proxy endpoint. Required only for Time Zone operations.
  final Uri? timeZoneEndpoint;

  /// Optional per-request client-to-proxy authentication provider.
  final PlacesProxyAuthenticationProvider? authentication;

  /// Throws a [PlacesException] of kind [PlacesErrorKind.configuration] when
  /// an endpoint is not an absolute `https` URI (`http` is allowed only for
  /// `localhost`, `127.0.0.1` and `::1`), or carries credentials, a query, or
  /// a fragment.
  void validate() {
    _validateProxyEndpoint(placesEndpoint, name: 'placesEndpoint');
    final timeZoneEndpoint = this.timeZoneEndpoint;
    if (timeZoneEndpoint != null) {
      _validateProxyEndpoint(timeZoneEndpoint, name: 'timeZoneEndpoint');
    }
  }

  @override
  String toString() =>
      'PlacesProxyConfiguration(placesEndpoint: <redacted>, '
      'timeZoneEndpoint: ${timeZoneEndpoint == null ? 'none' : '<redacted>'}, '
      'authentication: ${authentication == null ? 'none' : '<redacted>'})';
}

@immutable
/// Cross-platform behavioral options for `PlacesClient`.
class PlacesClientOptions {
  /// Creates client options; every default works without configuration.
  const PlacesClientOptions({
    this.requestTimeout = const Duration(seconds: 15),
    this.httpClientOwnership = PlacesHttpClientOwnership.caller,
    this.applicationIdentity,
    this.web = const PlacesWebOptions(),
  });

  /// Maximum duration for an individual HTTP or JavaScript operation.
  final Duration requestTimeout;

  /// Ownership used only when an HTTP client is injected by the caller.
  ///
  /// Internally created clients are always owned and closed by the package.
  final PlacesHttpClientOwnership httpClientOwnership;

  /// Identifies the app to Google for an API key restricted to Android or
  /// iOS apps. Use [PlacesApplicationIdentity.app] in a cross-platform app.
  ///
  /// The headers go only to Google, never to a configured proxy. On web and
  /// desktop an [PlacesApplicationIdentity.app] value sends nothing; see
  /// [PlacesApplicationIdentity] for the platform table.
  final PlacesApplicationIdentity? applicationIdentity;

  /// Browser-specific script loading and HTTP fallback behavior.
  final PlacesWebOptions web;
}

void _validateProxyEndpoint(Uri endpoint, {required String name}) {
  final isLoopback =
      endpoint.host == 'localhost' ||
      endpoint.host == '127.0.0.1' ||
      endpoint.host == '::1';
  final hasValidScheme =
      endpoint.scheme == 'https' || (endpoint.scheme == 'http' && isLoopback);
  if (!endpoint.isAbsolute || endpoint.host.isEmpty || !hasValidScheme) {
    throw PlacesException.configuration(
      '$name must be an absolute HTTPS URI (HTTP is allowed only for loopback development).',
      code: 'invalid_proxy_endpoint',
    );
  }
  if (endpoint.hasQuery ||
      endpoint.hasFragment ||
      endpoint.userInfo.isNotEmpty) {
    throw PlacesException.configuration(
      '$name cannot include credentials, query parameters, or a fragment.',
      code: 'unsafe_proxy_endpoint',
    );
  }
}
