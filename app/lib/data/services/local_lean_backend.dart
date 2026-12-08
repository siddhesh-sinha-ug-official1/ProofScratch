import '../../domain/models/backend_config.dart';
import 'local_lean_backend_io.dart'
    if (dart.library.js_interop) 'local_lean_backend_stub.dart' as impl;
import 'proof_backend.dart';

export 'proof_backend.dart' show SupersededEvalException;

Future<DetectedLeanEnv> detectLocalLeanEnv({
  String? overrideElanHome,
  String? overrideProjectDir,
}) =>
    impl.detectLocalLeanEnvImpl(
      overrideElanHome: overrideElanHome,
      overrideProjectDir: overrideProjectDir,
    );

Future<bool> runLocalLakeBuild({
  required LeanSetupConfig config,
  required void Function(String line) onLog,
}) =>
    impl.runLocalLakeBuildImpl(config: config, onLog: onLog);

Future<void> cancelActiveLakeBuilds() => impl.cancelActiveLakeBuildsImpl();

void resetLocalBackendCircuitBreaker(ProofBackend? backend) =>
    impl.resetLocalBackendCircuitBreakerImpl(backend);

ProofBackend createLocalLeanBackend(LeanSetupConfig config) =>
    impl.createLocalLeanBackendImpl(config);

String defaultRemoteUrlForPlatform() => impl.defaultRemoteUrlForPlatformImpl();
