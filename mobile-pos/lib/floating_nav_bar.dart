import 'package:flutter/material.dart';
import 'brand_colors.dart';
import 'offline_store.dart';

enum AppNavTab { pos, expense, reconciliation, history, settings }

class FloatingNavBar extends StatelessWidget {
  final AppNavTab? currentTab;
  final ValueChanged<AppNavTab> onTabSelected;

  const FloatingNavBar({
    super.key,
    required this.currentTab,
    required this.onTabSelected,
  });

  static const _items = [
    (tab: AppNavTab.pos, icon: Icons.storefront_rounded, label: 'Kasir'),
    (
      tab: AppNavTab.expense,
      icon: Icons.account_balance_wallet_rounded,
      label: 'Biaya',
    ),
    (
      tab: AppNavTab.reconciliation,
      icon: Icons.fact_check_rounded,
      label: 'Tutup Kas',
    ),
    (
      tab: AppNavTab.history,
      icon: Icons.receipt_long_rounded,
      label: 'Riwayat',
    ),
    (tab: AppNavTab.settings, icon: Icons.tune_rounded, label: 'Setting'),
  ];

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.viewInsetsOf(context).bottom > 0) {
      return const SizedBox.shrink();
    }

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Container(
          height: 64,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: kBrandBlue.withValues(alpha: 0.14)),
            boxShadow: [
              BoxShadow(
                color: kBrandBlueDeep.withValues(alpha: 0.14),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: ValueListenableBuilder<bool>(
            valueListenable: OfflineStore.hasUnreadChangelog,
            builder: (context, hasUnreadUpdate, _) {
              return Row(
                children: _items.map((item) {
                  final isActive = item.tab == currentTab;
                  final color =
                      isActive ? kBrandBlue : Colors.blueGrey.shade500;
                  final showDot =
                      item.tab == AppNavTab.settings && hasUnreadUpdate;

                  return Expanded(
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(22),
                        onTap: () => onTabSelected(item.tab),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: isActive
                                ? kBrandBlue.withValues(alpha: 0.12)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(22),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Icon(item.icon, size: 22, color: color),
                                  if (showDot)
                                    Positioned(
                                      top: -2,
                                      right: -4,
                                      child: Container(
                                        width: 9,
                                        height: 9,
                                        decoration: BoxDecoration(
                                          color: Colors.redAccent,
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: Colors.white,
                                            width: 1.5,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  item.label,
                                  maxLines: 1,
                                  softWrap: false,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: isActive
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: color,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ),
      ),
    );
  }
}
