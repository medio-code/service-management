import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/providers.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/fuel_calculator.dart';
import '../../../../shared/widgets/common.dart';
import '../../../fuel/presentation/add_fuel_log_screen.dart';
import '../../../garage/presentation/add_edit_vehicle_screen.dart';
import '../../../maintenance/presentation/add_service_log_screen.dart';
import '../../../reminders/presentation/add_reminder_screen.dart';
import '../../../maintenance/presentation/history_screen.dart';
import '../../../reminders/presentation/reminder_list_screen.dart';
import '../../../settings/presentation/settings_screen.dart';
import '../widgets/expense_chart_widget.dart';
import '../widgets/upcoming_reminder_card.dart';

String _greeting() {
  final h = DateTime.now().hour;
  if (h < 11) return 'Selamat pagi';
  if (h < 15) return 'Selamat siang';
  if (h < 18) return 'Selamat sore';
  return 'Selamat malam';
}

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(activeVehicleProvider);
    return active.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
      data: (v) => _Body(vehicle: v),
    );
  }
}

class _Body extends ConsumerWidget {
  /// null = belum ada kendaraan; dashboard tetap tampil dengan data kosong.
  final Vehicle? vehicle;
  const _Body({required this.vehicle});

  void _push(BuildContext context, Widget screen) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = vehicle;
    final reminders = v == null
        ? const <Reminder>[]
        : ref.watch(remindersProvider(v.id)).value ?? const <Reminder>[];
    final services = v == null
        ? const <ServiceLog>[]
        : ref.watch(serviceLogsProvider(v.id)).value ?? const <ServiceLog>[];
    final fuels = v == null
        ? const <FuelLog>[]
        : ref.watch(fuelLogsProvider(v.id)).value ?? const <FuelLog>[];
    final avg = v == null
        ? 0.0
        : FuelCalculator.calculateAverageKmPerLiter(
            ref.watch(fuelResultsProvider(v.id)),
          );

    final expenses = computeMonthlyExpenses(services, fuels);
    final thisMonth = expenses.last.total;
    final pending = reminders.where((r) => !r.isCompleted).toList();
    final alertCount = pending
        .where(
          (r) =>
              reminderStatus(r, v!) == ReminderStatus.overdue ||
              reminderStatus(r, v) == ReminderStatus.soon,
        )
        .length;

    // Servis berbasis km terdekat -> progres bar odometer.
    Reminder? nextKm;
    for (final r in pending) {
      if (r.intervalKm == null || r.nextDueOdometer == null) continue;
      if (nextKm == null || r.nextDueOdometer! < nextKm.nextDueOdometer!) {
        nextKm = r;
      }
    }
    double? progress;
    String progressLabel = 'Belum ada pengingat berbasis km';
    if (nextKm != null) {
      final remain = nextKm.nextDueOdometer! - v!.currentOdometer;
      progress = (1 - remain / nextKm.intervalKm!).clamp(0.0, 1.0);
      progressLabel = remain <= 0
          ? '${nextKm.title} · terlewat ${formatKm(-remain)}'
          : '${nextKm.title} · ${formatKm(remain)} lagi';
    }

    // Tanpa kendaraan, aksi apa pun mengarah ke form tambah kendaraan.
    void needVehicle() {
      showSnack(context, 'Tambahkan kendaraan terlebih dahulu');
      _push(context, const AddEditVehicleScreen());
    }

    void withVehicle(Widget Function(Vehicle) screen) =>
        v == null ? needVehicle() : _push(context, screen(v));

    void openReminders() => withVehicle((x) => ReminderListScreen(vehicle: x));

