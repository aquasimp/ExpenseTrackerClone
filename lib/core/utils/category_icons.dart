import 'package:material_ui/material_ui.dart';

/// Stable icon key -> IconData registry for Categories & Accounts.
abstract final class CategoryIcons {
  static const Map<String, IconData> registry = {
    'utensils': Icons.restaurant_rounded,
    'groceries': Icons.local_grocery_store_rounded,
    'shopping': Icons.shopping_cart_rounded,
    'entertainment': Icons.sports_esports_rounded,
    'travel': Icons.route_rounded,
    'bills': Icons.receipt_long_rounded,
    'rent': Icons.home_work_rounded,
    'health': Icons.medical_services_rounded,
    'education': Icons.school_rounded,
    'transport': Icons.directions_car_rounded,
    'salary': Icons.payments_rounded,
    'others': Icons.more_horiz_rounded,
    'coffee': Icons.local_cafe_rounded,
    'fuel': Icons.local_gas_station_rounded,
    'gift': Icons.card_giftcard_rounded,
    'fitness': Icons.fitness_center_rounded,
    'pets': Icons.pets_rounded,
    'subscription': Icons.subscriptions_rounded,
    'investment': Icons.trending_up_rounded,
    'freelance': Icons.laptop_mac_rounded,
    'bath': Icons.bathtub_rounded,
    'phone': Icons.smartphone_rounded,
    'flight': Icons.flight_takeoff_rounded,
    'bank': Icons.account_balance_rounded,
  };

  static IconData fromKey(String key) =>
      registry[key] ?? Icons.category_rounded;

  static List<MapEntry<String, IconData>> get allEntries =>
      registry.entries.toList(growable: false);
}
