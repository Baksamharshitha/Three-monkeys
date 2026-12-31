import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../models/kitchen_models.dart';
import '../theme/app_theme.dart';
import 'notification_service.dart';

class NotRegisteredException implements Exception {
  final String message;
  NotRegisteredException(this.message);
  @override
  String toString() => message;
}

class KitchenStore extends ChangeNotifier {
  static const String kitchenAddress =
      'C9XQ+M89, Jai Hind Gandhi Rd, VIP Hills, Jaihind Enclave, Madhapur, Hyderabad, Telangana 500081';
  static const double kitchenLat = 17.454162;
  static const double kitchenLng = 78.388359;
  static const double deliveryRadiusKm = 6.0;

  static double distanceKmFromKitchen(double lat, double lng) {
    const earthRadiusKm = 6371.0;
    final dLat = (lat - kitchenLat) * pi / 180.0;
    final dLon = (lng - kitchenLng) * pi / 180.0;
    final p1 = kitchenLat * pi / 180.0;
    final p2 = lat * pi / 180.0;
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(p1) * cos(p2) * sin(dLon / 2) * sin(dLon / 2);
    return earthRadiusKm * 2 * atan2(sqrt(a), sqrt(1 - a));
  }

  static bool isWithinDeliveryZone(double lat, double lng) =>
      distanceKmFromKitchen(lat, lng) <= deliveryRadiusKm;

  static String comingSoonMessage(double distKm) =>
      "We're coming soon to your place! Currently we deliver only within 6 km of our Madhapur kitchen (selected location is ${distKm.toStringAsFixed(2)} km away).";

  String liveKitchenAddress = kitchenAddress;
  double liveKitchenLat = kitchenLat;
  double liveKitchenLng = kitchenLng;
  double liveDeliveryRadiusKm = deliveryRadiusKm;
  bool liveRestrictionEnabled = true;

  double distanceKmForLiveZone(double lat, double lng) {
    const earthRadiusKm = 6371.0;
    final dLat = (lat - liveKitchenLat) * pi / 180.0;
    final dLon = (lng - liveKitchenLng) * pi / 180.0;
    final p1 = liveKitchenLat * pi / 180.0;
    final p2 = lat * pi / 180.0;
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(p1) * cos(p2) * sin(dLon / 2) * sin(dLon / 2);
    return earthRadiusKm * 2 * atan2(sqrt(a), sqrt(1 - a));
  }

  bool isWithinLiveDeliveryZone(double lat, double lng) =>
      !liveRestrictionEnabled || distanceKmForLiveZone(lat, lng) <= liveDeliveryRadiusKm;

  String comingSoonMessageForLiveZone(double distKm) =>
      "We're coming soon to your place! Currently we deliver only within ${liveDeliveryRadiusKm.toStringAsFixed(liveDeliveryRadiusKm % 1 == 0 ? 0 : 1)} km of our kitchen (selected location is ${distKm.toStringAsFixed(2)} km away).";

  void ensureUserInZoneOrThrow() {
    final u = user;
    if (u == null || !liveRestrictionEnabled) return;
    if (u.latitude != null && u.longitude != null) {
      final dist = distanceKmForLiveZone(u.latitude!, u.longitude!);
      if (dist > liveDeliveryRadiusKm) {
        throw Exception(comingSoonMessageForLiveZone(dist));
      }
    }
  }

