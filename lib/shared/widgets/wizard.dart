import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

/// Indikator langkah (lingkaran ikon + garis penghubung + label), mengikuti
/// pola layar "Book a Service" pada referensi.
class StepHeader extends StatelessWidget {
  final List<(IconData, String)> steps;
  final int current;
  const StepHeader({super.key, required this.steps, required this.current});

  @override
  Widget build(BuildContext context) {
    Widget circle(int i) {
      final done = i < current;
      final active = i == current;
      return AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 46,
        height: 46,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: active
              ? AppColors.accent
              : done
                  ? AppColors.surfaceHigh
                  : AppColors.surface,
          border: Border.all(
              color: done ? AppColors.accent : AppColors.border),
        ),
        child: Icon(
          done ? Icons.check : steps[i].$1,
          size: 22,
          color: active
              ? AppColors.onAccent
              : done
                  ? AppColors.accent
                  : AppColors.textMuted,
        ),
      );
    }

    return Column(
      children: [
        Row(
          children: [
            for (var i = 0; i < steps.length; i++) ...[
              circle(i),
              if (i < steps.length - 1)
                Expanded(
                  child: Container(
                    height: 2,
                    color: i < current ? AppColors.accent : AppColors.border,
                  ),
                ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (var i = 0; i < steps.length; i++)
              SizedBox(
                width: 72,
                child: Text(
                  steps[i].$2,
                  textAlign: i == 0
                      ? TextAlign.left
                      : i == steps.length - 1
                          ? TextAlign.right
                          : TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight:
                        i == current ? FontWeight.w600 : FontWeight.w400,
                    color: i <= current ? AppColors.text : AppColors.textMuted,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Kartu pilihan: terpilih = bingkai putih + centang (seperti "Regular
/// Maintenance" pada referensi).
class SelectCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;
  const SelectCard({
    super.key,
    required this.icon,
    required this.title,
    required this.selected,
    required this.onTap,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: title,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? AppColors.accent : AppColors.border,
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.surfaceHigh,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: AppColors.text),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w600)),
                    if (subtitle != null)
                      Text(subtitle!,
                          style: const TextStyle(
                              color: AppColors.textMuted, fontSize: 12)),
                  ],
                ),
              ),
              if (selected)
                const CircleAvatar(
                  radius: 13,
                  backgroundColor: AppColors.accent,
                  child: Icon(Icons.check, size: 16, color: AppColors.onAccent),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Baris ringkasan label -> nilai untuk langkah konfirmasi.
class SummaryRow extends StatelessWidget {
  final String label;
  final String value;
  const SummaryRow({super.key, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(label,
                style: const TextStyle(color: AppColors.textMuted)),
          ),
          Expanded(
            child: Text(value,
                textAlign: TextAlign.right,
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}

/// Kerangka form bertahap: AppBar, indikator langkah, isi, dan tombol
/// Kembali / Lanjut (Simpan di langkah terakhir).
class WizardScaffold extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<(IconData, String)> steps;
  final int current;
  final Widget child;
  final VoidCallback onBack;
  final VoidCallback onNext;
  final bool saving;

  const WizardScaffold({
    super.key,
    required this.title,
    required this.subtitle,
    required this.steps,
    required this.current,
    required this.child,
    required this.onBack,
    required this.onNext,
    this.saving = false,
  });

  @override
  Widget build(BuildContext context) {
    final last = current == steps.length - 1;
    return PopScope(
      canPop: current == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) onBack();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(title),
          leading: BackButton(onPressed: onBack),
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: StepHeader(steps: steps, current: current),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                children: [
                  Text(subtitle,
                      style: const TextStyle(color: AppColors.textMuted)),
                  const SizedBox(height: 10),
                  child,
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: Row(
                  children: [
                    if (current > 0) ...[
                      Expanded(
                        flex: 2,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(54)),
                          onPressed: saving ? null : onBack,
                          child: const Text('Kembali'),
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      flex: 3,
                      child: FilledButton(
                        onPressed: saving ? null : onNext,
                        child: Text(saving
                            ? 'Menyimpan...'
                            : last
                                ? 'Simpan'
                                : 'Lanjut'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