    return ListView(
      padding: EdgeInsets.fromLTRB(
        20,
        MediaQuery.paddingOf(context).top + 16,
        20,
        120,
      ),
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'JEJAKKM',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 6,
                ),
              ),
            ),
            IconSquareButton(
              icon: Icons.notifications_none,
              onTap: openReminders,
              badge: alertCount == 0
                  ? null
                  : CircleAvatar(
                      radius: 10,
                      backgroundColor: AppColors.danger,
                      child: Text(
                        '$alertCount',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Text(
          '${_greeting()},',
          style: const TextStyle(fontSize: 20, color: AppColors.textMuted),
        ),
        const SizedBox(height: 2),
        Text(
          v?.name ?? 'Belum ada kendaraan',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 18),
        _HeroCard(
          vehicle: v,
          onAdd: () => _push(context, const AddEditVehicleScreen()),
        ),
        const SizedBox(height: 12),
        AppCard(
          onTap: () => _push(context, AddEditVehicleScreen(vehicle: v)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: const [
                  Expanded(
                    child: Text(
                      'Odometer',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Icon(Icons.chevron_right, color: AppColors.textMuted),
                ],
              ),
              const Text(
                'Total jarak tempuh tercatat',
                style: TextStyle(color: AppColors.textMuted, fontSize: 12),
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatNumber(v?.currentOdometer ?? 0),
                    style: const TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w300,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Padding(
                    padding: EdgeInsets.only(bottom: 7),
                    child: Text(
                      'km',
                      style: TextStyle(color: AppColors.textMuted),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SegmentBar(progress: progress),
              const SizedBox(height: 8),
              Text(
                progressLabel,
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        AppCard(
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
          child: IntrinsicHeight(
            child: Row(
              children: [
                _Stat(
                  value: avg == 0 ? '-' : formatDecimal(avg),
                  label: 'km/L',
                  caption: 'Efisiensi BBM',
                ),
                const _VDivider(),
                _Stat(
                  value: formatRupiah(thisMonth),
                  label: '',
                  caption: 'Biaya bulan ini',
                ),
                const _VDivider(),
                _Stat(
                  value: '${pending.length}',
                  label: '',
                  caption: 'Pengingat aktif',
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _QuickAction(
              icon: Icons.build_outlined,
              label: 'Servis',
              onTap: () => withVehicle((x) => AddServiceLogScreen(vehicle: x)),
            ),
            _QuickAction(
              icon: Icons.local_gas_station_outlined,
              label: 'BBM',
              onTap: () => withVehicle((x) => AddFuelLogScreen(vehicle: x)),
            ),
            _QuickAction(
              icon: Icons.notifications_active_outlined,
              label: 'Pengingat',
              onTap: () => withVehicle((x) => AddReminderScreen(vehicle: x)),
            ),
            _QuickAction(
              icon: Icons.backup_outlined,
              label: 'Backup',
              onTap: () => _push(context, const SettingsScreen()),
            ),
          ],
        ),
        const SizedBox(height: 16),
        UpcomingReminderCard(
          vehicle: v,
          reminders: reminders,
          onTap: openReminders,
        ),
        const SizedBox(height: 12),
        ExpenseChartWidget(data: expenses),
        const SizedBox(height: 12),
        MenuRow(
          icon: Icons.build_outlined,
          title: 'Riwayat Servis',
          subtitle: 'Lihat catatan servis dan struk',
          onTap: () => _push(context, const HistoryScreen()),
        ),
        const SizedBox(height: 10),
        MenuRow(
          icon: Icons.local_gas_station_outlined,
          title: 'Riwayat BBM',
          subtitle: 'Pengisian dan efisiensi bahan bakar',
          onTap: () =>
              _push(context, const HistoryScreen(initialTab: HistoryTab.fuel)),
        ),
      ],
    );
  }
}

class _HeroCard extends StatelessWidget {
  final Vehicle? vehicle;
  final VoidCallback onAdd;
  const _HeroCard({required this.vehicle, required this.onAdd});

  @override
  Widget build(BuildContext context) {
    final vehicle = this.vehicle;
    if (vehicle == null) return _emptyHero();
    return _photoHero(vehicle);
  }

  /// Kartu kendaraan: foto (mobil lebar, motor tinggi) dengan efek 3D halus,
  /// teks di kiri atas. Keduanya menghadap kiri-depan.
  Widget _photoHero(Vehicle v) {
    final isCar = v.type == VehicleType.car;
    final sub = [
      v.brandModel,
      v.year?.toString(),
    ].whereType<String>().join(' · ');
    final label = [
      VehicleType.label(v.type).toUpperCase(),
      if (v.plateNumber != null) v.plateNumber!,
    ].join(' · ');
    return Container(
      height: 250,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.border),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2B2B2F), Color(0xFF111112)],
        ),
      ),
      child: Stack(
        children: [
          const Positioned.fill(child: _TechBackdrop()),
          if (isCar)
            Positioned(
              left: 0,
              right: 0,
              bottom: 4,
              child: _AnimatedPhoto(
                asset: 'assets/images/hero_car.png',
                label: 'Foto mobil ${v.name}',
              ),
            )
          else
            Positioned(
              right: 10,
              bottom: 6,
              height: 190,
              child: _AnimatedPhoto(
                asset: 'assets/images/hero_motor.png',
                label: 'Foto motor ${v.name}',
                height: 190,
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: isCar ? 190 : 160),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 12,
                      letterSpacing: 2,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    v.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (sub.isNotEmpty)
                    Text(
                      sub,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyHero() {
    return Container(
      height: 190,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.border),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2B2B2F), Color(0xFF111112)],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -10,
            bottom: -6,
            child: Icon(
              Icons.directions_car_filled,
              size: 170,
              color: Colors.white.withValues(alpha: 0.12),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'KENDARAAN',
                  style: TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 12,
                    letterSpacing: 2,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Belum ada\nkendaraan',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                  ),
                ),
                const Spacer(),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                  ),
                  onPressed: onAdd,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Tambah Kendaraan'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Bar bersegmen (seperti indikator baterai pada referensi).
class SegmentBar extends StatelessWidget {
  final double? progress; // null = tidak ada data
  final int segments;
  const SegmentBar({super.key, required this.progress, this.segments = 14});

  @override
  Widget build(BuildContext context) {
    final filled = ((progress ?? 0) * segments).round();
    return Row(
      children: [
        for (var i = 0; i < segments; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          Expanded(
            child: Container(
              height: 22,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(3),
                color: i < filled ? AppColors.accent : AppColors.surfaceHigh,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  final String value;
  final String label;
  final String caption;
  const _Stat({
    required this.value,
    required this.label,
    required this.caption,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label.isEmpty ? caption : '$caption · $label',
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _VDivider extends StatelessWidget {
  const _VDivider();
  @override
  Widget build(BuildContext context) =>
      Container(width: 1, color: AppColors.border);
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            child: Icon(icon, color: AppColors.text),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: 68,
            child: Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

/// Foto kendaraan dengan efek 3D ringan: masuk dari kanan, lalu "bernapas"
/// (putar kecil pada sumbu Y + naik-turun) dengan bayangan di bawahnya.
/// Berhenti bila animasi dimatikan di pengaturan perangkat.
class _AnimatedPhoto extends StatefulWidget {
  final String asset;
  final String label;
  final double? height;
  const _AnimatedPhoto({required this.asset, required this.label, this.height});

  @override
  State<_AnimatedPhoto> createState() => _AnimatedPhotoState();
}

class _AnimatedPhotoState extends State<_AnimatedPhoto>
    with TickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..forward();
  late final AnimationController _idle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 5500),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (reduce) {
      _idle.stop();
      _intro.value = 1;
      _started = false;
    } else if (!_started) {
      _idle.repeat(reverse: true);
      _started = true;
    }
  }

  @override
  void dispose() {
    _intro.dispose();
    _idle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_intro, _idle]),
      builder: (_, _) {
        final enter = Curves.easeOutCubic.transform(_intro.value);
        final t = Curves.easeInOut.transform(_idle.value) - 0.5; // -0.5..0.5
        final transform = Matrix4.identity()
          ..setEntry(3, 2, 0.0014)
          ..rotateY(t * 0.18)
          ..rotateX(0.02);
        return Opacity(
          opacity: enter,
          child: Transform.translate(
            offset: Offset((1 - enter) * 60, -t * 5),
            child: Stack(
              alignment: Alignment.bottomCenter,
              children: [
                // bayangan di tanah
                Positioned(
                  bottom: 0,
                  child: Container(
                    width: 190 + t * 20,
                    height: 12,
                    decoration: BoxDecoration(
                      shape: BoxShape.rectangle,
                      borderRadius: BorderRadius.circular(40),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.55),
                          blurRadius: 14,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                  ),
                ),
                Transform(
                  alignment: Alignment.center,
                  transform: transform,
                  child: Image.asset(
                    widget.asset,
                    cacheWidth: 800,
                    height: widget.height,
                    fit: widget.height == null
                        ? BoxFit.fitWidth
                        : BoxFit.contain,
                    alignment: Alignment.bottomCenter,
                    semanticLabel: widget.label,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Ornamen "tech" di belakang foto kendaraan: grid tipis, cincin HUD putus-putus
/// yang berputar, cincin lantai, braket sudut, garis scan, dan titik data.
/// Statis bila animasi dimatikan di pengaturan perangkat.
class _TechBackdrop extends StatefulWidget {
  const _TechBackdrop();

  @override
  State<_TechBackdrop> createState() => _TechBackdropState();
}

class _TechBackdropState extends State<_TechBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.stop();
      _started = false;
    } else if (!_started) {
      _c.repeat();
      _started = true;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ExcludeSemantics(
        child: RepaintBoundary(child: CustomPaint(painter: _TechPainter(_c))),
      ),
    );
  }
}

class _TechPainter extends CustomPainter {
  final Animation<double> anim;
  _TechPainter(this.anim) : super(repaint: anim);

  @override
  void paint(Canvas canvas, Size size) {
    final t = anim.value;
    Paint line(double a, [double w = 1]) => Paint()
      ..color = Colors.white.withValues(alpha: a)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w;

    // grid tipis, memudar ke bawah
    final grid = line(0.05, 0.6);
    for (double x = 0; x < size.width; x += 28) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (double y = 0; y < size.height; y += 28) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    final c = Offset(size.width * 0.58, size.height * 0.62);

    // glow lembut
    canvas.drawCircle(
      c,
      size.width * 0.42,
      Paint()
        ..shader = RadialGradient(
          colors: [Colors.white.withValues(alpha: 0.10), Colors.transparent],
        ).createShader(Rect.fromCircle(center: c, radius: size.width * 0.42)),
    );

    // cincin lantai (elips) di bawah kendaraan
    for (final k in [0.30, 0.42]) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(c.dx, size.height - 14),
          width: size.width * k * 2,
          height: size.width * k * 0.34,
        ),
        line(0.10 - k * 0.08),
      );
    }

    // cincin HUD putus-putus berputar
    void arcs(double r, int n, double sweep, double rot, double a, double w) {
      final rect = Rect.fromCircle(center: c, radius: r);
      for (var i = 0; i < n; i++) {
        canvas.drawArc(
          rect,
          rot + i * 2 * 3.14159265 / n,
          sweep,
          false,
          line(a, w)..strokeCap = StrokeCap.round,
        );
      }
    }

    const tau = 6.2831853;
    arcs(size.height * 0.46, 4, 0.9, t * tau, 0.22, 1.4);
    arcs(size.height * 0.36, 6, 0.35, -t * tau * 1.5, 0.16, 1);
    canvas.drawCircle(c, size.height * 0.27, line(0.06, 0.8));

    // garis scan vertikal
    final sx = size.width * ((t * 1.4) % 1.0);
    canvas.drawRect(
      Rect.fromLTWH(sx - 24, 0, 24, size.height),
      Paint()
        ..shader = LinearGradient(
          colors: [Colors.transparent, Colors.white.withValues(alpha: 0.07)],
        ).createShader(Rect.fromLTWH(sx - 24, 0, 24, size.height)),
    );
    canvas.drawLine(Offset(sx, 0), Offset(sx, size.height), line(0.10));

    // braket sudut
    final br = line(0.35, 1.6)..strokeCap = StrokeCap.round;
    const m = 10.0, l = 14.0;
    final w = size.width, h = size.height;
    for (final (x, y, dx, dy) in [
      (m, m, 1.0, 1.0),
      (w - m, m, -1.0, 1.0),
      (m, h - m, 1.0, -1.0),
      (w - m, h - m, -1.0, -1.0),
    ]) {
      canvas.drawLine(Offset(x, y), Offset(x + dx * l, y), br);
      canvas.drawLine(Offset(x, y), Offset(x, y + dy * l), br);
    }

    // titik data berkedip
    final dot = Paint()..color = Colors.white;
    final pts = [Offset(w - 34, 34), Offset(w - 52, 34), Offset(w - 70, 34)];
    for (var i = 0; i < pts.length; i++) {
      final blink = 0.25 + 0.75 * (0.5 + 0.5 * _sin(t * tau * 2 - i * 1.2));
      dot.color = Colors.white.withValues(alpha: blink * 0.8);
      canvas.drawCircle(pts[i], 2.4, dot);
    }
    // tick skala di tepi kanan
    for (var i = 0; i < 9; i++) {
      final y = h * 0.3 + i * 8;
      canvas.drawLine(
        Offset(w - 10, y),
        Offset(w - (i.isEven ? 20 : 15), y),
        line(0.18, 1),
      );
    }
  }

  static double _sin(double x) => math.sin(x);

  @override
  bool shouldRepaint(_TechPainter old) => false;
}
