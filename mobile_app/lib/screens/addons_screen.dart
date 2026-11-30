import 'package:flutter/material.dart';
import '../services/kitchen_store.dart';
import '../theme/app_theme.dart';

class AddonsScreen extends StatefulWidget {
  final KitchenStore store;
  final VoidCallback onGoToPlans;

  const AddonsScreen({
    super.key,
    required this.store,
    required this.onGoToPlans,
  });

  @override
  State<AddonsScreen> createState() => _AddonsScreenState();
}

class _AddonsScreenState extends State<AddonsScreen> {
  bool _paying = false;

  String _formatCountdown(int seconds) {
    final h = seconds ~/ 3600;
    final m = (seconds % 3600) ~/ 60;
    final s = seconds % 60;
    return '${h.toString().padLeft(2, '0')}h ${m.toString().padLeft(2, '0')}m ${s.toString().padLeft(2, '0')}s';
  }

  Future<void> _checkoutAddons() async {
    String method = 'UPI';
    final total = widget.store.addonCartTotal;

    final chosen = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 30),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Book & Pay Add-Ons (Before 11:00 AM)',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              const Text(
                'Add-ons are packed hot inside today’s subscription box.',
                style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.creamBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Add-On Total', style: TextStyle(fontWeight: FontWeight.w700)),
                    Text('₹${total.toInt()}',
                        style: const TextStyle(
                            fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.ember)),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              ...['UPI', 'Card'].map(
                (m) => RadioListTile<String>(
                  value: m,
                  groupValue: method,
                  activeColor: AppColors.ember,
                  contentPadding: EdgeInsets.zero,
                  title: Text(m == 'UPI' ? 'UPI Instant Pay' : 'Debit / Credit Card'),
                  onChanged: (v) => setModalState(() => method = v ?? 'UPI'),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.ember,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () => Navigator.pop(ctx, method),
                  child: Text('Pay ₹${total.toInt()} & Book Add-Ons',
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (chosen == null) return;
    setState(() => _paying = true);
    try {
      final order = await widget.store.bookAndPayAddons(chosen);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Add-on booked & paid! Ref: ${order.paymentRef}'),
            backgroundColor: AppColors.vegGreen,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            backgroundColor: AppColors.nonVegRed,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _paying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;

    // STRICT RULE: If user has NO active subscription, do NOT show/allow add-on booking!
    if (!store.hasActiveSubForAddons) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    color: AppColors.emberLight,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Icon(Icons.lock_outline_rounded, size: 34, color: AppColors.ember),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Subscribers-Only Kitchen Add-Ons',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Add-ons (Grilled Chicken, Boiled Eggs, Fresh Fish Cutlet, Whey Shake & Extra Phulkas) are only shown and bookable when you have an active Daily, Weekly, or Monthly subscription.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 13.5, height: 1.45),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.ember,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: widget.onGoToPlans,
                    child: const Text('Choose a Subscription Plan',
                        style: TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final window = store.addonWindow;
    final canOrder = store.canOrderAddons;
    final cartTotal = store.addonCartTotal;

    return Stack(
      children: [
        RefreshIndicator(
          color: AppColors.ember,
          onRefresh: store.fetchAddons,
          child: ListView(
            padding: EdgeInsets.fromLTRB(18, 16, 18, cartTotal > 0 ? 105 : 28),
            children: [
              const Text(
                'Kitchen Add-Ons',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              const Text(
                'Extra protein & homestyle sides packed with your subscription meal.',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
              const SizedBox(height: 14),

              // 11:00 AM Cutoff Window Card
              Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: canOrder ? AppColors.vegGreenBg : AppColors.nonVegRedBg,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: canOrder
                        ? AppColors.vegGreen.withOpacity(0.4)
                        : AppColors.nonVegRed.withOpacity(0.4),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      canOrder ? Icons.timer_outlined : Icons.lock_clock_outlined,
                      color: canOrder ? AppColors.vegGreen : AppColors.nonVegRed,
                      size: 26,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            canOrder
                                ? 'Booking Open • Closes at 11:00 AM'
                                : 'Booking Closed (11:00 AM Cutoff Passed)',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                              color: canOrder ? AppColors.vegGreen : AppColors.nonVegRed,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            canOrder
                                ? 'Time left today: ${_formatCountdown(window.secondsRemaining)}${window.isDemoClock ? ' (Admin Test Clock)' : ''}'
                                : 'Kitchen time is ${window.kitchenTime}. Book & pay tomorrow before 11:00 AM.',
                            style: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              ...store.addons.map((addon) {
                final qty = store.addonCart[addon.id] ?? 0;
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.04),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: AppColors.warmCream,
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Text(
                            addon.nonVegType == 'chicken'
                                ? '🍗'
                                : addon.nonVegType == 'fish'
                                    ? '🐟'
                                    : addon.nonVegType == 'eggs'
                                        ? '🥚'
                                        : '🥗',
                            style: const TextStyle(fontSize: 25),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(addon.name,
                                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                            const SizedBox(height: 2),
                            Text(addon.description,
                                style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Text('₹${addon.price.toInt()}',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                        color: AppColors.emerald)),
                                const SizedBox(width: 10),
                                Text('${addon.proteinG}g pro • ${addon.calories} kcal',
                                    style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textSecondary)),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (!canOrder)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: AppColors.warmSurface,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Text('Closed',
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                        )
                      else if (qty == 0)
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.emerald,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                          ),
                          onPressed: () => store.updateAddonCart(addon.id, 1),
                          child: const Text('Add', style: TextStyle(fontWeight: FontWeight.w800)),
                        )
                      else
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.warmCream,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                constraints: const BoxConstraints(minWidth: 28, minHeight: 30),
                                padding: EdgeInsets.zero,
                                icon: const Icon(Icons.remove, color: AppColors.textPrimary, size: 15),
                                onPressed: () => store.updateAddonCart(addon.id, -1),
                              ),
                              Text('$qty',
                                  style: const TextStyle(
                                      color: AppColors.textPrimary, fontWeight: FontWeight.w800)),
                              IconButton(
                                constraints: const BoxConstraints(minWidth: 28, minHeight: 30),
                                padding: EdgeInsets.zero,
                                icon: const Icon(Icons.add, color: AppColors.emerald, size: 15),
                                onPressed: () => store.updateAddonCart(addon.id, 1),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                );
              }),

              if (store.todayAddonOrders.isNotEmpty) ...[
                const SizedBox(height: 16),
                const Text("Today's Paid Add-On Bookings",
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                const SizedBox(height: 8),
                ...store.todayAddonOrders.map(
                  (o) => Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.vegGreen.withOpacity(0.4)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Paid • ${o.paymentRef}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800, color: AppColors.vegGreen)),
                            Text('₹${o.totalAmount.toInt()}',
                                style: const TextStyle(fontWeight: FontWeight.w800)),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          o.items.map((e) => '${e['quantity']}x ${e['name']}').join(', '),
                          style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (cartTotal > 0 && canOrder)
          Positioned(
            left: 18,
            right: 18,
            bottom: 16,
            child: SizedBox(
              height: 54,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.emerald,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                ),
                onPressed: _paying ? null : _checkoutAddons,
                child: _paying
                    ? const CircularProgressIndicator(color: Colors.white)
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${store.addonCart.values.fold<int>(0, (a, b) => a + b)} Add-On(s)',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            'Checkout ₹${cartTotal.toInt()} →',
                            style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white),
                          ),
                        ],
                      ),
              ),
            ),
          ),
      ],
    );
  }
}
