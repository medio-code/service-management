import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;

/// Client ID tipe "Web application" dari Google Cloud Console. Dibutuhkan
/// Android untuk Credential Manager. Diisi saat build:
/// `--dart-define=GOOGLE_SERVER_CLIENT_ID=xxxx.apps.googleusercontent.com`
const googleServerClientId =
    String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');

/// Hanya folder tersembunyi milik aplikasi ini di Drive. Aplikasi tidak bisa
/// melihat atau mengubah file lain milik pengguna.
const driveAppDataScope = 'https://www.googleapis.com/auth/drive.appdata';

class GoogleAccountService {
  GoogleSignInAccount? _account;
  bool _initialized = false;

  GoogleSignInAccount? get account => _account;
  bool get isConfigured => googleServerClientId.isNotEmpty;

  Future<void> _ensureInit() async {
    if (_initialized) return;
    await GoogleSignIn.instance.initialize(
      serverClientId: isConfigured ? googleServerClientId : null,
    );
    _initialized = true;
  }

  /// Memulihkan sesi login sebelumnya tanpa dialog. Null jika belum login.
  Future<GoogleSignInAccount?> restore() async {
    if (!isConfigured) return null;
    await _ensureInit();
    _account = await GoogleSignIn.instance.attemptLightweightAuthentication();
    return _account;
  }

  Future<GoogleSignInAccount> signIn() async {
    await _ensureInit();
    _account = await GoogleSignIn.instance.authenticate();
    return _account!;
  }

  Future<void> signOut() async {
    await _ensureInit();
    await GoogleSignIn.instance.signOut();
    _account = null;
  }

  /// HTTP client yang otomatis membawa token akses Drive (appdata).
  Future<http.Client> driveClient() async {
    final acc = _account;
    if (acc == null) {
      throw StateError('Belum login dengan Google.');
    }
    final headers = await acc.authorizationClient
        .authorizationHeaders(const [driveAppDataScope],
            promptIfNecessary: true);
    if (headers == null) {
      throw StateError('Izin akses Google Drive ditolak.');
    }
    return _AuthClient(headers);
  }
}

class _AuthClient extends http.BaseClient {
  final Map<String, String> _headers;
  final http.Client _inner = http.Client();
  _AuthClient(this._headers);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.addAll(_headers);
    return _inner.send(request);
  }

  @override
  void close() => _inner.close();
}
