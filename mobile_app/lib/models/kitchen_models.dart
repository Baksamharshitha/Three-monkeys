class UserProfile {
  final int id;
  final String name;
  final String phone;
  final String address;
  final String landmark;
  final String pincode;
  final double? latitude;
  final double? longitude;
  final double? distanceKm;
  final String preferredCategory;
  final String preferredNonVeg;
  final String dietaryNotes;

  UserProfile({
    required this.id,
    required this.name,
    required this.phone,
    required this.address,
    this.landmark = '',
    this.pincode = '',
    this.latitude,
    this.longitude,
    this.distanceKm,
    this.preferredCategory = 'veg',
    this.preferredNonVeg = 'chicken',
    this.dietaryNotes = '',
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
        id: (json['id'] as num?)?.toInt() ?? 1,
        name: json['name']?.toString() ?? '',
        phone: json['phone']?.toString() ?? '',
        address: json['address']?.toString() ?? '',
        landmark: json['landmark']?.toString() ?? '',
        pincode: json['pincode']?.toString() ?? '',
        latitude: (json['latitude'] as num?)?.toDouble(),
        longitude: (json['longitude'] as num?)?.toDouble(),
        distanceKm: (json['distance_km'] as num?)?.toDouble(),
        preferredCategory: json['preferred_category']?.toString() ?? 'veg',
        preferredNonVeg: json['preferred_non_veg']?.toString() ?? 'chicken',
        dietaryNotes: json['dietary_notes']?.toString() ?? '',
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'phone': phone,
        'address': address,
        'landmark': landmark,
        'pincode': pincode,
        'latitude': latitude,
        'longitude': longitude,
        'distance_km': distanceKm,
        'preferred_category': preferredCategory,
        'preferred_non_veg': preferredNonVeg,
        'dietary_notes': dietaryNotes,
      };
}

class DailyMenu {
  final int id;
  final String menuDate;
  final String category;
  final String nonVegType;
  final String mealSlot;
  final String title;
  final String subtitle;
  final List<String> items;
  final int calories;
  final int proteinG;
  final int carbsG;
  final int fatG;
  final String chefNote;

  DailyMenu({
    required this.id,
    required this.menuDate,
    required this.category,
    required this.nonVegType,
    required this.mealSlot,
    required this.title,
    required this.subtitle,
    required this.items,
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    required this.chefNote,
  });

  factory DailyMenu.fromJson(Map<String, dynamic> json) => DailyMenu(
        id: (json['id'] as num?)?.toInt() ?? 0,
        menuDate: json['menu_date']?.toString() ?? '',
        category: json['category']?.toString() ?? 'veg',
        nonVegType: json['non_veg_type']?.toString() ?? 'none',
        mealSlot: json['meal_slot']?.toString() ?? 'lunch',
        title: json['title']?.toString() ?? '',
        subtitle: json['subtitle']?.toString() ?? '',
        items: (json['items'] as List<dynamic>? ?? []).map((e) => e.toString()).toList(),
        calories: (json['calories'] as num?)?.toInt() ?? 550,
        proteinG: (json['protein_g'] as num?)?.toInt() ?? 24,
        carbsG: (json['carbs_g'] as num?)?.toInt() ?? 60,
        fatG: (json['fat_g'] as num?)?.toInt() ?? 16,
        chefNote: json['chef_note']?.toString() ?? '',
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'menu_date': menuDate,
        'category': category,
        'non_veg_type': nonVegType,
        'meal_slot': mealSlot,
        'title': title,
        'subtitle': subtitle,
        'items': items,
        'calories': calories,
        'protein_g': proteinG,
        'carbs_g': carbsG,
        'fat_g': fatG,
        'chef_note': chefNote,
      };
}

class CalendarDay {
  final String date;
  final String weekday;
  final int dayNum;
  final String state; // held, delivered, today, carried_forward, scheduled
  final bool isHeld;
  final bool isCarriedForward;
  final bool canToggleHold;

  CalendarDay({
    required this.date,
    required this.weekday,
    required this.dayNum,
    required this.state,
    required this.isHeld,
    required this.isCarriedForward,
    required this.canToggleHold,
  });

  factory CalendarDay.fromJson(Map<String, dynamic> json) => CalendarDay(
        date: json['date']?.toString() ?? '',
        weekday: json['weekday']?.toString() ?? '',
        dayNum: (json['day_num'] as num?)?.toInt() ?? 1,
        state: json['state']?.toString() ?? 'scheduled',
        isHeld: json['is_held'] == true,
        isCarriedForward: json['is_carried_forward'] == true,
        canToggleHold: json['can_toggle_hold'] == true,
      );
}

class SubscriptionRecord {
  final int id;
  final int userId;
  final String? userName;
  final String? userPhone;
  final String? userAddress;
  final String planType;
  final String category;
  final String nonVegType;
  final String mealSlot;
  final String startDate;
  final int durationDays;
  final String baseEndDate;
  final String effectiveEndDate;
  final double amountPaid;
  final String paymentMethod;
  final String paymentRef;
  final String status;
  final String todayKitchenStatus;
  final List<String> heldDates;
  final int heldCount;
  final int deliveredCount;
  final int remainingMeals;
  final bool todayIsHeld;
  final List<CalendarDay> calendarDays;
  final String? menuTitle;
  final List<String> menuItems;

  SubscriptionRecord({
    required this.id,
    required this.userId,
    this.userName,
    this.userPhone,
    this.userAddress,
    required this.planType,
    required this.category,
    required this.nonVegType,
    required this.mealSlot,
    required this.startDate,
    required this.durationDays,
    required this.baseEndDate,
    required this.effectiveEndDate,
    required this.amountPaid,
    required this.paymentMethod,
    required this.paymentRef,
    required this.status,
    required this.todayKitchenStatus,
    required this.heldDates,
    required this.heldCount,
    required this.deliveredCount,
    required this.remainingMeals,
    required this.todayIsHeld,
    required this.calendarDays,
    this.menuTitle,
    this.menuItems = const [],
  });

  factory SubscriptionRecord.fromJson(Map<String, dynamic> json) => SubscriptionRecord(
        id: (json['id'] as num?)?.toInt() ?? 0,
        userId: (json['user_id'] as num?)?.toInt() ?? 0,
        userName: json['user_name']?.toString(),
        userPhone: json['user_phone']?.toString(),
        userAddress: json['user_address']?.toString(),
        planType: json['plan_type']?.toString() ?? 'weekly',
        category: json['category']?.toString() ?? 'veg',
        nonVegType: json['non_veg_type']?.toString() ?? 'none',
        mealSlot: json['meal_slot']?.toString() ?? 'lunch',
        startDate: json['start_date']?.toString() ?? '',
        durationDays: (json['duration_days'] as num?)?.toInt() ?? 7,
        baseEndDate: json['base_end_date']?.toString() ?? '',
        effectiveEndDate: json['effective_end_date']?.toString() ?? '',
        amountPaid: (json['amount_paid'] as num?)?.toDouble() ?? 0,
        paymentMethod: json['payment_method']?.toString() ?? 'UPI',
        paymentRef: json['payment_ref']?.toString() ?? '',
        status: json['status']?.toString() ?? 'active',
        todayKitchenStatus: json['today_kitchen_status']?.toString() ?? 'preparing',
        heldDates: (json['held_dates'] as List<dynamic>? ?? []).map((e) => e.toString()).toList(),
        heldCount: (json['held_count'] as num?)?.toInt() ?? 0,
        deliveredCount: (json['delivered_count'] as num?)?.toInt() ?? 0,
        remainingMeals: (json['remaining_meals'] as num?)?.toInt() ?? 0,
        todayIsHeld: json['today_is_held'] == true,
        calendarDays: (json['calendar_days'] as List<dynamic>? ?? [])
            .map((e) => CalendarDay.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        menuTitle: json['menu_title']?.toString(),
        menuItems: (json['menu_items'] as List<dynamic>? ?? []).map((e) => e.toString()).toList(),
      );
}

class AddonWindow {
  final String kitchenTime;
  final String cutoffTime;
  final bool isBeforeCutoff;
  final int secondsRemaining;
  final bool isDemoClock;

  AddonWindow({
    required this.kitchenTime,
    required this.cutoffTime,
    required this.isBeforeCutoff,
    required this.secondsRemaining,
    required this.isDemoClock,
  });

  factory AddonWindow.fromJson(Map<String, dynamic> json) => AddonWindow(
        kitchenTime: json['kitchen_time']?.toString() ?? '10:00',
        cutoffTime: json['cutoff_time']?.toString() ?? '11:00',
        isBeforeCutoff: json['is_before_cutoff'] == true,
        secondsRemaining: (json['seconds_remaining'] as num?)?.toInt() ?? 0,
        isDemoClock: json['is_demo_clock'] == true,
      );
}

class AddonItem {
  final int id;
  final String name;
  final String description;
  final String categoryTag;
  final bool isNonVeg;
  final String nonVegType;
  final double price;
  final int calories;
  final int proteinG;
  final String imageUrl;
  final bool isAvailable;

  AddonItem({
    required this.id,
    required this.name,
    required this.description,
    required this.categoryTag,
    required this.isNonVeg,
    required this.nonVegType,
    required this.price,
    required this.calories,
    required this.proteinG,
    this.imageUrl = '',
    required this.isAvailable,
  });

  factory AddonItem.fromJson(Map<String, dynamic> json) => AddonItem(
        id: (json['id'] as num?)?.toInt() ?? 0,
        name: json['name']?.toString() ?? '',
        description: json['description']?.toString() ?? '',
        categoryTag: json['category_tag']?.toString() ?? '',
        isNonVeg: json['is_non_veg'] == 1 || json['is_non_veg'] == true,
        nonVegType: json['non_veg_type']?.toString() ?? 'none',
        price: (json['price'] as num?)?.toDouble() ?? 0,
        calories: (json['calories'] as num?)?.toInt() ?? 150,
        proteinG: (json['protein_g'] as num?)?.toInt() ?? 10,
        imageUrl: json['image_url']?.toString() ?? '',
        isAvailable: json['is_available'] == 1 || json['is_available'] == true,
      );
}

class AddonOrder {
  final int id;
  final String? userName;
  final String? userPhone;
  final String orderDate;
  final List<Map<String, dynamic>> items;
  final double totalAmount;
  final String paymentMethod;
  final String paymentRef;
  final String paymentStatus;
  final String kitchenStatus;

  AddonOrder({
    required this.id,
    this.userName,
    this.userPhone,
    required this.orderDate,
    required this.items,
    required this.totalAmount,
    required this.paymentMethod,
    required this.paymentRef,
    required this.paymentStatus,
    required this.kitchenStatus,
  });

  factory AddonOrder.fromJson(Map<String, dynamic> json) => AddonOrder(
        id: (json['id'] as num?)?.toInt() ?? 0,
        userName: json['user_name']?.toString(),
        userPhone: json['user_phone']?.toString(),
        orderDate: json['order_date']?.toString() ?? '',
        items: (json['items'] as List<dynamic>? ?? [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList(),
        totalAmount: (json['total_amount'] as num?)?.toDouble() ?? 0,
        paymentMethod: json['payment_method']?.toString() ?? 'UPI',
        paymentRef: json['payment_ref']?.toString() ?? '',
        paymentStatus: json['payment_status']?.toString() ?? 'paid',
        kitchenStatus: json['kitchen_status']?.toString() ?? 'preparing',
      );
}

class KitchenNotification {
  final int id;
  final String title;
  final String body;
  final String notifType;
  final String category;
  final String createdAt;

  KitchenNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.notifType,
    required this.category,
    required this.createdAt,
  });

  factory KitchenNotification.fromJson(Map<String, dynamic> json) => KitchenNotification(
        id: (json['id'] as num?)?.toInt() ?? 0,
        title: json['title']?.toString() ?? '',
        body: json['body']?.toString() ?? '',
        notifType: json['notif_type']?.toString() ?? 'menu',
        category: json['category']?.toString() ?? 'all',
        createdAt: json['created_at']?.toString() ?? '',
      );
}

class BannerItem {
  final int id;
  final String title;
  final String subtitle;
  final String ctaText;
  final String placement; // top | bottom
  final String imageUrl;
  final String targetAction;
  final int sortOrder;

  BannerItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.ctaText,
    required this.placement,
    required this.imageUrl,
    required this.targetAction,
    this.sortOrder = 0,
  });

  factory BannerItem.fromJson(Map<String, dynamic> json) => BannerItem(
        id: (json['id'] as num?)?.toInt() ?? 0,
        title: json['title']?.toString() ?? '',
        subtitle: json['subtitle']?.toString() ?? '',
        ctaText: json['cta_text']?.toString() ?? 'Explore Menu',
        placement: json['placement']?.toString() ?? 'top',
        imageUrl: json['image_url']?.toString() ?? '',
        targetAction: json['target_action']?.toString() ?? 'plans',
        sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
      );
}

