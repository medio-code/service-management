import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../app.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/common.dart';

const welcomeSeenKey = 'welcome_seen';

Future<bool> hasSeenWelcome() async =>
    (await SharedPreferences.getInstance()).getBool(welcomeSeenKey) ?? false;

/// Halaman sambutan + login Google (opsional). Hanya tampil saat pertama kali
/// membuka aplikasi; login selanjutnya bisa dilakukan dari Pengaturan.
class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  bool _busy = false;

  Future<void> _finish() async {
    await (await SharedPreferences.getInstance()).setBool(welcomeSeenKey, true);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const AppShell()));
  }

  Future<void> _signIn() async {
    setState(() => _busy = true);
    try {
      await ref.read(googleAccountProvider.notifier).signIn();
      await _finish();
    } catch (e) {
      if (mounted) showSnack(context, 'Login gagal: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final configured = ref.watch(googleAccountServiceProvider).isConfigured;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            children: [
              const Spacer(flex: 2),
              ClipRRect(
                borderRadius: BorderRadius.circular(32),
                child: Image.asset('assets/icon/icon.png',
                    width: 132, height: 132),
              ),
              const SizedBox(height: 28),
              const Text('JejakKM',
                  style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              const Text(
                'Catat servis, BBM, dan pengingat kendaraanmu dalam satu tempat.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textMuted, height: 1.4),
              ),
              const Spacer(flex: 3),
              if (configured) ...[
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _busy ? null : _signIn,
                    icon: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.login),
                    label: const Text('Masuk dengan Google'),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Data bisa disinkronkan ke Google Drive milikmu.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
                const SizedBox(height: 12),
                TextButton(
                    onPressed: _busy ? null : _finish,
                    child: const Text('Lewati, gunakan tanpa akun')),
              ] else
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                      onPressed: _finish, child: const Text('Mulai')),
                ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}