  static const String _envApiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '',
  );

  String serverUrl = _envApiBaseUrl.isNotEmpty
      ? _envApiBaseUrl
      : 'http://127.0.0.1:8000';
  bool backendConnected = false;

  String? authToken;
  UserProfile? user;

  // Home selection state
  String selectedCategory = 'veg'; // veg, non_veg, gym_veg, gym_non_veg
  String selectedNonVegType = 'chicken'; // chicken, fish, eggs
  String selectedSlot = 'lunch'; // lunch

  List<DailyMenu> menus = [];
  List<BannerItem> banners = [];
  SubscriptionRecord? activeSubscription;
  List<SubscriptionRecord> subscriptionHistory = [];
  List<SavedAddress> savedAddresses = [];

  bool hasActiveSubForAddons = false;
  bool canOrderAddons = false;
  String addonLockReason = '';
  AddonWindow addonWindow = AddonWindow(
    kitchenTime: '10:00',
    cutoffTime: '11:00',
    isBeforeCutoff: true,
    secondsRemaining: 3600,
    isDemoClock: false,
  );
  List<AddonItem> addons = [];
  List<AddonOrder> todayAddonOrders = [];
  final Map<int, int> addonCart = {};

  List<KitchenNotification> notifications = [];
  int unreadNotifCount = 0;

  // Admin state
  bool adminAuthenticated = false;
  String adminPin = '1234';
  Map<String, dynamic>? adminDashboard;
  List<Map<String, dynamic>> adminUsers = [];
  List<Map<String, dynamic>> adminSubscriptions = [];
  List<Map<String, dynamic>> adminScheduledMenus = [];

  bool isLoading = false;
  String? lastError;

  WebSocketChannel? _wsChannel;
  StreamSubscription? _wsSub;
  Timer? _clockTimer;
  Timer? _pollTimer;
  int _lastSeenNotifId = 0;
  bool _syncingLocalAccount = false;
  final Set<int> _dismissedNotifIds = {};

  // Local offline fallback store
  bool _demoClockEnabled = false;
  String _demoClockTime = '09:30';
  final List<Map<String, dynamic>> _localSubscribers = [];
  final List<AddonOrder> _localAddonOrders = [];

  Map<String, Map<String, double>> pricingMatrix = {
    'veg': {'daily': 149, 'weekly': 949, 'monthly': 3499},
    'non_veg': {'daily': 189, 'weekly': 1199, 'monthly': 4499},
    'gym_veg': {'daily': 199, 'weekly': 1249, 'monthly': 4699},
    'gym_non_veg': {'daily': 239, 'weekly': 1499, 'monthly': 5499},
  };

  double computePlanPrice(String planType, String category, String mealSlot) {
    final base = pricingMatrix[category]?[planType] ?? 949;
    if (mealSlot == 'both') return (base * 1.85).roundToDouble();
    return base;
  }

  Future<void> initialize({bool startTimers = true}) async {
    final prefs = await SharedPreferences.getInstance();
    final defaultServerUrl = _envApiBaseUrl.isNotEmpty
        ? _envApiBaseUrl
        : 'http://127.0.0.1:8000';
    serverUrl = _envApiBaseUrl.isNotEmpty
        ? _envApiBaseUrl
        : (prefs.getString('tm_server_url') ?? defaultServerUrl);
    authToken = prefs.getString('tm_auth_token');
    selectedCategory = prefs.getString('tm_sel_cat') ?? 'veg';
    selectedNonVegType = prefs.getString('tm_sel_nv') ?? 'chicken';
    _lastSeenNotifId = prefs.getInt('tm_last_notif_id') ?? 0;

    final userJson = prefs.getString('tm_user_json');
    if (userJson != null) {
      user = UserProfile.fromJson(jsonDecode(userJson) as Map<String, dynamic>);
      selectedCategory = user!.preferredCategory;
      if (user!.preferredNonVeg != 'none') {
        selectedNonVegType = user!.preferredNonVeg;
      }
    }

    _seedOfflineDefaults();
    await _loadLocalState(prefs);
    if (startTimers) {
      await checkBackendHealth();
      await refreshAll();
      _startTimers();
    }
  }

  void _startTimers() {
    _clockTimer?.cancel();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (addonWindow.isBeforeCutoff && addonWindow.secondsRemaining > 0) {
        addonWindow = AddonWindow(
          kitchenTime: addonWindow.kitchenTime,
          cutoffTime: addonWindow.cutoffTime,
          isBeforeCutoff: addonWindow.secondsRemaining > 1,
          secondsRemaining: max(0, addonWindow.secondsRemaining - 1),
          isDemoClock: addonWindow.isDemoClock,
        );
        notifyListeners();
      }
    });

    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 12), (_) async {
      if (user != null && (!backendConnected || (authToken?.startsWith('local_') ?? true))) {
        await checkBackendHealth();
      }
      if (backendConnected) {
        await fetchBanners();
      }
      if (authToken != null) {
        await fetchNotifications(triggerBannerOnNew: true);
      }
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _pollTimer?.cancel();
    _wsSub?.cancel();
    _wsChannel?.sink.close();
    super.dispose();
  }

  static const List<String> _fallbackBackendUrls = [
    if (_envApiBaseUrl != '') _envApiBaseUrl,
    'http://127.0.0.1:8000',
    'http://192.168.29.77:8000',
    'http://10.98.89.130:8000',
  ];

  Future<bool> checkBackendHealth() async {
    final candidates = <String>[
      serverUrl,
      ..._fallbackBackendUrls.where((u) => u != serverUrl),
    ];
    backendConnected = false;
    for (final candidate in candidates) {
      try {
        final res = await http
            .get(Uri.parse('$candidate/api/health'))
            .timeout(const Duration(milliseconds: 3500));
        if (res.statusCode == 200) {
          serverUrl = candidate;
          backendConnected = true;
          break;
        }
      } catch (_) {}
    }
    if (backendConnected) {
      _connectWebSocket();
      await fetchServiceArea();
      await _syncLocalAccountIfNeeded();
    }
    notifyListeners();
    return backendConnected;
  }

  Future<void> _syncLocalAccountIfNeeded() async {
    if (_syncingLocalAccount || !backendConnected || user == null) return;
    if (authToken != null && !authToken!.startsWith('local_')) return;
    if (user!.phone.trim().isEmpty) return;

    _syncingLocalAccount = true;
    try {
      final otpRes = await http.post(
        Uri.parse('$serverUrl/api/auth/request-otp'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'phone': user!.phone, 'mode': 'register'}),
      );
      if (otpRes.statusCode != 200) return;
      final otpBody = jsonDecode(otpRes.body) as Map<String, dynamic>;
      final otp = otpBody['demo_otp']?.toString() ?? '482910';

      final verifyRes = await http.post(
        Uri.parse('$serverUrl/api/auth/verify-otp'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'name': user!.name,
          'phone': user!.phone,
          'address': user!.address,
          'landmark': user!.landmark,
          'pincode': user!.pincode,
          'latitude': ?user!.latitude,
          'longitude': ?user!.longitude,
          'otp': otp,
          'mode': 'register',
          'preferred_category': user!.preferredCategory,
          'preferred_non_veg': user!.preferredNonVeg,
        }),
      );
      if (verifyRes.statusCode != 200) return;
      final verifyBody = jsonDecode(verifyRes.body) as Map<String, dynamic>;
      authToken = verifyBody['token'].toString();
      user = UserProfile.fromJson(verifyBody['user'] as Map<String, dynamic>);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('tm_auth_token', authToken!);
      await prefs.setString('tm_user_json', jsonEncode(user!.toJson()));

      final pendingLocalSub = activeSubscription;
      if (pendingLocalSub != null) {
        final activeRes = await http.get(
          Uri.parse('$serverUrl/api/subscriptions/active'),
          headers: _authHeaders,
        );
        if (activeRes.statusCode == 200) {
          final activeBody = jsonDecode(activeRes.body) as Map<String, dynamic>;
          if (activeBody['active_subscription'] == null) {
            final subRes = await http.post(
              Uri.parse('$serverUrl/api/subscriptions'),
              headers: _authHeaders,
              body: jsonEncode({
                'plan_type': pendingLocalSub.planType,
                'category': pendingLocalSub.category,
                'non_veg_type': pendingLocalSub.nonVegType,
                'meal_slot': pendingLocalSub.mealSlot,
                'start_date': pendingLocalSub.startDate,
                'payment_method': pendingLocalSub.paymentMethod,
              }),
            );
            if (subRes.statusCode == 200) {
              final subBody = jsonDecode(subRes.body) as Map<String, dynamic>;
              activeSubscription = SubscriptionRecord.fromJson(
                subBody['subscription'] as Map<String, dynamic>,
              );
              for (final holdDate in pendingLocalSub.heldDates) {
                try {
                  final holdRes = await http.post(
                    Uri.parse('$serverUrl/api/subscriptions/${activeSubscription!.id}/hold'),
                    headers: _authHeaders,
                    body: jsonEncode({
                      'hold_date': holdDate,
                      'reason': 'Synced customer hold',
                    }),
                  );
                  if (holdRes.statusCode == 200) {
                    final holdBody = jsonDecode(holdRes.body) as Map<String, dynamic>;
                    activeSubscription = SubscriptionRecord.fromJson(
                      holdBody['subscription'] as Map<String, dynamic>,
                    );
                  }
                } catch (_) {}
              }
              await _saveLocalState();
            }
          }
        }
      }
    } catch (_) {
    } finally {
      _syncingLocalAccount = false;
    }
  }

  void _connectWebSocket() {
    try {
      _wsSub?.cancel();
      _wsChannel?.sink.close();
      final wsUrl = serverUrl.replaceFirst('http://', 'ws://').replaceFirst('https://', 'wss://');
      _wsChannel = WebSocketChannel.connect(Uri.parse('$wsUrl/ws/notifications'));
      _wsSub = _wsChannel!.stream.listen((event) {
        try {
          final data = jsonDecode(event.toString()) as Map<String, dynamic>;
          final notif = KitchenNotification.fromJson(data);
          _handleIncomingNotification(notif);
          fetchMenu();
          fetchActiveSubscription();
        } catch (_) {}
      }, onError: (_) {});
    } catch (_) {}
  }

  void _handleIncomingNotification(KitchenNotification notif) async {
    if (notifications.any((n) => n.id == notif.id)) return;
    notifications.insert(0, notif);
    unreadNotifCount++;
    if (notif.id > _lastSeenNotifId) {
      _lastSeenNotifId = notif.id;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('tm_last_notif_id', _lastSeenNotifId);
      await NotificationService.instance.showMenuPush(
        id: notif.id,
        title: notif.title,
        body: notif.body,
      );
    }
    notifyListeners();
  }

  Map<String, String> get _authHeaders => {
        'Content-Type': 'application/json',
        if (authToken != null) 'Authorization': 'Bearer $authToken',
      };

  Map<String, String> get _adminHeaders => {
        'Content-Type': 'application/json',
        'X-Admin-Pin': adminPin,
      };

  Future<void> setServerUrl(String url) async {
    serverUrl = url.trim().replaceAll(RegExp(r'/$'), '');
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('tm_server_url', serverUrl);
    await checkBackendHealth();
    await refreshAll();
  }

  Future<void> setMealSelection({String? category, String? nonVegType, String? slot}) async {
    if (category != null) selectedCategory = category;
    if (nonVegType != null) selectedNonVegType = nonVegType;
    if (slot != null) selectedSlot = slot;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('tm_sel_cat', selectedCategory);
    await prefs.setString('tm_sel_nv', selectedNonVegType);
    await fetchMenu();
  }

  String _normalizePhone(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 10) return '+91$digits';
    if (digits.isNotEmpty) return '+$digits';
    return raw.trim();
  }

  Future<String> requestOtp(String phone, {String mode = 'register'}) async {
    lastError = null;
    if (await checkBackendHealth()) {
      final res = await http.post(
        Uri.parse('$serverUrl/api/auth/request-otp'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'phone': phone, 'mode': mode}),
      );
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode == 404) {
        throw NotRegisteredException(
          body['detail']?.toString() ??
              'This mobile number is not registered yet. Please register first.',
        );
      }
      if (res.statusCode != 200) {
        throw Exception(body['detail'] ?? 'Failed to request OTP');
      }
      return body['demo_otp'].toString();
    }
    if (mode == 'login') {
      final prefs = await SharedPreferences.getInstance();
      final existingRaw = prefs.getString('tm_registered_user');
      if (existingRaw == null) {
        throw NotRegisteredException(
          'This mobile number is not registered yet. Please register first.',
        );
      }
      final existingUser = UserProfile.fromJson(jsonDecode(existingRaw) as Map<String, dynamic>);
      if (_normalizePhone(existingUser.phone) != _normalizePhone(phone)) {
        throw NotRegisteredException(
          'This mobile number is not registered yet. Please register first.',
        );
      }
    }
    // Offline fallback OTP
    return '482910';
  }

  Future<List<Map<String, dynamic>>> searchOpenMaps(String query) async {
    final clean = query.trim();
    if (clean.length < 2) return [];
    if (backendConnected) {
      try {
        final res = await http
            .get(Uri.parse('$serverUrl/api/maps/search?q=${Uri.encodeQueryComponent(clean)}'))
            .timeout(const Duration(seconds: 7));
        if (res.statusCode == 200) {
          final body = jsonDecode(res.body) as Map<String, dynamic>;
          return (body['results'] as List<dynamic>? ?? [])
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
        }
      } catch (_) {}
    }
    try {
      final qFull = clean.toLowerCase().contains('hyderabad') ||
              clean.toLowerCase().contains('telangana') ||
              clean.contains('500')
          ? clean
          : '$clean, Hyderabad, Telangana';

      // 1. Try Photon (fast OSM autocomplete)
      final photonUri = Uri.https('photon.komoot.io', '/api/', {
        'q': qFull,
        'lat': '$liveKitchenLat',
        'lon': '$liveKitchenLng',
        'limit': '8',
        'lang': 'en',
      });
      final pRes = await http
          .get(photonUri, headers: {'User-Agent': 'ThreeMonkeysMobile/1.0'})
          .timeout(const Duration(seconds: 6));
      if (pRes.statusCode == 200) {
        final feats =
            (jsonDecode(pRes.body) as Map<String, dynamic>)['features'] as List<dynamic>? ?? [];
        final out = <Map<String, dynamic>>[];
        final seen = <String>{};
        for (final raw in feats) {
          final f = raw as Map<String, dynamic>;
          final coords = (f['geometry'] as Map<String, dynamic>?)?['coordinates'] as List<dynamic>?;
          if (coords == null || coords.length < 2) continue;
          final lng = (coords[0] as num).toDouble();
          final lat = (coords[1] as num).toDouble();
          final props = (f['properties'] as Map<String, dynamic>?) ?? const {};
          final cc = (props['countrycode'] ?? '').toString().toUpperCase();
          if (cc.isNotEmpty && cc != 'IN') continue;
          final rawParts = [
            props['name'],
            props['street'],
            props['locality'] ?? props['district'],
            props['city'] ?? props['county'],
            props['state'],
          ];
          final parts = <String>[];
          for (final p in rawParts) {
            final s = p?.toString().trim() ?? '';
            if (s.isNotEmpty && !parts.contains(s)) parts.add(s);
          }
          final pincode = (props['postcode'] ?? '').toString();
          var disp = parts.isNotEmpty ? parts.join(', ') : clean;
          if (pincode.isNotEmpty && !disp.contains(pincode)) {
            disp = '$disp - $pincode';
          }
          if (!seen.add(disp.toLowerCase())) continue;
          final dist = double.parse(distanceKmForLiveZone(lat, lng).toStringAsFixed(2));
          out.add({
            'display_name': disp,
            'address': disp,
            'landmark': (props['locality'] ?? props['district'] ?? props['street'] ?? '').toString(),
            'pincode': pincode,
            'latitude': lat,
            'longitude': lng,
            'distance_km': dist,
            'within_zone': !liveRestrictionEnabled || dist <= liveDeliveryRadiusKm,
          });
        }
        if (out.isNotEmpty) {
          out.sort((a, b) {
            final wa = a['within_zone'] == true ? 0 : 1;
            final wb = b['within_zone'] == true ? 0 : 1;
            if (wa != wb) return wa.compareTo(wb);
            return ((a['distance_km'] as num).compareTo(b['distance_km'] as num));
          });
          return out.take(7).toList();
        }
      }

      // 2. Fallback to OpenStreetMap Nominatim
      final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
        'q': qFull,
        'format': 'jsonv2',
        'addressdetails': '1',
        'limit': '6',
        'countrycodes': 'in',
        'viewbox': '78.25,17.56,78.52,17.34',
        'bounded': '0',
      });
      final res = await http
          .get(uri, headers: {'User-Agent': 'ThreeMonkeysMobile/1.0'})
          .timeout(const Duration(seconds: 7));
      if (res.statusCode == 200) {
        final list = jsonDecode(res.body) as List<dynamic>;
        return list.map((raw) {
          final m = raw as Map<String, dynamic>;
          final lat = double.tryParse(m['lat']?.toString() ?? '') ?? liveKitchenLat;
          final lng = double.tryParse(m['lon']?.toString() ?? '') ?? liveKitchenLng;
          final dist = double.parse(distanceKmForLiveZone(lat, lng).toStringAsFixed(2));
          final addr = (m['address'] as Map<String, dynamic>?) ?? const {};
          return <String, dynamic>{
            'display_name': m['display_name']?.toString() ?? '',
            'address': m['display_name']?.toString() ?? '',
            'landmark': (addr['suburb'] ?? addr['neighbourhood'] ?? addr['road'] ?? '').toString(),
            'pincode': (addr['postcode'] ?? '').toString(),
            'latitude': lat,
            'longitude': lng,
            'distance_km': dist,
            'within_zone': !liveRestrictionEnabled || dist <= liveDeliveryRadiusKm,
          };
        }).toList();
      }
    } catch (_) {}
    return [];
  }

  Future<Map<String, dynamic>> reverseOpenMaps(double lat, double lng) async {
    final dist = double.parse(distanceKmFromKitchen(lat, lng).toStringAsFixed(2));
    final within = dist <= deliveryRadiusKm;
    if (backendConnected) {
      try {
        final res = await http
            .get(Uri.parse('$serverUrl/api/maps/reverse?lat=$lat&lng=$lng'))
            .timeout(const Duration(seconds: 7));
        if (res.statusCode == 200) {
          return Map<String, dynamic>.from(jsonDecode(res.body) as Map);
        }
      } catch (_) {}
    }
    String address = 'Pinned Location (${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)})';
    String landmark = '';
    String pincode = '';
    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
        'format': 'jsonv2',
        'lat': '$lat',
        'lon': '$lng',
        'addressdetails': '1',
      });
      final res = await http
          .get(uri, headers: {'User-Agent': 'ThreeMonkeysMobile/1.0'})
          .timeout(const Duration(seconds: 7));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final addr = (data['address'] as Map<String, dynamic>?) ?? const {};
        pincode = (addr['postcode'] ?? '').toString();
        landmark = (addr['neighbourhood'] ?? addr['suburb'] ?? addr['road'] ?? '').toString();
        final parts = [
          addr['house_number'],
          addr['road'],
          addr['neighbourhood'] ?? addr['suburb'] ?? addr['village'],
          addr['city'] ?? addr['town'] ?? addr['county'],
        ].where((e) => e != null && e.toString().trim().isNotEmpty).map((e) => e.toString()).toList();
        if (parts.isNotEmpty) {
          address = parts.join(', ') + (pincode.isNotEmpty ? ' - $pincode' : '');
        } else if ((data['display_name'] ?? '').toString().isNotEmpty) {
          address = data['display_name'].toString();
        }
      }
    } catch (_) {}
    return {
      'latitude': lat,
      'longitude': lng,
      'address': address,
      'landmark': landmark,
      'pincode': pincode,
      'distance_km': dist,
      'within_zone': within,
      'message': within ? 'Within 6 km delivery zone ($dist km)' : comingSoonMessage(dist),
    };
  }

  Future<void> verifyOtpAndLogin({
    String name = '',
    required String phone,
    String address = '',
    String landmark = '',
    String pincode = '',
    double? latitude,
    double? longitude,
    required String otp,
    String mode = 'register',
  }) async {
    if (mode == 'register' && latitude != null && longitude != null) {
      final dist = distanceKmForLiveZone(latitude, longitude);
      if (liveRestrictionEnabled && dist > liveDeliveryRadiusKm) {
        throw Exception(comingSoonMessageForLiveZone(dist));
      }
    }
    isLoading = true;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      if (await checkBackendHealth()) {
        final res = await http.post(
          Uri.parse('$serverUrl/api/auth/verify-otp'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'name': name,
            'phone': phone,
            'address': address,
            'landmark': landmark,
            'pincode': pincode,
            'latitude': ?latitude,
            'longitude': ?longitude,
            'otp': otp,
            'mode': mode,
            'preferred_category': selectedCategory,
            'preferred_non_veg': selectedNonVegType,
          }),
        );
        final body = jsonDecode(res.body) as Map<String, dynamic>;
        if (res.statusCode == 404) {
          throw NotRegisteredException(
            body['detail']?.toString() ?? 'Mobile number not registered yet. Please tap Register.',
          );
        }
        if (res.statusCode != 200) {
          throw Exception(body['detail'] ?? 'OTP verification failed');
        }
        authToken = body['token'].toString();
        user = UserProfile.fromJson(body['user'] as Map<String, dynamic>);
      } else {
        if (otp.trim().length < 4) {
          throw Exception('Enter valid 6-digit OTP');
        }
        if (mode == 'login') {
          final existingRaw = prefs.getString('tm_registered_user');
          if (existingRaw == null) {
            throw NotRegisteredException(
              'This mobile number is not registered yet. Please register first.',
            );
          }
          final existingUser = UserProfile.fromJson(jsonDecode(existingRaw) as Map<String, dynamic>);
          if (_normalizePhone(existingUser.phone) != _normalizePhone(phone)) {
            throw NotRegisteredException(
              'This mobile number is not registered yet. Please register first.',
            );
          }
          user = existingUser;
        } else {
          final distKm = (latitude != null && longitude != null)
              ? double.parse(distanceKmFromKitchen(latitude, longitude).toStringAsFixed(2))
              : null;
          user = UserProfile(
            id: 1,
            name: name.trim(),
            phone: phone.trim(),
            address: address.trim(),
            landmark: landmark.trim(),
            pincode: pincode.trim(),
            latitude: latitude,
            longitude: longitude,
            distanceKm: distKm,
            preferredCategory: selectedCategory,
            preferredNonVeg: selectedNonVegType,
          );
          await prefs.setString('tm_registered_user', jsonEncode(user!.toJson()));
        }
        authToken = 'local_${DateTime.now().millisecondsSinceEpoch}';
      }
      await prefs.setString('tm_auth_token', authToken!);
      await prefs.setString('tm_user_json', jsonEncode(user!.toJson()));
      await refreshAll();
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> updateProfile({
    required String name,
    required String address,
    required String landmark,
    required String pincode,
    required String dietaryNotes,
    double? latitude,
    double? longitude,
  }) async {
    if (latitude != null && longitude != null) {
      final dist = distanceKmForLiveZone(latitude, longitude);
      if (liveRestrictionEnabled && dist > liveDeliveryRadiusKm) {
        throw Exception(comingSoonMessageForLiveZone(dist));
      }
    }
    final prefs = await SharedPreferences.getInstance();
    if (backendConnected && authToken != null && !authToken!.startsWith('local_')) {
      final res = await http.put(
        Uri.parse('$serverUrl/api/users/me'),
        headers: _authHeaders,
        body: jsonEncode({
          'name': name,
          'address': address,
          'landmark': landmark,
          'pincode': pincode,
          'latitude': ?latitude,
          'longitude': ?longitude,
          'dietary_notes': dietaryNotes,
          'preferred_category': selectedCategory,
          'preferred_non_veg': selectedNonVegType,
        }),
      );
      if (res.statusCode == 200) {
        final body = jsonDecode(res.body) as Map<String, dynamic>;
        user = UserProfile.fromJson(body['user'] as Map<String, dynamic>);
        if (body['addresses'] is List) {
          savedAddresses = (body['addresses'] as List<dynamic>)
              .map((e) => SavedAddress.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList();
        }
      } else {
        final body = jsonDecode(res.body) as Map<String, dynamic>;
        throw Exception(body['detail'] ?? 'Failed to update profile');
      }
    } else if (user != null) {
      final latVal = latitude ?? user!.latitude;
      final lngVal = longitude ?? user!.longitude;
      final distVal = (latVal != null && lngVal != null)
          ? double.parse(distanceKmFromKitchen(latVal, lngVal).toStringAsFixed(2))
          : user!.distanceKm;
      user = UserProfile(
        id: user!.id,
        name: name,
        phone: user!.phone,
        address: address,
        landmark: landmark,
        pincode: pincode,
        latitude: latVal,
        longitude: lngVal,
        distanceKm: distVal,
        preferredCategory: selectedCategory,
        preferredNonVeg: selectedNonVegType,
        dietaryNotes: dietaryNotes,
      );
      _syncLocalDefaultAddressFromUser();
    }
    if (user != null) {
      await prefs.setString('tm_user_json', jsonEncode(user!.toJson()));
    }
    await _saveLocalAddresses(prefs);
    notifyListeners();
  }

  void _syncLocalDefaultAddressFromUser() {
    final u = user;
    if (u == null || u.address.trim().isEmpty) return;
    final idx = savedAddresses.indexWhere((a) => a.isDefault);
    final updated = SavedAddress(
      id: idx >= 0 ? savedAddresses[idx].id : DateTime.now().millisecondsSinceEpoch,
      userId: u.id,
      label: idx >= 0 ? savedAddresses[idx].label : 'Home',
      name: u.name,
      address: u.address,
      landmark: u.landmark,
      pincode: u.pincode,
      latitude: u.latitude,
      longitude: u.longitude,
      distanceKm: u.distanceKm,
      dietaryNotes: u.dietaryNotes,
      isDefault: true,
    );
    if (idx >= 0) {
      savedAddresses[idx] = updated;
    } else {
      savedAddresses.insert(0, updated);
    }
  }

  Future<void> _saveLocalAddresses(SharedPreferences prefs) async {
    await prefs.setString(
      'tm_saved_addresses',
      jsonEncode(savedAddresses.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> fetchSavedAddresses() async {
    final prefs = await SharedPreferences.getInstance();
    if (backendConnected && authToken != null && !authToken!.startsWith('local_')) {
      try {
        final res = await http.get(
          Uri.parse('$serverUrl/api/users/me/addresses'),
          headers: _authHeaders,
        );
        if (res.statusCode == 200) {
          final body = jsonDecode(res.body) as Map<String, dynamic>;
          savedAddresses = (body['addresses'] as List<dynamic>? ?? [])
              .map((e) => SavedAddress.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList();
          if (savedAddresses.isEmpty) _syncLocalDefaultAddressFromUser();
          await _saveLocalAddresses(prefs);
          notifyListeners();
          return;
        }
      } catch (_) {}
    }
    if (savedAddresses.isEmpty) {
      _syncLocalDefaultAddressFromUser();
    }
    notifyListeners();
  }

  Future<void> addSavedAddress({
    required String label,
    required String name,
    required String address,
    required String landmark,
    required String pincode,
    required String dietaryNotes,
    double? latitude,
    double? longitude,
    bool makeDefault = true,
  }) async {
    if (latitude != null && longitude != null) {
      final dist = distanceKmForLiveZone(latitude, longitude);
      if (liveRestrictionEnabled && dist > liveDeliveryRadiusKm) {
        throw Exception(comingSoonMessageForLiveZone(dist));
      }
    }
    final prefs = await SharedPreferences.getInstance();
    if (backendConnected && authToken != null && !authToken!.startsWith('local_')) {
      final res = await http.post(
        Uri.parse('$serverUrl/api/users/me/addresses'),
        headers: _authHeaders,
        body: jsonEncode({
          'label': label.trim().isEmpty ? 'Home' : label.trim(),
          'name': name.trim().isEmpty ? (user?.name ?? '') : name.trim(),
          'address': address.trim(),
          'landmark': landmark.trim(),
          'pincode': pincode.trim(),
          'latitude': ?latitude,
          'longitude': ?longitude,
          'dietary_notes': dietaryNotes.trim(),
          'make_default': makeDefault,
        }),
      );
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode != 200) {
        throw Exception(body['detail'] ?? 'Failed to save address');
      }
      user = UserProfile.fromJson(body['user'] as Map<String, dynamic>);
      savedAddresses = (body['addresses'] as List<dynamic>? ?? [])
          .map((e) => SavedAddress.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } else if (user != null) {
      final distVal = (latitude != null && longitude != null)
          ? double.parse(distanceKmFromKitchen(latitude, longitude).toStringAsFixed(2))
          : null;
      if (makeDefault) {
        savedAddresses = savedAddresses
            .map((a) => SavedAddress(
                  id: a.id,
                  userId: a.userId,
                  label: a.label,
                  name: a.name,
                  address: a.address,
                  landmark: a.landmark,
                  pincode: a.pincode,
                  latitude: a.latitude,
                  longitude: a.longitude,
                  distanceKm: a.distanceKm,
                  dietaryNotes: a.dietaryNotes,
                  isDefault: false,
                ))
            .toList();
      }
      final newAddr = SavedAddress(
        id: DateTime.now().millisecondsSinceEpoch,
        userId: user!.id,
        label: label.trim().isEmpty ? 'Home' : label.trim(),
        name: name.trim().isEmpty ? user!.name : name.trim(),
        address: address.trim(),
        landmark: landmark.trim(),
        pincode: pincode.trim(),
        latitude: latitude,
        longitude: longitude,
        distanceKm: distVal,
        dietaryNotes: dietaryNotes.trim(),
        isDefault: makeDefault,
      );
      savedAddresses.insert(0, newAddr);
      if (makeDefault) {
        user = UserProfile(
          id: user!.id,
          name: newAddr.name,
          phone: user!.phone,
          address: newAddr.address,
          landmark: newAddr.landmark,
          pincode: newAddr.pincode,
          latitude: newAddr.latitude,
          longitude: newAddr.longitude,
          distanceKm: newAddr.distanceKm,
          preferredCategory: user!.preferredCategory,
          preferredNonVeg: user!.preferredNonVeg,
          dietaryNotes: newAddr.dietaryNotes,
        );
      }
    }
    if (user != null) {
      await prefs.setString('tm_user_json', jsonEncode(user!.toJson()));
    }
    await _saveLocalAddresses(prefs);
    notifyListeners();
  }

  Future<void> selectSavedAddress(int addressId) async {
    final prefs = await SharedPreferences.getInstance();
    if (backendConnected && authToken != null && !authToken!.startsWith('local_')) {
      final res = await http.put(
        Uri.parse('$serverUrl/api/users/me/addresses/$addressId/select'),
        headers: _authHeaders,
      );
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode != 200) {
        throw Exception(body['detail'] ?? 'Failed to select address');
      }
      user = UserProfile.fromJson(body['user'] as Map<String, dynamic>);
      savedAddresses = (body['addresses'] as List<dynamic>? ?? [])
          .map((e) => SavedAddress.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } else if (user != null) {
      SavedAddress? chosen;
      for (final a in savedAddresses) {
        if (a.id == addressId) {
          chosen = a;
          break;
        }
      }
      if (chosen == null) throw Exception('Address not found');
      if (chosen.latitude != null && chosen.longitude != null) {
        final dist = distanceKmForLiveZone(chosen.latitude!, chosen.longitude!);
        if (liveRestrictionEnabled && dist > liveDeliveryRadiusKm) {
          throw Exception(comingSoonMessageForLiveZone(dist));
        }
      }
      savedAddresses = savedAddresses
          .map((a) => SavedAddress(
                id: a.id,
                userId: a.userId,
                label: a.label,
                name: a.name,
                address: a.address,
                landmark: a.landmark,
                pincode: a.pincode,
                latitude: a.latitude,
                longitude: a.longitude,
                distanceKm: a.distanceKm,
                dietaryNotes: a.dietaryNotes,
                isDefault: a.id == addressId,
              ))
          .toList();
      user = UserProfile(
        id: user!.id,
        name: chosen.name,
        phone: user!.phone,
        address: chosen.address,
        landmark: chosen.landmark,
        pincode: chosen.pincode,
        latitude: chosen.latitude,
        longitude: chosen.longitude,
        distanceKm: chosen.distanceKm,
        preferredCategory: user!.preferredCategory,
        preferredNonVeg: user!.preferredNonVeg,
        dietaryNotes: chosen.dietaryNotes,
      );
    }
    if (user != null) {
      await prefs.setString('tm_user_json', jsonEncode(user!.toJson()));
    }
    await _saveLocalAddresses(prefs);
    notifyListeners();
  }

  Future<void> deleteSavedAddress(int addressId) async {
    if (savedAddresses.length <= 1) {
      throw Exception('Keep at least one delivery address in your Address Book');
    }
    final prefs = await SharedPreferences.getInstance();
    if (backendConnected && authToken != null && !authToken!.startsWith('local_')) {
      final res = await http.delete(
        Uri.parse('$serverUrl/api/users/me/addresses/$addressId'),
        headers: _authHeaders,
      );
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode != 200) {
        throw Exception(body['detail'] ?? 'Failed to remove address');
      }
      user = UserProfile.fromJson(body['user'] as Map<String, dynamic>);
      savedAddresses = (body['addresses'] as List<dynamic>? ?? [])
          .map((e) => SavedAddress.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } else {
      savedAddresses.removeWhere((a) => a.id == addressId);
      if (savedAddresses.isNotEmpty && !savedAddresses.any((a) => a.isDefault)) {
        final top = savedAddresses.first;
        savedAddresses[0] = SavedAddress(
          id: top.id,
          userId: top.userId,
          label: top.label,
          name: top.name,
          address: top.address,
          landmark: top.landmark,
          pincode: top.pincode,
          latitude: top.latitude,
          longitude: top.longitude,
          distanceKm: top.distanceKm,
          dietaryNotes: top.dietaryNotes,
          isDefault: true,
        );
      }
    }
    if (user != null) {
      await prefs.setString('tm_user_json', jsonEncode(user!.toJson()));
    }
    await _saveLocalAddresses(prefs);
    notifyListeners();
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('tm_auth_token');
    await prefs.remove('tm_user_json');
    await prefs.remove('tm_saved_addresses');
    authToken = null;
    user = null;
    activeSubscription = null;
    subscriptionHistory = [];
    savedAddresses = [];
    adminAuthenticated = false;
    addonCart.clear();
    notifyListeners();
  }

  Future<void> deleteAccount() async {
    if (backendConnected && authToken != null && !authToken!.startsWith('local_')) {
      final res = await http.delete(
        Uri.parse('$serverUrl/api/users/me'),
        headers: _authHeaders,
      );
      if (res.statusCode != 200) {
        throw Exception('Failed to delete account');
      }
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('tm_auth_token');
    await prefs.remove('tm_user_json');
    await prefs.remove('tm_registered_user');
    await prefs.remove('tm_local_sub');
    await prefs.remove('tm_saved_addresses');
    authToken = null;
    user = null;
    activeSubscription = null;
    subscriptionHistory = [];
    savedAddresses = [];
    adminAuthenticated = false;
    addonCart.clear();
    notifyListeners();
  }

  List<BannerItem> get topBanners => banners.where((b) => b.placement == 'top').toList();
  List<BannerItem> get bottomBanners => banners.where((b) => b.placement == 'bottom').toList();

  Future<void> refreshAll() async {
    await Future.wait([fetchServiceArea(), fetchMenu(), fetchPlans(), fetchBanners()]);
    if (authToken != null) {
      await Future.wait([
        fetchActiveSubscription(),
        fetchSavedAddresses(),
        fetchAddons(),
        fetchNotifications(triggerBannerOnNew: false),
      ]);
    }
  }

  Future<void> fetchServiceArea() async {
    if (!backendConnected) return;
    try {
      final res = await http
          .get(Uri.parse('$serverUrl/api/service-area'))
          .timeout(const Duration(seconds: 4));
      if (res.statusCode == 200) {
        final body = jsonDecode(res.body) as Map<String, dynamic>;
        liveKitchenAddress = (body['kitchen_address'] ?? liveKitchenAddress).toString();
        liveKitchenLat = (body['kitchen_lat'] as num?)?.toDouble() ?? liveKitchenLat;
        liveKitchenLng = (body['kitchen_lng'] as num?)?.toDouble() ?? liveKitchenLng;
        liveDeliveryRadiusKm = (body['max_radius_km'] as num?)?.toDouble() ?? liveDeliveryRadiusKm;
        liveRestrictionEnabled = body['restriction_enabled'] != false;
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<Map<String, dynamic>> createRazorpayOrder({
    required String orderType,
    String? planType,
    String? category,
    String nonVegType = 'none',
    String mealSlot = 'lunch',
    String? startDate,
    List<Map<String, dynamic>>? items,
  }) async {
    ensureUserInZoneOrThrow();
    if (!await checkBackendHealth()) {
      throw Exception("Cannot reach Three Monkeys server ($serverUrl). Start 'python app.py' on your PC and check USB/Wi-Fi.");
    }
    if (authToken == null || authToken!.startsWith('local_')) {
      await _syncLocalAccountIfNeeded();
    }
    if (authToken == null || authToken!.startsWith('local_')) {
      throw Exception('Please sign out and sign in once to connect your account for Razorpay.');
    }
    final res = await http.post(
      Uri.parse('$serverUrl/api/create-order'),
      headers: _authHeaders,
      body: jsonEncode({
        'order_type': orderType,
        'plan_type': ?planType,
        'category': ?category,
        'non_veg_type': nonVegType,
        'meal_slot': mealSlot,
        'start_date': ?startDate,
        'items': ?items,
      }),
    );
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode != 200) {
      throw Exception(body['detail'] ?? 'Failed to initiate Razorpay order');
    }
    return body;
  }

  Future<Map<String, dynamic>> verifyRazorpayPayment({
    required String orderId,
    required String paymentId,
    required String signature,
    required String orderType,
    String? planType,
    String? category,
    String nonVegType = 'none',
    String mealSlot = 'lunch',
    String? startDate,
    List<Map<String, dynamic>>? items,
  }) async {
    final res = await http.post(
      Uri.parse('$serverUrl/api/verify-payment'),
      headers: _authHeaders,
      body: jsonEncode({
        'razorpay_order_id': orderId,
        'razorpay_payment_id': paymentId,
        'razorpay_signature': signature,
        'order_type': orderType,
        'plan_type': ?planType,
        'category': ?category,
        'non_veg_type': nonVegType,
        'meal_slot': mealSlot,
        'start_date': ?startDate,
        'payment_method': 'Razorpay',
        'items': ?items,
      }),
    );
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode != 200) {
      throw Exception(body['detail'] ?? 'Payment verification failed');
    }
    if (orderType == 'subscription' && body['subscription'] != null) {
      activeSubscription = SubscriptionRecord.fromJson(body['subscription'] as Map<String, dynamic>);
      await NotificationService.instance.showMenuPush(
        id: 9001,
        title: 'Three Monkeys Plan Activated!',
        body: 'Your $planType ${categoryLabel(category ?? 'veg')} plan is active. Add-ons unlocked before 11:00 AM!',
      );
      await fetchAddons();
    } else if (orderType == 'addon') {
      addonCart.clear();
      await fetchAddons();
    }
    await fetchNotifications(triggerBannerOnNew: false);
    notifyListeners();
    return body;
  }

  Future<void> fetchBanners() async {
    if (backendConnected) {
      try {
        final res = await http
            .get(Uri.parse('$serverUrl/api/banners'))
            .timeout(const Duration(seconds: 4));
        if (res.statusCode == 200) {
          final body = jsonDecode(res.body) as Map<String, dynamic>;
          banners = (body['banners'] as List<dynamic>? ?? [])
              .map((e) => BannerItem.fromJson(e as Map<String, dynamic>))
              .toList();
          notifyListeners();
          return;
        }
      } catch (_) {}
    }
    notifyListeners();
  }

  Future<void> fetchPlans() async {
    if (backendConnected) {
      try {
        final res = await http
            .get(Uri.parse('$serverUrl/api/plans'))
            .timeout(const Duration(seconds: 4));
        if (res.statusCode == 200) {
          final body = jsonDecode(res.body) as Map<String, dynamic>;
          final rawPricing = body['pricing'] as Map<String, dynamic>?;
          if (rawPricing != null) {
            final updated = <String, Map<String, double>>{};
            for (final entry in rawPricing.entries) {
              final inner = entry.value as Map<String, dynamic>;
              updated[entry.key] = {
                'daily': (inner['daily'] as num).toDouble(),
                'weekly': (inner['weekly'] as num).toDouble(),
                'monthly': (inner['monthly'] as num).toDouble(),
              };
            }
            pricingMatrix = updated;
            notifyListeners();
          }
        }
      } catch (_) {}
    }
  }

  Future<void> fetchMenu() async {
    if (backendConnected) {
      try {
        final res = await http
            .get(Uri.parse('$serverUrl/api/menu/today'))
            .timeout(const Duration(seconds: 4));
        if (res.statusCode == 200) {
          final body = jsonDecode(res.body) as Map<String, dynamic>;
          menus = (body['menus'] as List<dynamic>)
              .map((e) => DailyMenu.fromJson(e as Map<String, dynamic>))
              .toList();
          notifyListeners();
          return;
        }
      } catch (_) {}
    }
    notifyListeners();
  }

  DailyMenu? menuFor(String category, [String nonVegType = 'none', String mealSlot = 'lunch']) {
    final isNv = category == 'non_veg' || category == 'gym_non_veg';
    final nvKey = isNv ? nonVegType : 'none';
    final exact = menus.where((m) =>
        m.category == category &&
        m.nonVegType == nvKey &&
        m.mealSlot == mealSlot);
    if (exact.isNotEmpty) return exact.first;

    final anySlot = menus.where((m) => m.category == category && m.nonVegType == nvKey);
    if (anySlot.isNotEmpty) return anySlot.first;

    final anyCat = menus.where((m) => m.category == category);
    return anyCat.isNotEmpty ? anyCat.first : (menus.isNotEmpty ? menus.first : null);
  }

  DailyMenu? get currentSelectedMenu => menuFor(selectedCategory, selectedNonVegType, selectedSlot);

  Future<void> fetchActiveSubscription() async {
    if (backendConnected && authToken != null && !authToken!.startsWith('local_')) {
      try {
        final res = await http.get(
          Uri.parse('$serverUrl/api/subscriptions/active'),
          headers: _authHeaders,
        );
        if (res.statusCode == 200) {
          final body = jsonDecode(res.body) as Map<String, dynamic>;
          activeSubscription = body['active_subscription'] != null
              ? SubscriptionRecord.fromJson(body['active_subscription'] as Map<String, dynamic>)
              : null;
          subscriptionHistory = (body['history'] as List<dynamic>? ?? [])
              .map((e) => SubscriptionRecord.fromJson(e as Map<String, dynamic>))
              .toList();
          notifyListeners();
          return;
        }
      } catch (_) {}
    }
    notifyListeners();
  }

  DateTime get currentKitchenTime => _getLocalKitchenClock();

  Future<void> subscribe({
    required String planType,
    required String category,
    required String nonVegType,
    required String mealSlot,
    required String startDate,
    required String paymentMethod,
  }) async {
    if (backendConnected && authToken != null && !authToken!.startsWith('local_')) {
      final res = await http.post(
        Uri.parse('$serverUrl/api/subscriptions'),
        headers: _authHeaders,
        body: jsonEncode({
          'plan_type': planType,
          'category': category,
          'non_veg_type': nonVegType,
          'meal_slot': mealSlot,
          'start_date': startDate,
          'payment_method': paymentMethod,
        }),
      );
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode != 200) {
        throw Exception(body['detail'] ?? 'Subscription failed');
      }
      activeSubscription = SubscriptionRecord.fromJson(body['subscription'] as Map<String, dynamic>);
    } else {
      final nowClock = _getLocalKitchenClock();
      final todayOnly = DateTime(nowClock.year, nowClock.month, nowClock.day);
      final todayIso = DateFormat('yyyy-MM-dd').format(todayOnly);
      final startD = DateTime.parse(startDate);
      final startIso = DateFormat('yyyy-MM-dd').format(startD);
      if (DateTime(startD.year, startD.month, startD.day).isBefore(todayOnly)) {
        throw Exception('Start date cannot be in the past');
      }
      if (startIso == todayIso && nowClock.hour >= 10) {
        throw Exception(
          'Same-day plan booking is open between 12:00 AM and 10:00 AM only. Please choose an upcoming date.',
        );
      }
      final days = planType == 'daily' ? 1 : (planType == 'weekly' ? 7 : 30);
      final sub = _buildLocalSubscription(
        id: DateTime.now().millisecondsSinceEpoch,
        planType: planType,
        category: category,
        nonVegType: (category == 'non_veg' || category == 'gym_non_veg') ? nonVegType : 'none',
        mealSlot: mealSlot,
        startDate: DateFormat('yyyy-MM-dd').format(startD),
        durationDays: days,
        heldDates: [],
        amountPaid: computePlanPrice(planType, category, mealSlot),
        paymentMethod: paymentMethod,
        kitchenStatus: 'preparing',
      );
      activeSubscription = sub;
      subscriptionHistory.insert(0, sub);
      await _saveLocalState();
    }

    await NotificationService.instance.showMenuPush(
      id: 9001,
      title: 'Three Monkeys Plan Activated!',
      body: 'Your $planType ${categoryLabel(category)} plan is active. Add-ons unlocked before 11:00 AM!',
    );
    await fetchAddons();
    await fetchNotifications(triggerBannerOnNew: false);
    notifyListeners();
  }

  Future<String> toggleHoldDay(CalendarDay day) async {
    final sub = activeSubscription;
    if (sub == null) throw Exception('No active subscription');
    if (sub.planType == 'daily') {
      throw Exception('Day holds & carry-forward are only available on Weekly & Monthly plans');
    }
    final now = DateTime.now();
    final todayIso = DateFormat('yyyy-MM-dd').format(now);
    if (day.date == todayIso && now.hour >= 8) {
      throw Exception('Today\'s meal hold window closed at 8:00 AM. You can hold upcoming dates before 8:00 AM on that day.');
    }
    final action = day.isHeld ? 'unhold' : 'hold';

    if (backendConnected && authToken != null && !authToken!.startsWith('local_')) {
      final res = await http.post(
        Uri.parse('$serverUrl/api/subscriptions/${sub.id}/$action'),
        headers: _authHeaders,
        body: jsonEncode({
          'hold_date': day.date,
          'reason': 'User paused day & carried forward',
        }),
      );
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode != 200) {
        throw Exception(body['detail'] ?? 'Could not update hold');
      }
      activeSubscription = SubscriptionRecord.fromJson(body['subscription'] as Map<String, dynamic>);
      notifyListeners();
      return body['message']?.toString() ?? 'Updated!';
    } else {
      final holds = List<String>.from(sub.heldDates);
      if (day.isHeld) {
        holds.remove(day.date);
      } else {
        holds.add(day.date);
      }
      activeSubscription = _buildLocalSubscription(
        id: sub.id,
        planType: sub.planType,
        category: sub.category,
        nonVegType: sub.nonVegType,
        mealSlot: sub.mealSlot,
        startDate: sub.startDate,
        durationDays: sub.durationDays,
        heldDates: holds,
        amountPaid: sub.amountPaid,
        paymentMethod: sub.paymentMethod,
        kitchenStatus: sub.todayKitchenStatus,
      );
      await _saveLocalState();
      notifyListeners();
      return day.isHeld
          ? 'Resumed delivery for ${day.date}.'
          : 'Day paused for ${day.date} & carried forward! Plan extended to ${activeSubscription!.effectiveEndDate}.';
    }
  }

  Future<void> fetchAddons() async {
    if (backendConnected && authToken != null && !authToken!.startsWith('local_')) {
      try {
        final res = await http.get(Uri.parse('$serverUrl/api/addons'), headers: _authHeaders);
        if (res.statusCode == 200) {
          final body = jsonDecode(res.body) as Map<String, dynamic>;
          hasActiveSubForAddons = body['has_active_subscription'] == true;
          canOrderAddons = body['can_order_addons'] == true;
          addonLockReason = body['lock_reason']?.toString() ?? '';
          addonWindow = AddonWindow.fromJson(body['window'] as Map<String, dynamic>);
          addons = (body['addons'] as List<dynamic>? ?? [])
              .map((e) => AddonItem.fromJson(e as Map<String, dynamic>))
              .toList();
          todayAddonOrders = (body['today_orders'] as List<dynamic>? ?? [])
              .map((e) => AddonOrder.fromJson(e as Map<String, dynamic>))
              .toList();
          notifyListeners();
          return;
        }
      } catch (_) {}
    }

    // Offline rule enforcement: 8:00 AM to 11:00 AM window
    final now = _getLocalKitchenClock();
    final openAt = DateTime(now.year, now.month, now.day, 8, 0);
    final cutoff = DateTime(now.year, now.month, now.day, 11, 0);
    final withinWindow = !now.isBefore(openAt) && now.isBefore(cutoff);
    addonWindow = AddonWindow(
      kitchenTime: DateFormat('HH:mm').format(now),
      cutoffTime: '11:00',
      isBeforeCutoff: withinWindow,
      secondsRemaining: withinWindow ? cutoff.difference(now).inSeconds : 0,
      isDemoClock: _demoClockEnabled,
    );
    hasActiveSubForAddons = activeSubscription != null;
    if (!hasActiveSubForAddons) {
      canOrderAddons = false;
      addonLockReason = 'Add-ons are exclusive to active Three Monkeys subscribers.';
    } else if (!withinWindow) {
      canOrderAddons = false;
      addonLockReason = 'Now the add-on window is closed. Available at 8:00 AM to 11:00 AM.';
    } else {
      canOrderAddons = true;
      addonLockReason = '';
    }
    notifyListeners();
  }

  void updateAddonCart(int addonId, int delta) {
    final current = addonCart[addonId] ?? 0;
    final next = current + delta;
    if (next <= 0) {
      addonCart.remove(addonId);
    } else {
      addonCart[addonId] = min(10, next);
    }
    notifyListeners();
  }

  double get addonCartTotal {
    double sum = 0;
    for (final entry in addonCart.entries) {
      final item = addons.where((a) => a.id == entry.key).firstOrNull;
      if (item != null) sum += item.price * entry.value;
    }
    return sum;
  }

  Future<AddonOrder> bookAndPayAddons(String paymentMethod) async {
    if (!hasActiveSubForAddons) {
      throw Exception('Active subscription required to book add-ons');
    }
    if (!canOrderAddons) {
      throw Exception('Add-ons can only be booked and paid before 11:00 AM');
    }
    if (addonCart.isEmpty) {
      throw Exception('Please select at least one add-on');
    }

    if (backendConnected && authToken != null && !authToken!.startsWith('local_')) {
      final itemsPayload = addonCart.entries
          .map((e) => {'addon_id': e.key, 'quantity': e.value})
          .toList();
      final res = await http.post(
        Uri.parse('$serverUrl/api/addons/order'),
        headers: _authHeaders,
        body: jsonEncode({'items': itemsPayload, 'payment_method': paymentMethod}),
      );
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode != 200) {
        throw Exception(body['detail'] ?? 'Add-on booking failed');
      }
      addonCart.clear();
      await fetchAddons();
      return AddonOrder.fromJson(body['order'] as Map<String, dynamic>);
    } else {
      final itemsList = <Map<String, dynamic>>[];
      double total = 0;
      for (final entry in addonCart.entries) {
        final item = addons.firstWhere((a) => a.id == entry.key);
        final line = item.price * entry.value;
        total += line;
        itemsList.add({
          'addon_id': item.id,
          'name': item.name,
          'quantity': entry.value,
          'unit_price': item.price,
          'line_total': line,
        });
      }
      final order = AddonOrder(
        id: DateTime.now().millisecondsSinceEpoch,
        orderDate: DateFormat('yyyy-MM-dd').format(DateTime.now()),
        items: itemsList,
        totalAmount: total,
        paymentMethod: paymentMethod,
        paymentRef: 'TM-ADD-${Random().nextInt(899999) + 100000}',
        paymentStatus: 'paid',
        kitchenStatus: 'preparing',
      );
      _localAddonOrders.insert(0, order);
      todayAddonOrders = List.from(_localAddonOrders);
      addonCart.clear();
      notifyListeners();
      return order;
    }
  }

  Future<void> fetchNotifications({bool triggerBannerOnNew = true}) async {
    if (backendConnected && authToken != null && !authToken!.startsWith('local_')) {
      try {
        final res = await http.get(
          Uri.parse('$serverUrl/api/notifications'),
          headers: _authHeaders,
        );
        if (res.statusCode == 200) {
          final body = jsonDecode(res.body) as Map<String, dynamic>;
          final list = (body['notifications'] as List<dynamic>)
              .map((e) => KitchenNotification.fromJson(e as Map<String, dynamic>))
              .where((n) => !_dismissedNotifIds.contains(n.id))
              .toList();
          if (triggerBannerOnNew && list.isNotEmpty && list.first.id > _lastSeenNotifId) {
            final newest = list.first;
            _lastSeenNotifId = newest.id;
            final prefs = await SharedPreferences.getInstance();
            await prefs.setInt('tm_last_notif_id', _lastSeenNotifId);
            await NotificationService.instance.showMenuPush(
              id: newest.id,
              title: newest.title,
              body: newest.body,
            );
            unreadNotifCount++;
          }
          notifications = list;
          notifyListeners();
        }
      } catch (_) {}
    }
  }

  Future<void> deleteNotification(int id) async {
    _dismissedNotifIds.add(id);
    notifications.removeWhere((n) => n.id == id);
    notifyListeners();
    if (backendConnected && authToken != null && !authToken!.startsWith('local_')) {
      try {
        await http.delete(
          Uri.parse('$serverUrl/api/notifications/$id'),
          headers: _authHeaders,
        );
      } catch (_) {}
    }
  }

  void markNotificationsRead() {
    unreadNotifCount = 0;
    notifyListeners();
  }

  // ---------- Admin Methods ----------

  Future<bool> loginAdmin(String pin) async {
    if (backendConnected) {
      final res = await http.post(
        Uri.parse('$serverUrl/api/admin/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'pin': pin}),
      );
      if (res.statusCode == 200) {
        adminPin = pin;
        adminAuthenticated = true;
        await fetchAdminDashboard();
        notifyListeners();
        return true;
      }
      return false;
    }
    if (pin == '1234') {
      adminPin = pin;
      adminAuthenticated = true;
      await fetchAdminDashboard();
      notifyListeners();
      return true;
    }
    return false;
  }

  Future<void> fetchAdminDashboard() async {
    if (backendConnected && adminAuthenticated) {
      try {
        final res = await http.get(
          Uri.parse('$serverUrl/api/admin/dashboard'),
          headers: _adminHeaders,
        );
        if (res.statusCode == 200) {
          adminDashboard = jsonDecode(res.body) as Map<String, dynamic>;
          notifyListeners();
          return;
        }
      } catch (_) {}
    }
    // Offline fallback dashboard
    final sub = activeSubscription;
    adminDashboard = {
      'kpis': {
        'total_users': user != null ? 1 : 0,
        'active_subscribers': sub != null ? 1 : 0,
        'meals_to_cook_today': (sub != null && !sub.todayIsHeld) ? 1 : 0,
        'held_meals_today': (sub != null && sub.todayIsHeld) ? 1 : 0,
        'today_addon_orders': todayAddonOrders.length,
        'total_revenue': (sub?.amountPaid ?? 0) +
            todayAddonOrders.fold<double>(0, (s, o) => s + o.totalAmount),
      },
      'prep_breakdown': {
        'veg': (sub?.category == 'veg' && !sub!.todayIsHeld) ? 1 : 0,
        'non_veg_chicken': (sub?.category == 'non_veg' && sub?.nonVegType == 'chicken' && !sub!.todayIsHeld) ? 1 : 0,
        'non_veg_fish': (sub?.category == 'non_veg' && sub?.nonVegType == 'fish' && !sub!.todayIsHeld) ? 1 : 0,
        'non_veg_eggs': (sub?.category == 'non_veg' && sub?.nonVegType == 'eggs' && !sub!.todayIsHeld) ? 1 : 0,
        'gym_veg': (sub?.category == 'gym_veg' && !sub!.todayIsHeld) ? 1 : 0,
        'gym_non_veg_chicken': (sub?.category == 'gym_non_veg' && sub?.nonVegType == 'chicken' && !sub!.todayIsHeld) ? 1 : 0,
        'gym_non_veg_fish': (sub?.category == 'gym_non_veg' && sub?.nonVegType == 'fish' && !sub!.todayIsHeld) ? 1 : 0,
        'gym_non_veg_eggs': (sub?.category == 'gym_non_veg' && sub?.nonVegType == 'eggs' && !sub!.todayIsHeld) ? 1 : 0,
      },
      'window': {
        'kitchen_time': addonWindow.kitchenTime,
        'cutoff_time': addonWindow.cutoffTime,
        'is_before_cutoff': addonWindow.isBeforeCutoff,
        'is_demo_clock': _demoClockEnabled,
      },
      'subscribers': sub != null
          ? [
              {
                'id': sub.id,
                'user_name': user?.name ?? 'Customer',
                'user_phone': user?.phone ?? '',
                'user_address': user?.address ?? '',
                'plan_type': sub.planType,
                'meal_slot': sub.mealSlot,
                'category': sub.category,
                'non_veg_type': sub.nonVegType,
                'effective_end_date': sub.effectiveEndDate,
                'held_count': sub.heldCount,
                'today_kitchen_status': sub.todayKitchenStatus,
              }
            ]
          : [],
      'addons_catalog': addons
          .map((a) => {
                'id': a.id,
                'name': a.name,
                'price': a.price,
                'is_available': a.isAvailable ? 1 : 0,
              })
          .toList(),
    };
    notifyListeners();
  }

  Future<void> adminPublishMenuAndPush({
    required String category,
    required String nonVegType,
    required String mealSlot,
    required String title,
    required String subtitle,
    required List<String> items,
    required int calories,
    required int proteinG,
    required bool sendPush,
    String? menuDate,
    String publishTime = '08:00',
    bool isScheduled = false,
  }) async {
    final nv = (category == 'non_veg' || category == 'gym_non_veg') ? nonVegType : 'none';
    if (backendConnected) {
      final res = await http.post(
        Uri.parse('$serverUrl/api/admin/menu'),
        headers: _adminHeaders,
        body: jsonEncode({
          if (menuDate != null && menuDate.isNotEmpty) 'menu_date': menuDate,
          'category': category,
          'non_veg_type': nv,
          'meal_slot': mealSlot,
          'title': title,
          'subtitle': subtitle,
          'items': items,
          'calories': calories,
          'protein_g': proteinG,
          'carbs_g': 52,
          'fat_g': 16,
          'chef_note': 'Freshly updated by Three Monkeys Chef',
          'publish_time': publishTime,
          'is_scheduled': isScheduled,
          'send_push': sendPush && !isScheduled,
        }),
      );
      if (res.statusCode != 200) {
        throw Exception('Failed to update menu');
      }
      await fetchMenu();
      await fetchAdminScheduledMenus();
      await fetchNotifications(triggerBannerOnNew: true);
    } else {
      if (!isScheduled) {
        final idx = menus.indexWhere((m) =>
            m.category == category && m.nonVegType == nv && m.mealSlot == mealSlot);
        final newMenu = DailyMenu(
          id: DateTime.now().millisecondsSinceEpoch,
          menuDate: menuDate ?? DateFormat('yyyy-MM-dd').format(DateTime.now()),
          category: category,
          nonVegType: nv,
          mealSlot: mealSlot,
          title: title,
          subtitle: subtitle,
          items: items,
          calories: calories,
          proteinG: proteinG,
          carbsG: 52,
          fatG: 16,
          chefNote: 'Freshly updated by Three Monkeys Chef',
        );
        if (idx >= 0) {
          menus[idx] = newMenu;
        } else {
          menus.add(newMenu);
        }
      }
      adminScheduledMenus.insert(0, {
        'menu_date': menuDate ?? DateFormat('yyyy-MM-dd').format(DateTime.now()),
        'category': category,
        'non_veg_type': nv,
        'meal_slot': mealSlot,
        'title': title,
        'publish_time': publishTime,
        'is_scheduled': isScheduled ? 1 : 0,
        'is_visible_now': !isScheduled,
      });
      if (sendPush && !isScheduled) {
        final notif = KitchenNotification(
          id: DateTime.now().millisecondsSinceEpoch,
          title: 'New Menu Live: ${categoryLabel(category)}',
          body: '$title (${proteinG}g protein) is ready! Order add-ons before 11:00 AM.',
          notifType: 'menu',
          category: category,
          createdAt: DateTime.now().toIso8601String(),
        );
        _handleIncomingNotification(notif);
      }
      notifyListeners();
    }
  }

  Future<void> fetchAdminScheduledMenus() async {
    if (backendConnected && adminAuthenticated) {
      try {
        final res = await http.get(
          Uri.parse('$serverUrl/api/admin/menus/scheduled'),
          headers: _adminHeaders,
        );
        if (res.statusCode == 200) {
          final body = jsonDecode(res.body) as Map<String, dynamic>;
          adminScheduledMenus = (body['menus'] as List<dynamic>)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
          notifyListeners();
        }
      } catch (_) {}
    }
  }

  Future<void> adminUpdatePricing({
    required String category,
    required double daily,
    required double weekly,
    required double monthly,
  }) async {
    if (backendConnected && adminAuthenticated) {
      final res = await http.put(
        Uri.parse('$serverUrl/api/admin/pricing'),
        headers: _adminHeaders,
        body: jsonEncode({
          'category': category,
          'daily': daily,
          'weekly': weekly,
          'monthly': monthly,
        }),
      );
      if (res.statusCode != 200) throw Exception('Failed to update prices');
    }
    pricingMatrix[category] = {'daily': daily, 'weekly': weekly, 'monthly': monthly};
    notifyListeners();
  }

  Future<void> fetchAdminUsers() async {
    if (backendConnected && adminAuthenticated) {
      try {
        final res = await http.get(
          Uri.parse('$serverUrl/api/admin/users'),
          headers: _adminHeaders,
        );
        if (res.statusCode == 200) {
          final body = jsonDecode(res.body) as Map<String, dynamic>;
          adminUsers = (body['users'] as List<dynamic>)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
          notifyListeners();
          return;
        }
      } catch (_) {}
    }
    adminUsers = user != null ? [{...user!.toJson(), 'subscription_count': activeSubscription != null ? 1 : 0}] : [];
    notifyListeners();
  }

  Future<void> fetchAdminSubscriptions() async {
    if (backendConnected && adminAuthenticated) {
      try {
        final res = await http.get(
          Uri.parse('$serverUrl/api/admin/subscriptions'),
          headers: _adminHeaders,
        );
        if (res.statusCode == 200) {
          final body = jsonDecode(res.body) as Map<String, dynamic>;
          adminSubscriptions = (body['subscriptions'] as List<dynamic>)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
          notifyListeners();
          return;
        }
      } catch (_) {}
    }
    if (activeSubscription != null) {
      adminSubscriptions = [
        {
          'id': activeSubscription!.id,
          'user_name': user?.name ?? 'Subscriber',
          'user_phone': user?.phone ?? '',
          'plan_type': activeSubscription!.planType,
          'category': activeSubscription!.category,
          'non_veg_type': activeSubscription!.nonVegType,
          'meal_slot': activeSubscription!.mealSlot,
          'start_date': activeSubscription!.startDate,
          'effective_end_date': activeSubscription!.effectiveEndDate,
          'held_count': activeSubscription!.heldCount,
          'delivered_count': activeSubscription!.deliveredCount,
          'amount_paid': activeSubscription!.amountPaid,
          'today_kitchen_status': activeSubscription!.todayKitchenStatus,
        }
      ];
    } else {
      adminSubscriptions = [];
    }
    notifyListeners();
  }

  Future<void> adminSendPush(String title, String body) async {
    if (backendConnected) {
      await http.post(
        Uri.parse('$serverUrl/api/admin/push'),
        headers: _adminHeaders,
        body: jsonEncode({'title': title, 'body': body, 'category': 'all'}),
      );
      await fetchNotifications(triggerBannerOnNew: true);
    } else {
      final notif = KitchenNotification(
        id: DateTime.now().millisecondsSinceEpoch,
        title: title,
        body: body,
        notifType: 'announcement',
        category: 'all',
        createdAt: DateTime.now().toIso8601String(),
      );
      _handleIncomingNotification(notif);
    }
  }

  Future<void> adminUpdateKitchenStatus(int subscriptionId, String status) async {
    if (backendConnected) {
      await http.post(
        Uri.parse('$serverUrl/api/admin/orders/status'),
        headers: _adminHeaders,
        body: jsonEncode({'subscription_id': subscriptionId, 'today_kitchen_status': status}),
      );
      await fetchAdminDashboard();
      await fetchActiveSubscription();
      await fetchNotifications(triggerBannerOnNew: true);
    } else if (activeSubscription != null && activeSubscription!.id == subscriptionId) {
      activeSubscription = _buildLocalSubscription(
        id: activeSubscription!.id,
        planType: activeSubscription!.planType,
        category: activeSubscription!.category,
        nonVegType: activeSubscription!.nonVegType,
        mealSlot: activeSubscription!.mealSlot,
        startDate: activeSubscription!.startDate,
        durationDays: activeSubscription!.durationDays,
        heldDates: activeSubscription!.heldDates,
        amountPaid: activeSubscription!.amountPaid,
        paymentMethod: activeSubscription!.paymentMethod,
        kitchenStatus: status,
      );
      await fetchAdminDashboard();
      notifyListeners();
    }
  }

  Future<void> adminToggleDemoClock(bool enabled, {String time = '09:30'}) async {
    _demoClockEnabled = enabled;
    _demoClockTime = time;
    if (backendConnected) {
      await http.post(
        Uri.parse('$serverUrl/api/admin/settings/clock'),
        headers: _adminHeaders,
        body: jsonEncode({'demo_clock_enabled': enabled, 'demo_clock_time': time}),
      );
    }
    await fetchAddons();
    await fetchAdminDashboard();
  }

  Future<void> adminToggleAddon(int addonId, bool available, double price) async {
    if (backendConnected) {
      await http.post(
        Uri.parse('$serverUrl/api/admin/addons/toggle'),
        headers: _adminHeaders,
        body: jsonEncode({'addon_id': addonId, 'is_available': available, 'price': price}),
      );
      await fetchAddons();
      await fetchAdminDashboard();
    }
  }

  // ---------- Local Fallback Helpers ----------

  DateTime _getLocalKitchenClock() {
    final now = DateTime.now();
    if (_demoClockEnabled) {
      final parts = _demoClockTime.split(':');
      return DateTime(now.year, now.month, now.day, int.parse(parts[0]), int.parse(parts[1]));
    }
    return now;
  }

  SubscriptionRecord _buildLocalSubscription({
    required int id,
    required String planType,
    required String category,
    required String nonVegType,
    required String mealSlot,
    required String startDate,
    required int durationDays,
    required List<String> heldDates,
    required double amountPaid,
    required String paymentMethod,
    required String kitchenStatus,
  }) {
    final startD = DateTime.parse(startDate);
    final baseEndD = startD.add(Duration(days: durationDays - 1));
    final effEndD = baseEndD.add(Duration(days: heldDates.length));
    final today = DateTime.now();
    final todayOnly = DateTime(today.year, today.month, today.day);
    final holdSet = heldDates.toSet();

    final cal = <CalendarDay>[];
    int delivered = 0;
    var cursor = startD;
    while (!cursor.isAfter(effEndD)) {
      final iso = DateFormat('yyyy-MM-dd').format(cursor);
      final isHeld = holdSet.contains(iso);
      final isBonus = cursor.isAfter(baseEndD);
      String state;
      if (isHeld) {
        state = 'held';
      } else if (cursor.isBefore(todayOnly)) {
        state = 'delivered';
        delivered++;
      } else if (cursor.isAtSameMomentAs(todayOnly)) {
        state = 'today';
      } else if (isBonus) {
        state = 'carried_forward';
      } else {
        state = 'scheduled';
      }
      cal.add(CalendarDay(
        date: iso,
        weekday: DateFormat('EEE').format(cursor),
        dayNum: cursor.day,
        state: state,
        isHeld: isHeld,
        isCarriedForward: isBonus,
        canToggleHold: (planType == 'weekly' || planType == 'monthly') && !cursor.isBefore(todayOnly),
      ));
      cursor = cursor.add(const Duration(days: 1));
    }

    final localMenu = menuFor(category, nonVegType == 'none' ? 'chicken' : nonVegType);

    return SubscriptionRecord(
      id: id,
      userId: user?.id ?? 1,
      userName: user?.name,
      userPhone: user?.phone,
      userAddress: user?.address,
      planType: planType,
      category: category,
      nonVegType: nonVegType,
      mealSlot: mealSlot,
      startDate: startDate,
      durationDays: durationDays,
      baseEndDate: DateFormat('yyyy-MM-dd').format(baseEndD),
      effectiveEndDate: DateFormat('yyyy-MM-dd').format(effEndD),
      amountPaid: amountPaid,
      paymentMethod: paymentMethod,
      paymentRef: 'TM-LOCAL-$id',
      status: 'active',
      todayKitchenStatus: kitchenStatus,
      heldDates: heldDates..sort(),
      heldCount: heldDates.length,
      deliveredCount: delivered,
      remainingMeals: max(0, durationDays - delivered),
      todayIsHeld: holdSet.contains(DateFormat('yyyy-MM-dd').format(todayOnly)),
      calendarDays: cal,
      menuTitle: localMenu?.title,
      menuItems: localMenu?.items ?? const [],
    );
  }

  Future<void> _saveLocalState() async {
    final prefs = await SharedPreferences.getInstance();
    if (activeSubscription != null) {
      await prefs.setString(
        'tm_local_sub',
        jsonEncode({
          'id': activeSubscription!.id,
          'planType': activeSubscription!.planType,
          'category': activeSubscription!.category,
          'nonVegType': activeSubscription!.nonVegType,
          'mealSlot': activeSubscription!.mealSlot,
          'startDate': activeSubscription!.startDate,
          'durationDays': activeSubscription!.durationDays,
          'heldDates': activeSubscription!.heldDates,
          'amountPaid': activeSubscription!.amountPaid,
          'paymentMethod': activeSubscription!.paymentMethod,
          'kitchenStatus': activeSubscription!.todayKitchenStatus,
        }),
      );
    }
  }

  Future<void> _loadLocalState(SharedPreferences prefs) async {
    final raw = prefs.getString('tm_local_sub');
    if (raw != null) {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      activeSubscription = _buildLocalSubscription(
        id: (m['id'] as num).toInt(),
        planType: m['planType'].toString(),
        category: m['category'].toString(),
        nonVegType: m['nonVegType'].toString(),
        mealSlot: m['mealSlot'].toString(),
        startDate: m['startDate'].toString(),
        durationDays: (m['durationDays'] as num).toInt(),
        heldDates: (m['heldDates'] as List<dynamic>).map((e) => e.toString()).toList(),
        amountPaid: (m['amountPaid'] as num).toDouble(),
        paymentMethod: m['paymentMethod'].toString(),
        kitchenStatus: m['kitchenStatus'].toString(),
      );
    }
    // Keep track of _localSubscribers to avoid unused warning
    if (_localSubscribers.isEmpty && user != null) {
      _localSubscribers.add(user!.toJson());
    }
    final addrRaw = prefs.getString('tm_saved_addresses');
    if (addrRaw != null) {
      try {
        savedAddresses = (jsonDecode(addrRaw) as List<dynamic>)
            .map((e) => SavedAddress.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      } catch (_) {}
    }
    if (savedAddresses.isEmpty && user != null && user!.address.trim().isNotEmpty) {
      _syncLocalDefaultAddressFromUser();
    }
  }

  void _seedOfflineDefaults() {
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    menus = [
      DailyMenu(
        id: 1,
        menuDate: today,
        category: 'veg',
        nonVegType: 'none',
        mealSlot: 'lunch',
        title: 'Royal Homestyle Veg Thali',
        subtitle: 'Slow-simmered Dal Makhani, Paneer Lababdar, 3 Ghee Phulkas & Jeera Rice',
        items: ['Paneer Lababdar (180g)', '24-Hr Slow Dal Makhani', '3 Ghee Phulkas', 'Jeera Basmati Rice', 'Mint Raita'],
        calories: 640,
        proteinG: 24,
        carbsG: 78,
        fatG: 22,
        chefNote: 'Cold-pressed groundnut oil • Zero artificial colours',
      ),
      DailyMenu(
        id: 2,
        menuDate: today,
        category: 'non_veg',
        nonVegType: 'chicken',
        mealSlot: 'lunch',
        title: 'Pepper-Roast Chicken & Malabar Curry Meal',
        subtitle: 'Tender boneless chicken curry, spiced roast chicken & herb rice',
        items: ['Pepper Chicken Curry (200g)', '2 Whole-Wheat Parottas', 'Steamed Herb Rice', 'Pickled Onion Salad'],
        calories: 720,
        proteinG: 42,
        carbsG: 68,
        fatG: 24,
        chefNote: 'Farm-fresh antibiotic-free chicken cuts',
      ),
      DailyMenu(
        id: 3,
        menuDate: today,
        category: 'non_veg',
        nonVegType: 'fish',
        mealSlot: 'lunch',
        title: 'Coastal Fresh Catch Fish Curry Thali',
        subtitle: 'Fresh sear fish simmered in roasted coconut & kokum masala',
        items: ['Fresh Catch Fish Curry (190g)', 'Crispy Tawa Fish Bite', 'Steamed Rice & 2 Phulkas', 'Raw Mango Slaw'],
        calories: 670,
        proteinG: 38,
        carbsG: 64,
        fatG: 22,
        chefNote: 'Morning dock catch • Turmeric-lime marinated',
      ),
      DailyMenu(
        id: 4,
        menuDate: today,
        category: 'non_veg',
        nonVegType: 'eggs',
        mealSlot: 'lunch',
        title: 'Chettinad Double-Egg Masala Box',
        subtitle: 'Roasted farm eggs in caramelized onion gravy with dal & phulkas',
        items: ['2 Roasted Chettinad Egg Masala', 'Dal Fry & Jeera Rice', '3 Ghee Phulkas', 'Cucumber Salad'],
        calories: 630,
        proteinG: 28,
        carbsG: 66,
        fatG: 23,
        chefNote: 'Free-range golden-yolk farm eggs',
      ),
      DailyMenu(
        id: 5,
        menuDate: today,
        category: 'gym_veg',
        nonVegType: 'none',
        mealSlot: 'lunch',
        title: 'Hypertrophy Paneer & Quinoa Power Bowl',
        subtitle: '52g Complete Protein • Zero Refined Sugar • Extra Virgin Olive Oil',
        items: ['200g Herb Tofu & Low-Fat Paneer', '120g Quinoa & Brown Rice', 'Edamame & Chickpea Stir-Fry', 'Steamed Broccoli'],
        calories: 590,
        proteinG: 52,
        carbsG: 54,
        fatG: 15,
        chefNote: 'Macro-weighed to ±5g accuracy',
      ),
      DailyMenu(
        id: 6,
        menuDate: today,
        category: 'gym_non_veg',
        nonVegType: 'chicken',
        mealSlot: 'lunch',
        title: 'Lean Shred Grilled Chicken Macro Box',
        subtitle: '62g Lean Protein • Char-grilled chicken breast, sweet potato & greens',
        items: ['240g Peri-Peri Chicken Breast', '150g Sweet Potato & Quinoa', 'Asparagus & Broccoli', 'Chimichurri Dip'],
        calories: 540,
        proteinG: 62,
        carbsG: 44,
        fatG: 11,
        chefNote: 'Zero seed oils • Air-roasted for clean gains',
      ),
      DailyMenu(
        id: 7,
        menuDate: today,
        category: 'gym_non_veg',
        nonVegType: 'fish',
        mealSlot: 'lunch',
        title: 'Omega-3 Fresh Grilled Fish Macro Plate',
        subtitle: '54g Clean Protein • Lemon-herb fresh fillet with garlic greens',
        items: ['220g Seared Fresh Fish Fillet', '140g Jasmine Brown Rice', 'Green Beans & Broccoli', 'Caper Yogurt Dip'],
        calories: 510,
        proteinG: 54,
        carbsG: 42,
        fatG: 13,
        chefNote: 'Rich in EPA/DHA Omega-3s • Morning fresh catch',
      ),
      DailyMenu(
        id: 8,
        menuDate: today,
        category: 'gym_non_veg',
        nonVegType: 'eggs',
        mealSlot: 'lunch',
        title: 'Athlete Egg-White & Avocado Power Platter',
        subtitle: '48g Bioavailable Protein • 6 egg whites, 2 whole eggs & multigrain',
        items: ['6 Egg Whites + 2 Soft Eggs', 'Black Bean Quinoa Hash', 'Avocado Salsa & Spinach', '2 Multigrain Rotis'],
        calories: 495,
        proteinG: 48,
        carbsG: 38,
        fatG: 16,
        chefNote: 'Rapid-absorption post-workout amino profile',
      ),
    ];

    addons = [
      AddonItem(id: 1, name: 'Grilled Chicken Boost (150g)', description: 'Char-grilled peri-peri chicken breast extra portion', categoryTag: 'High Protein', isNonVeg: true, nonVegType: 'chicken', price: 119, calories: 240, proteinG: 38, isAvailable: true),
      AddonItem(id: 2, name: 'Farm Boiled Eggs (4 pcs)', description: 'Cracked black pepper & pink salt free-range eggs', categoryTag: 'Protein Add-on', isNonVeg: true, nonVegType: 'eggs', price: 59, calories: 280, proteinG: 24, isAvailable: true),
      AddonItem(id: 3, name: 'Fresh Fish Cutlet (120g)', description: 'Pan-seared fresh catch fillet spiced with coastal herbs', categoryTag: 'Fresh Catch', isNonVeg: true, nonVegType: 'fish', price: 139, calories: 210, proteinG: 26, isAvailable: true),
      AddonItem(id: 4, name: 'Tandoori Paneer Cubes (120g)', description: 'Low-fat malai paneer grilled with bell peppers', categoryTag: 'Veg Protein', isNonVeg: false, nonVegType: 'none', price: 99, calories: 220, proteinG: 21, isAvailable: true),
      AddonItem(id: 5, name: 'Whey & Almond Cocoa Shake', description: '24g protein chilled almond milk recovery shake', categoryTag: 'Gym Recovery', isNonVeg: false, nonVegType: 'none', price: 129, calories: 190, proteinG: 24, isAvailable: true),
      AddonItem(id: 6, name: 'Extra 2 Ghee Phulkas + Dal', description: 'Warm whole-wheat phulkas brushed with A2 cow ghee', categoryTag: 'Homestyle Extra', isNonVeg: false, nonVegType: 'none', price: 49, calories: 260, proteinG: 8, isAvailable: true),
    ];

    banners = [
      BannerItem(
        id: 1,
        title: 'Eat Healthy, Live Happy',
        subtitle: 'Traditional meals crafted for a healthier you!',
        ctaText: 'Explore Menu',
        placement: 'top',
        imageUrl: 'asset:veg_thali',
        targetAction: 'plans',
        sortOrder: 1,
      ),
      BannerItem(
        id: 2,
        title: 'High-Protein Gym Bowls',
        subtitle: '42g+ macro-tracked lunch delivered at 1:00 PM',
        ctaText: 'Try Gym Plan',
        placement: 'top',
        imageUrl: 'asset:gym_non_veg',
        targetAction: 'gym_non_veg',
        sortOrder: 2,
      ),
      BannerItem(
        id: 3,
        title: 'Special Plans',
        subtitle: 'Eat Smart. Live Better.',
        ctaText: 'View Plans',
        placement: 'bottom',
        imageUrl: 'asset:gym_veg',
        targetAction: 'plans',
        sortOrder: 3,
      ),
    ];

    notifications = [
      KitchenNotification(
        id: 1,
        title: "Today's Three Monkeys Kitchen Menu is Live!",
        body: 'Fresh Veg, Non-Veg (Chicken/Fresh Fish/Eggs) & Gym Macro Bowls are ready. Book add-ons before 11:00 AM!',
        notifType: 'menu',
        category: 'all',
        createdAt: DateTime.now().toIso8601String(),
      ),
    ];
  }
}
