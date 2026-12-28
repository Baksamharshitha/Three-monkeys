import 'package:flutter/material.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import '../services/kitchen_store.dart';
import '../theme/app_theme.dart';
import '../widgets/curved_blue_header.dart';
import '../widgets/food_serving_animations.dart';

class AddonsScreen extends StatefulWidget {
  final KitchenStore store;
  final VoidCallback onGoToPlans;
  final VoidCallback? onBack;

  const AddonsScreen({
    super.key,
    required this.store,
    required this.onGoToPlans,
    this.onBack,
  });

  @override
  State<AddonsScreen> createState() => _AddonsScreenState();
}

class _AddonsScreenState extends State<AddonsScreen> {
  bool _paying = false;
  Razorpay? _razorpay;
  List<Map<String, dynamic>> _pendingAddonItems = const [];

  @override
  void initState() {
    super.initState();
    try {
      _razorpay = Razorpay()
        ..on(Razorpay.EVENT_PAYMENT_SUCCESS, _handleAddonRzpSuccess)
        ..on(Razorpay.EVENT_PAYMENT_ERROR, _handleAddonRzpError);
    } catch (_) {}
  }

  @override
  void dispose() {
    _razorpay?.clear();
    super.dispose();
  }

  Future<void> _handleAddonRzpSuccess(PaymentSuccessResponse response) async {
    try {
      await widget.store.verifyRazorpayPayment(
        orderId: response.orderId ?? '',
        paymentId: response.paymentId ?? '',
        signature: response.signature ?? '',
        orderType: 'addon',
        items: _pendingAddonItems,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Add-on booked & paid via Razorpay! Ref: ${response.paymentId ?? ''}'),
            backgroundColor: AppColors.royalBlue,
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

  void _handleAddonRzpError(PaymentFailureResponse response) {
    if (!mounted) return;
    setState(() => _paying = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(response.message ?? 'Add-on payment cancelled or failed.'),
        backgroundColor: AppColors.nonVegRed,
      ),
    );
  }

  String _formatCountdown(int seconds) {
    final h = seconds ~/ 3600;
    final m = (seconds % 3600) ~/ 60;
    final s = seconds % 60;
    return '${h.toString().padLeft(2, '0')}h ${m.toString().padLeft(2, '0')}m ${s.toString().padLeft(2, '0')}s';
  }

  Future<void> _checkoutAddons() async {
    try {
      widget.store.ensureUserInZoneOrThrow();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: AppColors.nonVegRed,
        ),
      );
      return;
    }

    final total = widget.store.addonCartTotal;
    final proceed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 16, 22, 30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Book & Pay Add-Ons',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w600,
                color: AppColors.navyDeep,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Booking window: 8:00 AM \u2013 11:00 AM. Packed hot inside your 1:00 PM lunch box.',
              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: AppColors.creamBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Add-On Total',
                    style: TextStyle(fontWeight: FontWeight.w500, color: AppColors.navyDeep),
                  ),
                  Text(
                    '\u20B9${total.toInt()}',
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w600,
                      color: AppColors.royalBlue,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.skyLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                children: [
                  Icon(Icons.verified_user_outlined, size: 17, color: AppColors.royalBlue),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Secured by Razorpay Checkout (UPI, Cards & Netbanking)',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.navyDeep),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.royalBlue,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                ),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(
                  'Pay \u20B9${total.toInt()} with Razorpay',
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    if (proceed != true) return;
    setState(() => _paying = true);
    try {
      final itemsPayload = widget.store.addonCart.entries
          .map((e) => {'addon_id': e.key, 'quantity': e.value})
          .toList();
      _pendingAddonItems = itemsPayload;
      final order = await widget.store.createRazorpayOrder(
        orderType: 'addon',
        items: itemsPayload,
      );
      final u = widget.store.user;
      _razorpay?.open({
        'key': order['key_id'],
        'amount': order['amount'],
        'currency': order['currency'] ?? 'INR',
        'name': 'Three Monkeys Cloud Kitchen',
        'description': 'Kitchen Add-Ons (1:00 PM Lunch)',
        'order_id': order['order_id'],
        'prefill': {
          'name': u?.name ?? '',
          'contact': u?.phone ?? '',
        },
        'theme': {'color': '#0B4394'},
      });
    } catch (e) {
      if (mounted) {
        setState(() => _paying = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            backgroundColor: AppColors.nonVegRed,
          ),
        );
      }
    }
  }

