import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../app.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';

/// Penanda "splash sudah pernah dilihat" (berkas kosong di folder aplikasi).
class SplashGate {
  static Future<File> _file() async => File(
    p.join((await getApplicationSupportDirectory()).path, 'splash_seen'),
  );

  static Future<bool> hasSeen() async {
    try {
      return await (await _file()).exists();
    } catch (_) {
      return true; // jangan menahan pengguna bila penyimpanan bermasalah
    }
  }

  static Future<void> markSeen() async {
    try {
      await (await _file()).writeAsString('1');
    } catch (_) {}
  }
}

/// Layar pembuka: judul besar, ilustrasi melayang, odometer berjalan, dan
/// tombol geser untuk mulai (pola referensi "Smart Home").
class SplashScreen extends StatefulWidget {
  /// Dipanggil setelah tombol digeser sampai ujung. Default: buka aplikasi.
  final VoidCallback? onStart;

  /// true: pembukaan pertama, tampilkan tombol geser "Mulai".
  /// false: pembukaan berikutnya, tanpa tombol; masuk otomatis beberapa detik
  /// kemudian (seperti layar loading).
  final bool showStart;

  /// Lama layar tampil pada mode otomatis.
  final Duration autoDuration;

  const SplashScreen({
    super.key,
    this.onStart,
    this.showStart = true,
    this.autoDuration = const Duration(milliseconds: 3400),
  });

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  Timer? _auto;
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  )..repeat();
  late final AnimationController _road = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();
  late final AnimationController _odo = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  @override
  void initState() {
    super.initState();
    _play();
    if (!widget.showStart) {
      _auto = Timer(widget.autoDuration, _start);
    }
  }

  void _play() {
    _intro.forward(from: 0);
    _odo.forward(from: 0);
  }

  @override
  void dispose() {
    _auto?.cancel();
    _intro.dispose();
    _loop.dispose();
    _road.dispose();
    _odo.dispose();
    super.dispose();
  }

  /// Animasi masuk bertahap: bagian [from]..[to] dari total durasi intro.
  Animation<double> _step(double from, double to) => CurvedAnimation(
    parent: _intro,
    curve: Interval(from, to, curve: Curves.easeOutCubic),
  );

  void _start() {
    if (widget.showStart) {
      HapticFeedback.mediumImpact();
      unawaited(SplashGate.markSeen());
    }
    if (!mounted) return;
    if (widget.onStart != null) {
      widget.onStart!();
      return;
    }
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 500),
        pageBuilder: (_, _, _) => const AppShell(),
        transitionsBuilder: (_, a, _, child) =>
            FadeTransition(opacity: a, child: child),
      ),
    );
  }

  Widget _reveal(Animation<double> a, Widget child, {double dy = 24}) =>
      AnimatedBuilder(
        animation: a,
        builder: (_, c) => Opacity(
          opacity: a.value,
          child: Transform.translate(
            offset: Offset(0, (1 - a.value) * dy),
            child: c,
          ),
        ),
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final heroSize = math.min(size.width * 0.78, 330.0);

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Stack(
        children: [
          // Cahaya lembut di belakang ilustrasi
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0.2, 0.1),
                  radius: 0.9,
                  colors: [
                    Colors.white.withValues(alpha: 0.07),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          // Jalan bergerak (halus)
          Positioned(
            left: 0,
            right: 0,
            bottom: size.height * 0.2,
            child: SizedBox(
              height: 70,
              child: AnimatedBuilder(
                animation: _road,
                builder: (_, _) =>
                    CustomPaint(painter: _RoadPainter(_road.value)),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _reveal(
                    _step(0, 0.25),
                    const Text(
                      'JejakKM',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w300,
                        letterSpacing: 1.5,
                      ),
                    ),
                    dy: 12,
                  ),
                  const SizedBox(height: 28),
                  _reveal(
                    _step(0.08, 0.4),
                    const FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text('Rawat Kendaraan', style: _headline),
                    ),
                  ),
                  _reveal(
                    _step(0.18, 0.5),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('Tanpa Lupa', style: _headline),
                          const SizedBox(width: 12),
                          Container(
                            width: 92,
                            height: 44,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(22),
                            ),
                            child: AnimatedBuilder(
                              animation: _road,
                              builder: (_, _) => Transform.translate(
                                offset: Offset(
                                  math.sin(_road.value * 2 * math.pi) * 3,
                                  0,
                                ),
                                child: const Icon(
                                  Icons.directions_car_filled,
                                  size: 28,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: SizedBox(
                        width: size.width,
                        height: heroSize + 70,
                        child: _hero(heroSize),
                      ),
                    ),
                  ),
                  _reveal(
                    _step(0.7, 1.0),
                    widget.showStart
                        ? _SlideToStart(onComplete: _start, onReplay: _play)
                        : _LoadingBar(duration: widget.autoDuration),
                    dy: 30,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  static const _headline = TextStyle(
    fontSize: 38,
    fontWeight: FontWeight.w300,
    height: 1.15,
    letterSpacing: -0.5,
  );

  Widget _hero(double s) {
    final heroIn = _step(0.3, 0.75);
    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        // Ikon aplikasi, miring dan melayang
        AnimatedBuilder(
          animation: Listenable.merge([heroIn, _loop]),
          builder: (_, child) {
            final bob = math.sin(_loop.value * 2 * math.pi) * 8;
            final tilt = math.sin(_loop.value * 2 * math.pi + 1) * 0.03;
            final t = Matrix4.identity()
              ..setEntry(3, 2, 0.0012)
              ..rotateX(0.38 + tilt)
              ..rotateZ(-0.32)
              ..scaleByDouble(
                0.85 + 0.15 * heroIn.value,
                0.85 + 0.15 * heroIn.value,
                1,
                1,
              );
            return Opacity(
              opacity: heroIn.value,
              child: Transform.translate(
                offset: Offset(0, bob + (1 - heroIn.value) * 40),
                child: Transform(
                  alignment: Alignment.center,
                  transform: t,
                  child: child,
                ),
              ),
            );
          },
          child: Container(
            width: s,
            height: s,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(s * 0.22),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.6),
                  blurRadius: 40,
                  offset: const Offset(18, 30),
                ),
              ],
            ),
            child: Image.asset(
              'assets/icon/icon.png',
              cacheWidth: 700,
              fit: BoxFit.contain,
            ),
          ),
        ),
        // Chip melayang kiri
        Positioned(
          left: 0,
          top: s * 0.12,
          child: _reveal(
            _step(0.6, 0.9),
            AnimatedBuilder(
              animation: _loop,
              builder: (_, c) => Transform.translate(
                offset: Offset(0, math.sin(_loop.value * 2 * math.pi + 2) * 5),
                child: c,
              ),
              child: const _GlassChip(
                icon: Icons.build_outlined,
                title: 'Ganti oli',
                subtitle: '1.200 km lagi',
              ),
            ),
          ),
        ),
        // Chip kanan bawah
        Positioned(
          right: 0,
          bottom: 70 + s * 0.06,
          child: _reveal(
            _step(0.65, 0.95),
            AnimatedBuilder(
              animation: _loop,
              builder: (_, c) => Transform.translate(
                offset: Offset(0, math.sin(_loop.value * 2 * math.pi + 4) * 5),
                child: c,
              ),
              child: const _GlassChip(
                icon: Icons.local_gas_station_outlined,
                title: 'Efisiensi BBM',
                subtitle: '14,8 km/L',
              ),
            ),
          ),
        ),
        // Odometer berjalan
        Positioned(
          bottom: 0,
          child: _reveal(
            _step(0.55, 0.85),
            AnimatedBuilder(
              animation: _odo,
              builder: (_, _) {
                final v = Curves.easeOutCubic.transform(_odo.value);
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.speed, size: 18),
                      const SizedBox(width: 8),
                      Text(
                        formatKm((48250 * v).round()),
                        style: const TextStyle(
                          fontWeight: FontWeight.w500,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _GlassChip extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  const _GlassChip({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 6, 18, 6),
      decoration: BoxDecoration(
        color: const Color(0xFF16161A).withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(40),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: AppColors.surfaceHigh,
            child: Icon(icon, size: 22),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RoadPainter extends CustomPainter {
  final double t; // 0..1 berulang
  _RoadPainter(this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.10)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    const dash = 34.0, gap = 30.0, period = dash + gap;
    for (final (y, speed, alpha) in [(14.0, 1.0, 0.10), (36.0, 1.6, 0.07)]) {
      paint.color = Colors.white.withValues(alpha: alpha);
      final shift = (t * period * speed) % period;
      for (var x = -period + shift; x < size.width; x += period) {
        canvas.drawLine(Offset(x, y), Offset(x + dash, y), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_RoadPainter old) => old.t != t;
}

/// Tombol geser: tarik bulatan putih ke kanan untuk memulai.
class _SlideToStart extends StatefulWidget {
  final VoidCallback onComplete;
  final VoidCallback onReplay;
  const _SlideToStart({required this.onComplete, required this.onReplay});

  @override
  State<_SlideToStart> createState() => _SlideToStartState();
}

class _SlideToStartState extends State<_SlideToStart>
    with TickerProviderStateMixin {
  static const _knob = 58.0;
  static const _height = 66.0;
  double _dx = 0;
  bool _done = false;
  late final AnimationController _back = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  );
  late final AnimationController _hint = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void dispose() {
    _back.dispose();
    _hint.dispose();
    super.dispose();
  }

  void _snapBack() {
    final from = _dx;
    final a = Tween<double>(
      begin: from,
      end: 0,
    ).animate(CurvedAnimation(parent: _back, curve: Curves.easeOutBack));
    void tick() => setState(() => _dx = a.value);
    a.addListener(tick);
    _back.forward(from: 0).whenComplete(() => a.removeListener(tick));
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        GestureDetector(
          onTap: widget.onReplay,
          child: Semantics(
            button: true,
            label: 'Ulangi animasi',
            child: Container(
              width: _height,
              height: _height,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
              ),
              child: const Icon(Icons.replay, size: 22),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: LayoutBuilder(
            builder: (context, c) {
              final maxDx = c.maxWidth - _knob - 8;
              final progress = maxDx <= 0 ? 0.0 : (_dx / maxDx).clamp(0.0, 1.0);
              return Container(
                height: _height,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(_height / 2),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.25),
                  ),
                ),
                child: Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    // Isi yang tersapu mengikuti bulatan
                    Positioned.fill(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          width: _dx + _knob + 8,
                          height: _height,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(_height / 2),
                            color: Colors.white.withValues(alpha: 0.10),
                          ),
                        ),
                      ),
                    ),
                    Center(
                      child: Opacity(
                        opacity: 1 - progress,
                        child: const Padding(
                          padding: EdgeInsets.only(left: 40),
                          child: Text(
                            'Mulai',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        ),
                      ),
                    ),
                    // Panah petunjuk
                    Positioned(
                      right: 16,
                      child: Opacity(
                        opacity: 1 - progress,
                        child: AnimatedBuilder(
                          animation: _hint,
                          builder: (_, _) => Row(
                            children: [
                              for (var i = 0; i < 3; i++)
                                Icon(
                                  Icons.chevron_right,
                                  size: 20,
                                  color: Colors.white.withValues(
                                    alpha:
                                        0.25 +
                                        0.6 *
                                            math.max(
                                              0,
                                              math.sin(
                                                (_hint.value * 2 - i * 0.25) *
                                                    math.pi,
                                              ),
                                            ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 4 + _dx,
                      child: GestureDetector(
                        onHorizontalDragUpdate: (d) {
                          if (_done) return;
                          setState(
                            () => _dx = (_dx + d.delta.dx).clamp(0.0, maxDx),
                          );
                        },
                        onHorizontalDragEnd: (_) {
                          if (_done) return;
                          if (_dx >= maxDx * 0.8) {
                            setState(() {
                              _dx = maxDx;
                              _done = true;
                            });
                            widget.onComplete();
                          } else {
                            _snapBack();
                          }
                        },
                        child: Semantics(
                          button: true,
                          label: 'Geser untuk mulai',
                          onTap: widget.onComplete,
                          child: Container(
                            width: _knob,
                            height: _knob,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white,
                            ),
                            child: const Icon(
                              Icons.play_arrow_rounded,
                              color: AppColors.onAccent,
                              size: 28,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Pengganti tombol geser pada pembukaan berikutnya: bar loading tipis.
class _LoadingBar extends StatefulWidget {
  final Duration duration;
  const _LoadingBar({required this.duration});

  @override
  State<_LoadingBar> createState() => _LoadingBarState();
}

class _LoadingBarState extends State<_LoadingBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: widget.duration,
  )..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 66,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedBuilder(
            animation: _c,
            builder: (_, _) => Text(
              'Menyiapkan JejakKM${'.' * (1 + (_c.value * 9).floor() % 3)}',
              style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
            ),
          ),
          const SizedBox(height: 10),
          AnimatedBuilder(
            animation: _c,
            builder: (_, _) => ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: Curves.easeInOut.transform(_c.value),
                minHeight: 4,
                backgroundColor: Colors.white.withValues(alpha: 0.10),
                valueColor: const AlwaysStoppedAnimation(Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
