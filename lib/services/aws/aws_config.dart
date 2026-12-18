class AwsConfig {
  static const String googleWebClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
    defaultValue:
        '45128179454-la1995slfrdtkc4ea12v0krtavaj104t.apps.googleusercontent.com',
  );

  static const String googleIosClientId = String.fromEnvironment(
    'GOOGLE_IOS_CLIENT_ID',
    defaultValue:
        '45128179454-d8cug159m3feiius5npvu1q4i4j19fvp.apps.googleusercontent.com',
  );

  static const String awsEndpoint = String.fromEnvironment(
    'AWS_ENDPOINT',
    defaultValue: '',
  );

  // Shared master HMAC secret never ships in client binaries; runtime
  // signing uses per-user session_key issued after OIDC authentication.
  static const String hmacSecretKey = '';

  static bool get isConfigured =>
      awsEndpoint.isNotEmpty && !awsEndpoint.contains('REDACTED');

  static bool get hasGoogleClientConfig =>
      googleWebClientId.isNotEmpty || googleIosClientId.isNotEmpty;
}
