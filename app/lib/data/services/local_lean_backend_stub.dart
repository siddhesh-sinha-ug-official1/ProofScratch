import '../../domain/models/backend_config.dart';
import 'proof_backend.dart';
import 'remote_http_backend.dart';

export 'proof_backend.dart' show SupersededEvalException;

String defaultRemoteUrlForPlatformImpl() {
  final base = Uri.base;
  final queryServer = base.queryParameters['server']?.trim();
  if (queryServer != null && queryServer.isNotEmpty) {
    return queryServer;
  }
  if ((base.scheme == 'http' || base.scheme == 'https') &&
      base.host.isNotEmpty) {
    return base.origin;
  }
  return 'http://127.0.0.1:4317';
}

Future<DetectedLeanEnv> detectLocalLeanEnvImpl({
  String? overrideElanHome,
  String? overrideProjectDir,
}) async {
  return const DetectedLeanEnv(
    supportsLocal: false,
    detectedElanHomes: [],
    detectedToolchains: [],
    detectedProjectDir: '',
    engineBuilt: false,
    summary:
        'Browser mode connects to a ProofScratch HTTP Lean server (localhost, Wi-Fi LAN, or cloud).',
  );
}

Future<bool> runLocalLakeBuildImpl({
  required LeanSetupConfig config,
  required void Function(String line) onLog,
  Duration timeout = const Duration(minutes: 5),
}) async {
  onLog('Local lake build is only supported in the Desktop app.');
  return false;
}

Future<void> cancelActiveLakeBuildsImpl() async {}

void resetLocalBackendCircuitBreakerImpl(ProofBackend? backend) {}

ProofBackend createLocalLeanBackendImpl(LeanSetupConfig config) {
  return RemoteHttpBackend(baseUrl: config.remoteUrl);
}