  Widget _buildCurvedTopBanner({bool isOpen = false}) {
    return CurvedBlueHeader(
      padding: const EdgeInsets.fromLTRB(22, 16, 22, 42),
      curveDepthFactor: 0.78,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.onBack != null) ...[
                    GestureDetector(
                      onTap: widget.onBack,
                      child: Container(
                        width: 36,
                        height: 36,
                        margin: const EdgeInsets.only(right: 10),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.arrow_back_ios_new_rounded,
                          color: Colors.white,
                          size: 16,
                        ),
                      ),
                    ),
                  ],
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.24)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isOpen ? Icons.bolt_rounded : Icons.schedule_rounded,
                          size: 13,
                          color: AppColors.amber,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          isOpen ? '8:00 AM \u2013 11:00 AM OPEN' : '8:00 AM \u2013 11:00 AM DAILY',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w500,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const RisingSteamOverlay(width: 34, height: 26, color: Colors.white),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'Kitchen Add-Ons',
            style: TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Extra protein & homestyle sides packed fresh inside your 1:00 PM meal.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.80),
              fontSize: 12.5,
              fontWeight: FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }

  String _resolveImageUrl(String raw) {
    if (raw.startsWith('http://') || raw.startsWith('https://')) return raw;
    if (raw.startsWith('/')) return '${widget.store.serverUrl}$raw';
    return '';
  }

  Widget _addonThumbnail(String imageUrl, String nonVegType) {
    final resolved = _resolveImageUrl(imageUrl);
    if (resolved.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Image.network(
          resolved,
          width: 58,
          height: 58,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _emojiThumbBox(nonVegType),
        ),
      );
    }
    return _emojiThumbBox(nonVegType);
  }

  Widget _emojiThumbBox(String nonVegType) {
    return Container(
      width: 58,
      height: 58,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.skyLight, Color(0xFFDCE8FC)],
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Center(
        child: Text(
          _emojiForType(nonVegType),
          style: const TextStyle(fontSize: 26),
        ),
      ),
    );
  }

  String _emojiForType(String nonVegType) {
    switch (nonVegType) {
      case 'chicken':
        return '\u{1F357}';
      case 'fish':
        return '\u{1F41F}';
      case 'eggs':
        return '\u{1F95A}';
      default:
        return '\u{1F957}';
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;

    if (!store.hasActiveSubForAddons) {
      return ListView(
        padding: EdgeInsets.zero,
        children: [
          _buildCurvedTopBanner(isOpen: false),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
            child: Container(
              padding: const EdgeInsets.all(26),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: AppColors.border),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.navyDeep.withValues(alpha: 0.06),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [AppColors.skyLight, Color(0xFFD5E4FD)],
                      ),
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: const Icon(
                      Icons.lock_outline_rounded,
                      size: 32,
                      color: AppColors.royalBlue,
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Subscribers-Only Kitchen Add-Ons',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 18.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.navyDeep,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Add-ons can be booked only when you have an active Daily, Weekly, or Monthly subscription (between 8:00 AM and 11:00 AM).',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w400,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 22),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.royalBlue,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                      ),
                      onPressed: widget.onGoToPlans,
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'Choose a Subscription Plan',
                            style: TextStyle(fontWeight: FontWeight.w500, fontSize: 14.5),
                          ),
                          SizedBox(width: 8),
                          Icon(Icons.arrow_forward_rounded, size: 17, color: AppColors.amber),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    final window = store.addonWindow;
    final canOrder = store.canOrderAddons;
    final cartTotal = store.addonCartTotal;

    return Stack(
      children: [
        RefreshIndicator(
          color: AppColors.royalBlue,
          onRefresh: store.fetchAddons,
          child: ListView(
            padding: EdgeInsets.fromLTRB(0, 0, 0, cartTotal > 0 ? 105 : 28),
            children: [
              _buildCurvedTopBanner(isOpen: canOrder),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Live Window Status Card (8:00 AM to 11:00 AM)
                    Container(
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: canOrder
                              ? AppColors.royalBlue.withValues(alpha: 0.30)
                              : AppColors.nonVegRed.withValues(alpha: 0.28),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.navyDeep.withValues(alpha: 0.05),
                            blurRadius: 14,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: canOrder ? AppColors.skyLight : AppColors.nonVegRedBg,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              canOrder ? Icons.timer_outlined : Icons.lock_clock_outlined,
                              color: canOrder ? AppColors.royalBlue : AppColors.nonVegRed,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 13),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  canOrder
                                      ? 'Add-On Window Open'
                                      : 'Add-On Window Closed Now',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13.5,
                                    color: canOrder ? AppColors.royalBlue : AppColors.nonVegRed,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  canOrder
                                      ? 'Closes in: ${_formatCountdown(window.secondsRemaining)}'
                                      : 'Available daily between 8:00 AM to 11:00 AM.',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w400,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 18),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Available Sides & Protein',
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.navyDeep,
                          ),
                        ),
                        Text(
                          '${store.addons.length} items',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    ...store.addons.map((addon) {
                      final qty = store.addonCart[addon.id] ?? 0;
                      return PlatedEntrance(
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.white,
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(
                              color: qty > 0 ? AppColors.royalBlue : AppColors.border,
                              width: qty > 0 ? 1.4 : 1,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.navyDeep.withValues(alpha: 0.04),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              _addonThumbnail(addon.imageUrl, addon.nonVegType),
                              const SizedBox(width: 13),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      addon.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 14.5,
                                        color: AppColors.navyDeep,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      addon.description,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w400,
                                        color: AppColors.textSecondary,
                                        height: 1.35,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        Text(
                                          '\u20B9${addon.price.toInt()}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 15,
                                            color: AppColors.royalBlue,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.creamBg,
                                            borderRadius: BorderRadius.circular(999),
                                          ),
                                          child: Text(
                                            '${addon.proteinG}g pro \u2022 ${addon.calories} kcal',
                                            style: const TextStyle(
                                              fontSize: 10.5,
                                              color: AppColors.textSecondary,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              if (canOrder) ...[
                                if (qty == 0)
                                  FilledButton(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: AppColors.royalBlue,
                                      minimumSize: const Size(64, 36),
                                      padding: const EdgeInsets.symmetric(horizontal: 14),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                    ),
                                    onPressed: () => store.updateAddonCart(addon.id, 1),
                                    child: const Text(
                                      'ADD',
                                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
                                    ),
                                  )
                                else
                                  Container(
                                    decoration: BoxDecoration(
                                      color: AppColors.royalBlue,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          visualDensity: VisualDensity.compact,
                                          icon: const Icon(
                                            Icons.remove,
                                            color: Colors.white,
                                            size: 16,
                                          ),
                                          onPressed: () => store.updateAddonCart(addon.id, -1),
                                        ),
                                        AnimatedSwitcher(
                                          duration: const Duration(milliseconds: 180),
                                          transitionBuilder: (c, a) =>
                                              ScaleTransition(scale: a, child: c),
                                          child: Text(
                                            '$qty',
                                            key: ValueKey(qty),
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        IconButton(
                                          visualDensity: VisualDensity.compact,
                                          icon: const Icon(
                                            Icons.add,
                                            color: Colors.white,
                                            size: 16,
                                          ),
                                          onPressed: () => store.updateAddonCart(addon.id, 1),
                                        ),
                                      ],
                                    ),
                                  ),
                              ] else
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: AppColors.creamBg,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(color: AppColors.border),
                                  ),
                                  child: const Text(
                                    'Closed',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (cartTotal > 0 && canOrder)
          Positioned(
            left: 16,
            right: 16,
            bottom: 16,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.navyDeep, AppColors.royalBlue],
                ),
                borderRadius: BorderRadius.circular(22),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.navyDeep.withValues(alpha: 0.25),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '\u20B9${cartTotal.toInt()}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        'Book & pay before 11:00 AM',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.8),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.amber,
                      foregroundColor: AppColors.navyDeep,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                    ),
                    onPressed: _paying ? null : _checkoutAddons,
                    child: _paying
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              color: AppColors.navyDeep,
                              strokeWidth: 2,
                            ),
                          )
                        : const Text(
                            'Pay & Book',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
