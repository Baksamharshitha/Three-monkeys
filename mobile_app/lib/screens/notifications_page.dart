import 'package:flutter/material.dart';

import '../models/kitchen_models.dart';
import '../services/kitchen_store.dart';
import '../theme/app_theme.dart';
import '../widgets/curved_blue_header.dart';

class NotificationsPage extends StatefulWidget {
  final KitchenStore store;

  const NotificationsPage({super.key, required this.store});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  KitchenStore get store => widget.store;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) store.markNotificationsRead();
    });
  }

  IconData _iconForType(String type) {
    final t = type.toLowerCase();
    if (t.contains('delivery') || t.contains('dispatch')) {
      return Icons.delivery_dining_rounded;
    }
    if (t.contains('hold') || t.contains('pause')) {
      return Icons.pause_circle_outline_rounded;
    }
    if (t.contains('sub') || t.contains('plan') || t.contains('pay')) {
      return Icons.verified_rounded;
    }
    if (t.contains('addon')) {
      return Icons.add_shopping_cart_rounded;
    }
    return Icons.restaurant_menu_rounded;
  }

  Color _accentForType(String type) {
    final t = type.toLowerCase();
    if (t.contains('delivery') || t.contains('dispatch')) {
      return AppColors.vegGreen;
    }
    if (t.contains('hold') || t.contains('pause')) {
      return AppColors.brightBlue;
    }
    if (t.contains('sub') || t.contains('plan') || t.contains('pay')) {
      return AppColors.amberDark;
    }
    return AppColors.royalBlue;
  }

  Color _tintBgForType(String type) {
    final t = type.toLowerCase();
    if (t.contains('delivery') || t.contains('dispatch')) {
      return AppColors.vegGreenBg;
    }
    if (t.contains('hold') || t.contains('pause')) {
      return AppColors.skyLight;
    }
    if (t.contains('sub') || t.contains('plan') || t.contains('pay')) {
      return AppColors.amberLight;
    }
    return AppColors.skyLight;
  }

  String _labelForType(String type) {
    final t = type.toLowerCase();
    if (t.contains('delivery') || t.contains('dispatch')) return 'Delivery Update';
    if (t.contains('hold') || t.contains('pause')) return 'Meal Hold';
    if (t.contains('sub') || t.contains('plan') || t.contains('pay')) return 'Plan Update';
    if (t.contains('addon')) return 'Add-Ons';
    return 'Kitchen Menu';
  }

  String _formatTimestamp(String raw) {
    if (raw.length >= 16) {
      return raw.substring(11, 16);
    }
    return raw;
  }

  Future<void> _clearAll() async {
    final ids = store.notifications.map((n) => n.id).toList();
    for (final id in ids) {
      await store.deleteNotification(id);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.creamBg,
      body: Column(
        children: [
          // Curved Royal Blue Top Header matching Three Monkeys pages (no back arrow icon)
          CurvedBlueHeader(
            padding: const EdgeInsets.fromLTRB(22, 16, 18, 30),
            curveDepthFactor: 0.78,
            child: AnimatedBuilder(
              animation: store,
              builder: (context, _) => Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
                    ),
                    child: const Icon(
                      Icons.notifications_active_outlined,
                      color: Color(0xFFFDE68A),
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Notifications',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Daily menu alerts, delivery & plan updates',
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFFD6E5FB),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (store.notifications.isNotEmpty)
                    GestureDetector(
                      onTap: _clearAll,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
                        ),
                        child: const Text(
                          'Clear all',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFFFDE68A),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          Expanded(
            child: AnimatedBuilder(
              animation: store,
              builder: (context, _) {
                if (store.notifications.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 26),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 34),
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: AppColors.border),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.navyDeep.withValues(alpha: 0.05),
                              blurRadius: 18,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 68,
                              height: 68,
                              decoration: const BoxDecoration(
                                color: AppColors.skyLight,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.notifications_none_rounded,
                                color: AppColors.royalBlue,
                                size: 32,
                              ),
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'No notifications right now',
                              style: TextStyle(
                                color: AppColors.navyDeep,
                                fontSize: 16.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Menu pushes, delivery alerts and plan updates will appear here.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 13,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }

                return ListView(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
                  children: [
                    Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: AppColors.skyLight,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.swipe_rounded, size: 17, color: AppColors.royalBlue),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${store.notifications.length} active alert${store.notifications.length == 1 ? '' : 's'} • Swipe left or right to remove',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.navyDeep,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    ...store.notifications.map((KitchenNotification n) {
                      final accent = _accentForType(n.notifType);
                      final tintBg = _tintBgForType(n.notifType);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Dismissible(
                          key: ValueKey('notif_${n.id}'),
                          direction: DismissDirection.horizontal,
                          onDismissed: (_) => store.deleteNotification(n.id),
                          background: _dismissBg(Alignment.centerLeft),
                          secondaryBackground: _dismissBg(Alignment.centerRight),
                          child: Container(
                            padding: const EdgeInsets.all(15),
                            decoration: BoxDecoration(
                              color: AppColors.white,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: AppColors.border),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.navyDeep.withValues(alpha: 0.05),
                                  blurRadius: 14,
                                  offset: const Offset(0, 5),
                                ),
                              ],
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: tintBg,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Icon(
                                    _iconForType(n.notifType),
                                    color: accent,
                                    size: 21,
                                  ),
                                ),
                                const SizedBox(width: 13),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 9,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: tintBg,
                                              borderRadius: BorderRadius.circular(999),
                                            ),
                                            child: Text(
                                              _labelForType(n.notifType),
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w700,
                                                color: accent,
                                              ),
                                            ),
                                          ),
                                          if (n.createdAt.length >= 16) ...[
                                            const SizedBox(width: 8),
                                            Text(
                                              _formatTimestamp(n.createdAt),
                                              style: const TextStyle(
                                                fontSize: 11.5,
                                                color: AppColors.textSecondary,
                                              ),
                                            ),
                                          ],
                                          const Spacer(),
                                          GestureDetector(
                                            onTap: () => store.deleteNotification(n.id),
                                            child: Container(
                                              width: 26,
                                              height: 26,
                                              decoration: BoxDecoration(
                                                color: AppColors.creamBg,
                                                shape: BoxShape.circle,
                                                border: Border.all(color: AppColors.border),
                                              ),
                                              child: const Icon(
                                                Icons.close_rounded,
                                                size: 14,
                                                color: AppColors.textSecondary,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        n.title,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14.5,
                                          color: AppColors.navyDeep,
                                          height: 1.25,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        n.body,
                                        style: const TextStyle(
                                          color: AppColors.textSecondary,
                                          fontSize: 13,
                                          height: 1.42,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _dismissBg(Alignment alignment) {
    return Container(
      alignment: alignment,
      padding: const EdgeInsets.symmetric(horizontal: 22),
      decoration: BoxDecoration(
        color: AppColors.nonVegRedBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.nonVegRed.withValues(alpha: 0.3)),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.delete_outline_rounded, color: AppColors.nonVegRed, size: 20),
          SizedBox(width: 6),
          Text(
            'Remove',
            style: TextStyle(
              color: AppColors.nonVegRed,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}
