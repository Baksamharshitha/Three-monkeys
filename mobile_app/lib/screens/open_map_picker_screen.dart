import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../services/kitchen_store.dart';
import '../theme/app_theme.dart';

class MapLocationResult {
  final String address;
  final String landmark;
  final String pincode;
  final double latitude;
  final double longitude;
  final double distanceKm;

  const MapLocationResult({
    required this.address,
    required this.landmark,
    required this.pincode,
    required this.latitude,
    required this.longitude,
    required this.distanceKm,
  });
}

class OpenMapPickerScreen extends StatefulWidget {
  final KitchenStore store;
  final double? initialLat;
  final double? initialLng;
  final String? initialAddress;

  const OpenMapPickerScreen({
    super.key,
    required this.store,
    this.initialLat,
    this.initialLng,
    this.initialAddress,
  });

  @override
  State<OpenMapPickerScreen> createState() => _OpenMapPickerScreenState();
}

class _OpenMapPickerScreenState extends State<OpenMapPickerScreen> {
  final MapController _mapCtrl = MapController();
  final TextEditingController _searchCtrl = TextEditingController();

  late LatLng _selectedPoint;
  late String _address;
  String _landmark = '';
  String _pincode = '';
  double _distanceKm = 0.0;
  bool _resolving = false;
  bool _searching = false;
  List<Map<String, dynamic>> _searchResults = [];
  Timer? _searchDebounce;
  int _searchReqSeq = 0;

  LatLng get _kitchenPoint => LatLng(
        widget.store.liveKitchenLat,
        widget.store.liveKitchenLng,
      );

