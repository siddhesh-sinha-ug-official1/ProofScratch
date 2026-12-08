/// Canonical application constants shared across domain, services, and UI.
const String kAppName = 'ProofScratch';
const String kAppVersion = '1.3.0';
const String kLeanExpectedVersion = '4.33.1';
const String kDefaultToolchainDir = 'leanprover--lean4---v4.33.1';
const String kLicenseName = 'Apache-2.0';
const String kCopyrightHolder = 'ProofScratch Contributors';
const String kRepoSlug = 'siddhesh-sinha-ug-official1/ProofScratch';
const String kReleasesUrl = 'https://github.com/$kRepoSlug/releases';
const String kLatestReleaseUrl =
    'https://github.com/$kRepoSlug/releases/latest';
const String kLatestReleaseApiUrl =
    'https://api.github.com/repos/$kRepoSlug/releases/latest';
const String kIssuesUrl = 'https://github.com/$kRepoSlug/issues';

/// Strips Dart runtime exception class prefixes for clean user-facing errors.
String formatUserError(Object error) {
  var msg = error.toString().trim();
  const prefixes = <String>[
    'FormatException: ',
    'Exception: ',
    'StateError: ',
    'Bad state: ',
    'TimeoutException: ',
    'ClientException: ',
  ];
  var stripped = true;
  while (stripped) {
    stripped = false;
    for (final prefix in prefixes) {
      if (msg.startsWith(prefix)) {
        msg = msg.substring(prefix.length).trim();
        stripped = true;
        break;
      }
    }
  }
  if (msg.startsWith('TimeoutException after ')) {
    final colonIdx = msg.indexOf(': ');
    if (colonIdx > 0 && colonIdx + 2 < msg.length) {
      msg = msg.substring(colonIdx + 2).trim();
    }
  }
  return msg;
}
