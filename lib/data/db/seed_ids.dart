import 'package:uuid/uuid.dart';

/// Deterministic UUID v5 identifiers for built-in default seeds so that
/// fresh installs on different devices map to identical seed IDs during sync.
abstract final class SeedIds {
  static const _ns = '6ba7b811-9dad-11d1-80b4-00c04fd430c8'; // URL namespace
  static const _uuid = Uuid();

  static String v5(String key) => _uuid.v5(_ns, 'gistmoney.$key');

  static final String cashAccountId = v5('account.cash');

  static final String catFood = v5('cat.food_dining');
  static final String catGroceries = v5('cat.groceries');
  static final String catShopping = v5('cat.shopping');
  static final String catEntertainment = v5('cat.entertainment');
  static final String catTravel = v5('cat.travel');
  static final String catBills = v5('cat.bills');
  static final String catRent = v5('cat.rent');
  static final String catHealth = v5('cat.health');
  static final String catEducation = v5('cat.education');
  static final String catTransport = v5('cat.transport');
  static final String catSalary = v5('cat.salary');
  static final String catOthers = v5('cat.others');

  static final String tagVacation = v5('tag.vacation');
  static final String tagAmazon = v5('tag.amazon');
  static final String tagBusiness = v5('tag.business');
}
