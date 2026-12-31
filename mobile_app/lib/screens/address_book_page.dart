import 'package:flutter/material.dart';

import '../services/kitchen_store.dart';
import '../theme/app_theme.dart';
import '../widgets/curved_blue_header.dart';
import 'open_map_picker_screen.dart';

class AddressBookPage extends StatefulWidget {
  final KitchenStore store;

  const AddressBookPage({super.key, required this.store});

  @override
  State<AddressBookPage> createState() => _AddressBookPageState();
}

class _AddressBookPageState extends State<AddressBookPage> {
  KitchenStore get store => widget.store;

  @override
  void initState() {
    super.initState();
    store.fetchSavedAddresses();
  }

  Future<void> _showAddressEditorSheet(
    BuildContext context, {
    bool asNew = false,
  }) async {
    final u = store.user;
    final labelCtrl = TextEditingController(text: asNew ? 'Work' : 'Home');
    final nameCtrl = TextEditingController(text: u?.name ?? '');
    final addrCtrl = TextEditingController(text: asNew ? '' : (u?.address ?? ''));
    final landCtrl = TextEditingController(text: asNew ? '' : (u?.landmark ?? ''));
    final pinCtrl = TextEditingController(text: asNew ? '' : (u?.pincode ?? ''));
    final notesCtrl = TextEditingController(text: u?.dietaryNotes ?? '');
    double? pickedLat = asNew ? null : u?.latitude;
    double? pickedLng = asNew ? null : u?.longitude;
    double? pickedDistKm = asNew ? null : u?.distanceKm;
    String? mapError;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            22,
            18,
            22,
            MediaQuery.of(ctx).viewInsets.bottom + 26,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  asNew ? 'Add New Delivery Address' : 'Edit Delivery Address',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: AppColors.navyDeep,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Delivering within 6 km of Madhapur kitchen (C9XQ+M89, Jai Hind Gandhi Rd).',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.royalBlue,
                      backgroundColor: AppColors.skyLight,
                      side: const BorderSide(color: AppColors.royalBlue),
                      padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: () async {
                      final res = await Navigator.of(ctx).push<MapLocationResult>(
                        MaterialPageRoute(
                          builder: (_) => OpenMapPickerScreen(
                            store: store,
                            initialLat: pickedLat,
                            initialLng: pickedLng,
                            initialAddress: addrCtrl.text.trim(),
                          ),
                        ),
                      );
                      if (res == null) return;
                      setSheetState(() {
                        addrCtrl.text = res.address;
                        if (res.landmark.isNotEmpty) landCtrl.text = res.landmark;
                        if (res.pincode.isNotEmpty) pinCtrl.text = res.pincode;
                        pickedLat = res.latitude;
                        pickedLng = res.longitude;
                        pickedDistKm = res.distanceKm;
                        mapError = null;
                      });
                    },
                    icon: const Icon(Icons.map_outlined, size: 18),
                    label: Text(
                      pickedDistKm == null
                          ? 'Pick Address on Map (6 km Radius)'
                          : 'Pinned ${pickedDistKm!.toStringAsFixed(2)} km from Madhapur (Tap to Change)',
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                if (mapError != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    mapError!,
                    style: const TextStyle(
                      color: AppColors.nonVegRed,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                if (asNew) ...[
                  TextField(
                    controller: labelCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Address Label (Home / Work / Other)',
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Full Name'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: addrCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Delivery Address'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: landCtrl,
                        decoration: const InputDecoration(labelText: 'Landmark'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: pinCtrl,
                        decoration: const InputDecoration(labelText: 'Pincode'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: notesCtrl,
                  decoration: const InputDecoration(labelText: 'Chef / Spice Notes'),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.royalBlue,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                    ),
                    onPressed: () async {
                      if (addrCtrl.text.trim().isEmpty) {
                        setSheetState(() {
                          mapError = 'Please enter or pin your delivery address';
                        });
                        return;
                      }
                      try {
                        if (asNew) {
                          await store.addSavedAddress(
                            label: labelCtrl.text.trim(),
                            name: nameCtrl.text.trim(),
                            address: addrCtrl.text.trim(),
                            landmark: landCtrl.text.trim(),
                            pincode: pinCtrl.text.trim(),
                            dietaryNotes: notesCtrl.text.trim(),
                            latitude: pickedLat,
                            longitude: pickedLng,
                            makeDefault: true,
                          );
                        } else {
                          await store.updateProfile(
                            name: nameCtrl.text.trim(),
                            address: addrCtrl.text.trim(),
                            landmark: landCtrl.text.trim(),
                            pincode: pinCtrl.text.trim(),
                            dietaryNotes: notesCtrl.text.trim(),
                            latitude: pickedLat,
                            longitude: pickedLng,
                          );
                        }
                        if (ctx.mounted) Navigator.pop(ctx, true);
                      } catch (e) {
                        setSheetState(() {
                          mapError = e.toString().replaceFirst('Exception: ', '');
                        });
                      }
                    },
                    child: Text(
                      asNew ? 'Save to Address Book' : 'Save Changes',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(asNew ? 'New address saved to Address Book!' : 'Delivery address updated!'),
          backgroundColor: AppColors.royalBlue,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.creamBg,
      body: AnimatedBuilder(
        animation: store,
        builder: (context, _) {
          final user = store.user;
          final addresses = store.savedAddresses;
          final distKm = user?.distanceKm;
          final outOfZone = distKm != null &&
              store.liveRestrictionEnabled &&
              distKm > store.liveDeliveryRadiusKm;
          final zoneLabel = distKm == null
              ? 'Madhapur Kitchen • ${store.liveDeliveryRadiusKm.toStringAsFixed(0)} km delivery radius'
              : (outOfZone
                  ? store.comingSoonMessageForLiveZone(distKm)
                  : 'Within ${store.liveDeliveryRadiusKm.toStringAsFixed(0)} km zone (${distKm.toStringAsFixed(2)} km from kitchen)');

          return Column(
            children: [
              CurvedBlueHeader(
                padding: const EdgeInsets.fromLTRB(14, 12, 18, 30),
                curveDepthFactor: 0.78,
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(
                        Icons.arrow_back_ios_new_rounded,
                        color: AppColors.white,
                        size: 20,
                      ),
                    ),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Address Book',
                            style: TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w700,
                              color: AppColors.white,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Saved addresses & delivery zone',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFFD6E5FB),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppColors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: AppColors.white.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Text(
                        '${addresses.length} Saved',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFFFDE68A),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
                  children: [
                    // Delivery Location & Zone card (shown inside Address Book only)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: AppColors.skyLight,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(
                                  Icons.location_on_outlined,
                                  color: AppColors.royalBlue,
                                  size: 18,
                                ),
                              ),
                              const SizedBox(width: 9),
                              const Expanded(
                                child: Text(
                                  'Delivery Location & Zone',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.navyDeep,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: () => _showAddressEditorSheet(context),
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  minimumSize: Size.zero,
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                ),
                                child: const Text(
                                  'Edit Active',
                                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            (user?.address.isNotEmpty == true)
                                ? user!.address
                                : 'Tap Add New Address below to pin your location on Map.',
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                            decoration: BoxDecoration(
                              color: outOfZone ? AppColors.nonVegRedBg : const Color(0xFFE8F6EE),
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Text(
                              zoneLabel,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: outOfZone ? AppColors.nonVegRed : const Color(0xFF15803D),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 18),
                    const Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: Text(
                        'SAVED ADDRESSES',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),

                    if (addresses.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: const Text(
                          'No saved addresses yet. Add your first delivery address below.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppColors.textSecondary, fontSize: 13.5),
                        ),
                      )
                    else
                      ...addresses.map((addr) {
                        return Container(
                          margin: const EdgeInsets.only(bottom: 11),
                          padding: const EdgeInsets.all(15),
                          decoration: BoxDecoration(
                            color: addr.isDefault ? const Color(0xFFF3F7FF) : AppColors.white,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: addr.isDefault ? AppColors.royalBlue : AppColors.border,
                              width: addr.isDefault ? 1.5 : 1,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.home_outlined, size: 18, color: AppColors.royalBlue),
                                  const SizedBox(width: 7),
                                  Expanded(
                                    child: Text(
                                      addr.label.isNotEmpty ? addr.label : 'Home',
                                      style: const TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.navyDeep,
                                      ),
                                    ),
                                  ),
                                  if (addr.distanceKm != null)
                                    Padding(
                                      padding: const EdgeInsets.only(right: 6),
                                      child: Text(
                                        '${addr.distanceKm!.toStringAsFixed(2)} km',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ),
                                  if (addr.isDefault)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: AppColors.royalBlue,
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                      child: const Text(
                                        'ACTIVE',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.white,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                addr.address,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.navyDeep,
                                  height: 1.4,
                                ),
                              ),
                              if (addr.landmark.isNotEmpty || addr.pincode.isNotEmpty) ...[
                                const SizedBox(height: 3),
                                Text(
                                  [addr.landmark, addr.pincode].where((s) => s.isNotEmpty).join(' • '),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  if (!addr.isDefault)
                                    OutlinedButton(
                                      onPressed: () async {
                                        try {
                                          await store.selectSavedAddress(addr.id);
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              const SnackBar(
                                                content: Text('Active delivery address switched!'),
                                                backgroundColor: AppColors.royalBlue,
                                              ),
                                            );
                                          }
                                        } catch (e) {
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(
                                                content: Text(e.toString().replaceFirst('Exception: ', '')),
                                                backgroundColor: AppColors.nonVegRed,
                                              ),
                                            );
                                          }
                                        }
                                      },
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: AppColors.royalBlue,
                                        side: const BorderSide(color: AppColors.royalBlue),
                                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                                        minimumSize: Size.zero,
                                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                                      ),
                                      child: const Text(
                                        'Deliver Here',
                                        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                                      ),
                                    ),
                                  const Spacer(),
                                  if (addresses.length > 1)
                                    TextButton(
                                      onPressed: () async {
                                        try {
                                          await store.deleteSavedAddress(addr.id);
                                        } catch (e) {
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(
                                                content: Text(e.toString().replaceFirst('Exception: ', '')),
                                                backgroundColor: AppColors.nonVegRed,
                                              ),
                                            );
                                          }
                                        }
                                      },
                                      style: TextButton.styleFrom(
                                        foregroundColor: AppColors.nonVegRed,
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        minimumSize: Size.zero,
                                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                      ),
                                      child: const Text(
                                        'Remove',
                                        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        );
                      }),
                  ],
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
                  child: SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.royalBlue,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                      ),
                      onPressed: () => _showAddressEditorSheet(context, asNew: true),
                      icon: const Icon(Icons.add_location_alt_outlined, size: 18),
                      label: const Text(
                        'Add New Address (Map)',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