class SavedAddress {
  final int id;
  final int userId;
  final String label;
  final String name;
  final String address;
  final String landmark;
  final String pincode;
  final double? latitude;
  final double? longitude;
  final double? distanceKm;
  final String dietaryNotes;
  final bool isDefault;

  SavedAddress({
    required this.id,
    this.userId = 1,
    this.label = 'Home',
    required this.name,
    required this.address,
    this.landmark = '',
    this.pincode = '',
    this.latitude,
    this.longitude,
    this.distanceKm,
    this.dietaryNotes = '',
    this.isDefault = false,
  });

  factory SavedAddress.fromJson(Map<String, dynamic> json) => SavedAddress(
        id: (json['id'] as num?)?.toInt() ?? 0,
        userId: (json['user_id'] as num?)?.toInt() ?? 1,
        label: json['label']?.toString() ?? 'Home',
        name: json['name']?.toString() ?? '',
        address: json['address']?.toString() ?? '',
        landmark: json['landmark']?.toString() ?? '',
        pincode: json['pincode']?.toString() ?? '',
        latitude: (json['latitude'] as num?)?.toDouble(),
        longitude: (json['longitude'] as num?)?.toDouble(),
        distanceKm: (json['distance_km'] as num?)?.toDouble(),
        dietaryNotes: json['dietary_notes']?.toString() ?? '',
        isDefault: json['is_default'] == true || json['is_default'] == 1,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'user_id': userId,
        'label': label,
        'name': name,
        'address': address,
        'landmark': landmark,
        'pincode': pincode,
        'latitude': latitude,
        'longitude': longitude,
        'distance_km': distanceKm,
        'dietary_notes': dietaryNotes,
        'is_default': isDefault,
      };
}
