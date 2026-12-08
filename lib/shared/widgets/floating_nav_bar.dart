import 'package:material_ui/material_ui.dart';

// Warna nav bar dipatenkan agar tampilannya tidak berubah saat tema aplikasi
// berganti.
const _navSurfaceHigh = Color(0xFF1F252E);
const _navBorder = Color(0xFF2A313B);
const _navText = Color(0xFFF2F5F9);
const _navAccent = Color(0xFF4A9BDC);

class NavItem {
  final IconData icon;
  final String label;
  const NavItem(this.icon, this.label);
}

/// Bottom nav: 4 tombol bulat + tombol aksi tengah yang menonjol
/// (mengikuti pola referensi UI).
class FloatingNavBar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onSelect;
  final VoidCallback onCenterTap;

  const FloatingNavBar({
    super.key,
    required this.index,
    required this.onSelect,
    required this.onCenterTap,
  });

  static const items = [
    NavItem(Icons.home_outlined, 'Beranda'),
    NavItem(Icons.directions_car_outlined, 'Garasi'),
    NavItem(Icons.history, 'Riwayat'),
    NavItem(Icons.settings_outlined, 'Pengaturan'),
  ];

  Widget _button(int i) {
    final selected = index == i;
    return Semantics(
      button: true,
      selected: selected,
      label: items[i].label,
      child: GestureDetector(
        onTap: () => onSelect(i),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: selected ? Colors.white : _navSurfaceHigh,
          ),
          child: Icon(items[i].icon,
              color: selected ? _navAccent : _navText),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return SizedBox(
      height: 92 + bottom,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomCenter,
        children: [
          Container(
            height: 72 + bottom,
            padding: EdgeInsets.fromLTRB(20, 0, 20, bottom),
            decoration: BoxDecoration(
              color: const Color(0xFF12161C),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(32)),
              border: Border.all(color: _navBorder),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _button(0),
                _button(1),
                const SizedBox(width: 64),
                _button(2),
                _button(3),
              ],
            ),
          ),
          Positioned(
            top: 0,
            child: Semantics(
              button: true,
              label: 'Tambah catatan',
              child: GestureDetector(
                onTap: onCenterTap,
                child: Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _navAccent,
                    boxShadow: [
                      BoxShadow(
                        color: _navAccent.withValues(alpha: 0.5),
                        blurRadius: 22,
                      ),
                    ],
                  ),
                  child: const Icon(Icons.add, size: 34, color: Colors.white),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