  @override
  void initState() {
    super.initState();
    _selectedPoint = LatLng(
      widget.initialLat ?? widget.store.liveKitchenLat,
      widget.initialLng ?? widget.store.liveKitchenLng,
    );
    _address = (widget.initialAddress?.trim().isNotEmpty == true)
        ? widget.initialAddress!.trim()
        : widget.store.liveKitchenAddress;
    _distanceKm = widget.store.distanceKmForLiveZone(
      _selectedPoint.latitude,
      _selectedPoint.longitude,
    );
    if (widget.initialLat == null) {
      _resolveAddress(_selectedPoint.latitude, _selectedPoint.longitude);
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onSearchChanged(String raw) {
    _searchDebounce?.cancel();
    final q = raw.trim();
    if (q.length < 2) {
      setState(() {
        _searchResults = [];
        _searching = false;
      });
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 300), _runSearch);
  }

  bool get _withinZone =>
      !widget.store.liveRestrictionEnabled ||
      _distanceKm <= widget.store.liveDeliveryRadiusKm;

  Future<void> _resolveAddress(double lat, double lng) async {
    final dist = widget.store.distanceKmForLiveZone(lat, lng);
    setState(() {
      _selectedPoint = LatLng(lat, lng);
      _distanceKm = dist;
      _resolving = true;
    });
    final res = await widget.store.reverseOpenMaps(lat, lng);
    if (!mounted) return;
    setState(() {
      _address = (res['address'] ?? _address).toString();
      _landmark = (res['landmark'] ?? '').toString();
      _pincode = (res['pincode'] ?? '').toString();
      final d = (res['distance_km'] as num?)?.toDouble();
      if (d != null) _distanceKm = d;
      _resolving = false;
    });
  }

  Future<void> _runSearch() async {
    final q = _searchCtrl.text.trim();
    if (q.length < 2) {
      setState(() => _searchResults = []);
      return;
    }
    final reqId = ++_searchReqSeq;
    setState(() => _searching = true);
    final items = await widget.store.searchOpenMaps(q);
    if (!mounted || reqId != _searchReqSeq) return;
    setState(() {
      _searchResults = items;
      _searching = false;
    });
  }

  void _pickSearchResult(Map<String, dynamic> item) {
    final lat = (item['latitude'] as num?)?.toDouble() ?? widget.store.liveKitchenLat;
    final lng = (item['longitude'] as num?)?.toDouble() ?? widget.store.liveKitchenLng;
    final dist = (item['distance_km'] as num?)?.toDouble() ??
        widget.store.distanceKmForLiveZone(lat, lng);
    setState(() {
      _searchResults = [];
      _selectedPoint = LatLng(lat, lng);
      _distanceKm = dist;
      _address = (item['address'] ?? item['display_name'] ?? '').toString();
      _landmark = (item['landmark'] ?? '').toString();
      _pincode = (item['pincode'] ?? '').toString();
    });
    _mapCtrl.move(_selectedPoint, 15.0);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.creamBg,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: AppColors.navyDeep,
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Select Delivery Location',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
            ),
            Text(
              'Madhapur Kitchen • ${widget.store.liveDeliveryRadiusKm.toStringAsFixed(0)} km Delivery Radius',
              style: const TextStyle(fontSize: 11.5, color: Color(0xFFFDE68A)),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Center on Madhapur Kitchen',
            onPressed: () {
              _mapCtrl.move(_kitchenPoint, 13.0);
              _resolveAddress(_kitchenPoint.latitude, _kitchenPoint.longitude);
            },
            icon: const Icon(Icons.my_location_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          // Search Bar on OpenStreetMap
          Container(
            color: AppColors.white,
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    textInputAction: TextInputAction.search,
                    onChanged: _onSearchChanged,
                    onSubmitted: (_) => _runSearch(),
                    decoration: InputDecoration(
                      hintText: 'Type area, street or landmark in Hyderabad...',
                      hintStyle: const TextStyle(fontSize: 13),
                      prefixIcon: const Icon(Icons.search_rounded, size: 20),
                      suffixIcon: _searchCtrl.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.close_rounded, size: 18),
                              onPressed: () {
                                _searchDebounce?.cancel();
                                _searchCtrl.clear();
                                setState(() {
                                  _searchResults = [];
                                  _searching = false;
                                });
                              },
                            )
                          : null,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.royalBlue,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: _searching ? null : _runSearch,
                  child: _searching
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                      : const Text('Find', style: TextStyle(fontSize: 13)),
                ),
              ],
            ),
          ),

          if (_searchResults.isNotEmpty)
            Container(
              constraints: const BoxConstraints(maxHeight: 190),
              color: AppColors.white,
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: _searchResults.length,
                separatorBuilder: (_, _) => const Divider(height: 1, color: AppColors.border),
                itemBuilder: (_, i) {
                  final item = _searchResults[i];
                  final d = (item['distance_km'] as num?)?.toDouble() ?? 0.0;
                  final ok = item['within_zone'] == true;
                  return ListTile(
                    dense: true,
                    onTap: () => _pickSearchResult(item),
                    leading: Icon(
                      Icons.location_on_rounded,
                      color: ok ? AppColors.royalBlue : AppColors.nonVegRed,
                    ),
                    title: Text(
                      (item['display_name'] ?? '').toString(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
                    ),
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: ok ? AppColors.skyLight : AppColors.nonVegRedBg,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        ok ? '${d.toStringAsFixed(1)} km' : '${d.toStringAsFixed(1)} km • Soon',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: ok ? AppColors.royalBlue : AppColors.nonVegRed,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

          // OpenStreetMap Canvas with 6 km Madhapur Circle
          Expanded(
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapCtrl,
                  options: MapOptions(
                    initialCenter: _selectedPoint,
                    initialZoom: 13.0,
                    onTap: (_, latLng) => _resolveAddress(latLng.latitude, latLng.longitude),
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.threemonkeys.three_monkeys',
                    ),
                    CircleLayer(
                      circles: [
                        CircleMarker(
                          point: _kitchenPoint,
                          radius: widget.store.liveDeliveryRadiusKm * 1000,
                          useRadiusInMeter: true,
                          color: AppColors.royalBlue.withValues(alpha: 0.11),
                          borderColor: AppColors.royalBlue,
                          borderStrokeWidth: 2,
                        ),
                      ],
                    ),
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: _kitchenPoint,
                          width: 44,
                          height: 44,
                          child: Container(
                            decoration: BoxDecoration(
                              color: AppColors.ctaOrange,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2.5),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.28),
                                  blurRadius: 8,
                                ),
                              ],
                            ),
                            child: const Icon(Icons.restaurant_rounded, color: Colors.white, size: 20),
                          ),
                        ),
                        Marker(
                          point: _selectedPoint,
                          width: 46,
                          height: 46,
                          alignment: Alignment.topCenter,
                          child: Icon(
                            Icons.location_on_rounded,
                            size: 44,
                            color: _withinZone ? AppColors.navyDeep : AppColors.nonVegRed,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                Positioned(
                  top: 10,
                  left: 12,
                  right: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.94),
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: [
                        BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 8),
                      ],
                    ),
                    child: const Text(
                      'Tap anywhere on Map to pin your delivery spot (within blue 6 km circle)',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: AppColors.navyDeep),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Bottom Confirmation Card
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 22),
            decoration: const BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              boxShadow: [
                BoxShadow(color: Color(0x1806234F), blurRadius: 16, offset: Offset(0, -4)),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: _withinZone ? const Color(0xFFE8F6EE) : AppColors.nonVegRedBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _withinZone
                          ? const Color(0xFF15803D).withValues(alpha: 0.3)
                          : AppColors.nonVegRed.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Text(
                    _withinZone
                        ? 'Within ${widget.store.liveDeliveryRadiusKm.toStringAsFixed(0)} km delivery zone (${_distanceKm.toStringAsFixed(2)} km from kitchen)'
                        : widget.store.comingSoonMessageForLiveZone(_distanceKm),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: _withinZone ? const Color(0xFF15803D) : AppColors.nonVegRed,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  _resolving ? 'Resolving address from Map...' : _address,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.navyDeep,
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 48,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: _withinZone ? AppColors.royalBlue : Colors.grey.shade400,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                    ),
                    onPressed: (_withinZone && !_resolving)
                        ? () {
                            Navigator.of(context).pop(
                              MapLocationResult(
                                address: _address,
                                landmark: _landmark,
                                pincode: _pincode,
                                latitude: _selectedPoint.latitude,
                                longitude: _selectedPoint.longitude,
                                distanceKm: _distanceKm,
                              ),
                            );
                          }
                        : null,
                    child: Text(
                      _withinZone
                          ? 'Confirm Delivery Location (${_distanceKm.toStringAsFixed(2)} km)'
                          : 'Coming Soon to Your Place (> 6 km)',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
