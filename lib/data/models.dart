import 'dart:ui' show Color;

// ---------------------------------------------------------------------------
// Parsing helpers (backend se kabhi int "5" string mein aa jaye to bhi na toote)
// ---------------------------------------------------------------------------
int asInt(dynamic v, [int d = 0]) => v is int ? v : (v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? d);
int? asIntN(dynamic v) => v == null ? null : (v is int ? v : (v is num ? v.toInt() : int.tryParse('$v')));
double asDouble(dynamic v, [double d = 0]) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? d;
double? asDoubleN(dynamic v) => v == null ? null : (v is num ? v.toDouble() : double.tryParse('$v'));
String? asStr(dynamic v) => v == null || '$v'.isEmpty ? null : '$v';
bool asBool(dynamic v, [bool d = false]) => v == null ? d : (v == true || v == 1 || v == '1' || v == 'true');
DateTime? asDate(dynamic v) => v == null ? null : DateTime.tryParse('$v')?.toLocal();
Map<String, dynamic> asMap(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
List<Map<String, dynamic>> asList(dynamic v) =>
    v is List ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : <Map<String, dynamic>>[];

Color? hexColor(String? hex) {
  if (hex == null || hex.length < 7) return null;
  final v = int.tryParse(hex.replaceFirst('#', ''), radix: 16);
  return v == null ? null : Color(0xFF000000 | v);
}

class Option {
  final String value, label;
  const Option(this.value, this.label);
  factory Option.fromJson(Map<String, dynamic> j) => Option('${j['value']}', '${j['label'] ?? j['value']}');
}

// ---------------------------------------------------------------------------
class AppUser {
  final int id;
  final String? name, email, avatarUrl, gender, dob, bloodGroup, address, city, state, pincode;
  final String? emergencyName, emergencyMobile;
  final String mobile;
  final bool allowCalls;
  final Map<String, bool> notificationPrefs;
  final Map<String, dynamic> preferences;
  final int profileCompletion;
  final Map<String, int> counts;

  AppUser({
    required this.id,
    required this.mobile,
    this.name,
    this.email,
    this.avatarUrl,
    this.gender,
    this.dob,
    this.bloodGroup,
    this.address,
    this.city,
    this.state,
    this.pincode,
    this.emergencyName,
    this.emergencyMobile,
    this.allowCalls = true,
    this.notificationPrefs = const {},
    this.preferences = const {},
    this.profileCompletion = 0,
    this.counts = const {},
  });

  String get displayName => (name ?? '').trim().isEmpty ? 'there' : name!.trim().split(' ').first;
  String get initials {
    final n = (name ?? '').trim();
    if (n.isEmpty) return '?';
    final parts = n.split(RegExp(r'\s+'));
    return (parts.first[0] + (parts.length > 1 ? parts.last[0] : '')).toUpperCase();
  }

  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
        id: asInt(j['id']),
        mobile: '${j['mobile'] ?? ''}',
        name: asStr(j['name']),
        email: asStr(j['email']),
        avatarUrl: asStr(j['avatar_url']),
        gender: asStr(j['gender']),
        dob: asStr(j['dob']),
        bloodGroup: asStr(j['blood_group']),
        address: asStr(j['address']),
        city: asStr(j['city']),
        state: asStr(j['state']),
        pincode: asStr(j['pincode']),
        emergencyName: asStr(j['emergency_contact_name']),
        emergencyMobile: asStr(j['emergency_contact_mobile']),
        allowCalls: asBool(j['allow_calls'], true),
        notificationPrefs: asMap(j['notification_prefs']).map((k, v) => MapEntry(k, asBool(v, true))),
        preferences: asMap(j['preferences']),
        profileCompletion: asInt(j['profile_completion']),
        counts: asMap(j['counts']).map((k, v) => MapEntry(k, asInt(v))),
      );
}

// ---------------------------------------------------------------------------
class AppConfigData {
  final List<Option> vehicleTypes, fuelTypes, paymentModes;
  final List<String> bloodGroups;
  final String brandName;
  final String? tagline, logoUrl, playStoreUrl, supportEmail, supportPhone, privacyUrl, termsUrl;
  final String minVersion, latestVersion;
  final bool forceUpdate;
  final bool mapsSearch; // server par Google Places/Routes key hai?
  final bool loginFirebase; // Admin ne Firebase Phone Auth ON kiya hai?
  final bool stickerRequired; // Gaadi add karne se pehle shop wala sticker scan karna zaroori

  AppConfigData({
    required this.vehicleTypes,
    required this.fuelTypes,
    required this.paymentModes,
    required this.bloodGroups,
    required this.brandName,
    this.tagline,
    this.logoUrl,
    this.playStoreUrl,
    this.supportEmail,
    this.supportPhone,
    this.privacyUrl,
    this.termsUrl,
    this.minVersion = '1.0.0',
    this.latestVersion = '1.0.0',
    this.forceUpdate = false,
    this.mapsSearch = false,
    this.loginFirebase = false,
    this.stickerRequired = true,
  });

  /// Server na mile to bhi app chale
  factory AppConfigData.fallback() => AppConfigData.fromJson({});

  factory AppConfigData.fromJson(Map<String, dynamic> j) {
    List<Option> opts(dynamic v, List<List<String>> def) {
      final l = asList(v).map(Option.fromJson).toList();
      return l.isNotEmpty ? l : def.map((e) => Option(e[0], e[1])).toList();
    }

    final brand = asMap(j['brand']);
    final app = asMap(j['app']);
    return AppConfigData(
      vehicleTypes: opts(j['vehicle_types'], [
        ['car', 'Car'], ['bike', 'Bike'], ['scooter', 'Scooter'], ['truck', 'Truck'],
        ['auto', 'Auto'], ['bus', 'Bus'], ['tractor', 'Tractor'], ['other', 'Other'],
      ]),
      fuelTypes: opts(j['fuel_types'], [
        ['petrol', 'Petrol'], ['diesel', 'Diesel'], ['cng', 'CNG'], ['lpg', 'LPG'], ['electric', 'Electric'], ['hybrid', 'Hybrid'],
      ]),
      paymentModes: opts(j['payment_modes'], [
        ['cash', 'Cash'], ['upi', 'UPI'], ['card', 'Card'], ['netbanking', 'Net Banking'], ['other', 'Other'],
      ]),
      bloodGroups: (j['blood_groups'] is List)
          ? (j['blood_groups'] as List).map((e) => '$e').toList()
          : const ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'],
      brandName: asStr(brand['name']) ?? 'VehiclesBuddy',
      tagline: asStr(brand['tagline']),
      logoUrl: asStr(brand['logo_url']),
      playStoreUrl: asStr(app['play_store_url']),
      supportEmail: asStr(app['support_email']),
      supportPhone: asStr(app['support_phone']),
      privacyUrl: asStr(app['privacy_url']),
      termsUrl: asStr(app['terms_url']),
      minVersion: asStr(app['min_version']) ?? '1.0.0',
      latestVersion: asStr(app['latest_version']) ?? '1.0.0',
      forceUpdate: asBool(app['force_update']),
      mapsSearch: asBool(asMap(j['maps'])['search']),
      loginFirebase: asBool(asMap(j['login'])['firebase']),
      stickerRequired: asMap(j['vehicle'])['sticker_required'] == null ? true : asBool(asMap(j['vehicle'])['sticker_required']),
    );
  }
}

// ---------------------------------------------------------------------------
class QrInfo {
  final String token, url, status;
  final String? serial, source, pngUrl, pdfUrl;
  final int version, scanCount;

  QrInfo({required this.token, required this.url, required this.status, this.serial, this.source, this.pngUrl, this.pdfUrl, this.version = 1, this.scanCount = 0});

  bool get isStock => source == 'stock';

  factory QrInfo.fromJson(Map<String, dynamic> j) => QrInfo(
        token: '${j['token'] ?? ''}',
        url: '${j['url'] ?? ''}',
        status: '${j['status'] ?? 'active'}',
        serial: asStr(j['serial']),
        source: asStr(j['source']),
        pngUrl: asStr(j['png_url']),
        pdfUrl: asStr(j['pdf_url']),
        version: asInt(j['version'], 1),
        scanCount: asInt(j['scan_count']),
      );
}

class Vehicle {
  final int id;
  final String regNumber, displayName, vehicleType, status;
  final String? nickname, brand, model, color, fuelType, purchaseDate, photoUrl;
  final int? year, odometer;
  final QrInfo? qr;
  final double thisMonthExpense, totalExpense;
  final int documentsCount, documentAlerts;
  final bool needsDetails; // sticker web se activate hua, sirf number hai
  final FamilyContact? family; // ek rishtedaar ka number (optional)
  // Family sharing: owner | full | view
  final String access;
  final String? sharedByName;
  final int membersCount;

  bool get isShared => access != 'owner';
  bool get isOwner => access == 'owner';
  bool get canEdit => access == 'owner' || access == 'full';

  Vehicle({
    required this.id,
    required this.regNumber,
    required this.displayName,
    required this.vehicleType,
    this.status = 'active',
    this.nickname,
    this.brand,
    this.model,
    this.color,
    this.fuelType,
    this.purchaseDate,
    this.photoUrl,
    this.year,
    this.odometer,
    this.qr,
    this.thisMonthExpense = 0,
    this.totalExpense = 0,
    this.documentsCount = 0,
    this.documentAlerts = 0,
    this.needsDetails = false,
    this.family,
    this.access = 'owner',
    this.sharedByName,
    this.membersCount = 0,
  });

  String get subtitle {
    final bm = [brand, model].whereType<String>().where((e) => e.isNotEmpty).join(' ');
    if (nickname != null && bm.isNotEmpty) return bm;
    return [vehicleType[0].toUpperCase() + vehicleType.substring(1), if (fuelType != null) fuelType![0].toUpperCase() + fuelType!.substring(1)]
        .join(' · ');
  }

  factory Vehicle.fromJson(Map<String, dynamic> j) => Vehicle(
        id: asInt(j['id']),
        regNumber: '${j['reg_number'] ?? ''}',
        displayName: asStr(j['display_name']) ?? '${j['reg_number'] ?? ''}',
        vehicleType: asStr(j['vehicle_type']) ?? 'car',
        status: asStr(j['status']) ?? 'active',
        nickname: asStr(j['nickname']),
        brand: asStr(j['brand']),
        model: asStr(j['model']),
        color: asStr(j['color']),
        fuelType: asStr(j['fuel_type']),
        purchaseDate: asStr(j['purchase_date']),
        photoUrl: asStr(j['photo_url']),
        year: asIntN(j['manufacturing_year']),
        odometer: asIntN(j['odometer']),
        qr: j['active_qr'] is Map ? QrInfo.fromJson(asMap(j['active_qr'])) : null,
        thisMonthExpense: asDouble(j['this_month_expense']),
        totalExpense: asDouble(j['total_expense']),
        documentsCount: asInt(j['documents_count']),
        documentAlerts: asInt(j['document_alerts']),
        needsDetails: asBool(j['needs_details']),
        family: j['emergency_contact'] is Map ? FamilyContact.fromJson(asMap(j['emergency_contact'])) : null,
        access: asStr(j['access']) ?? 'owner',
        sharedByName: j['shared_by'] is Map ? asStr(asMap(j['shared_by'])['name']) : asStr(j['shared_by']),
        membersCount: asInt(j['members_count']),
      );
}

/// Gaadi ke saath ek rishtedaar. Owner chahe to scan page par emergency mein "Call family" dikhta hai.
class FamilyContact {
  final String mobile;
  final String? name, relation;
  final bool showOnScan;
  const FamilyContact({required this.mobile, this.name, this.relation, this.showOnScan = true});

  String get label => [name, if (relation != null && relation!.isNotEmpty) '($relation)'].whereType<String>().where((e) => e.isNotEmpty).join(' ');

  factory FamilyContact.fromJson(Map<String, dynamic> j) => FamilyContact(
        mobile: '${j['mobile'] ?? ''}',
        name: asStr(j['name']),
        relation: asStr(j['relation']),
        showOnScan: j['show_on_scan'] == null ? true : asBool(j['show_on_scan']),
      );
}

class FuelStats {
  final double totalAmount, totalQuantity;
  final int fillCount;
  final double? averagePrice, averageMileage, lastMileage;
  final String unit;
  final int trackedKm;

  FuelStats({this.totalAmount = 0, this.totalQuantity = 0, this.fillCount = 0, this.averagePrice, this.averageMileage, this.lastMileage, this.unit = 'km/l', this.trackedKm = 0});

  factory FuelStats.fromJson(Map<String, dynamic> j) => FuelStats(
        totalAmount: asDouble(j['total_amount']),
        totalQuantity: asDouble(j['total_quantity']),
        fillCount: asInt(j['fill_count']),
        averagePrice: asDoubleN(j['average_price']),
        averageMileage: asDoubleN(j['average_mileage']),
        lastMileage: asDoubleN(j['last_mileage']),
        unit: asStr(j['mileage_unit']) ?? 'km/l',
        trackedKm: asInt(j['tracked_distance_km']),
      );
}

class VehicleDetail {
  final Vehicle vehicle;
  final double totalExpense, thisMonthExpense, thisYearExpense;
  final FuelStats fuel;
  final int docsCount, docsExpired, docsExpiring;
  final List<MonthPoint> trend;
  final List<Expense> recentExpenses;
  final List<Doc> documents;
  final List<VehicleMemberLink> members; // sirf malik ko

  VehicleDetail({
    required this.vehicle,
    required this.totalExpense,
    required this.thisMonthExpense,
    required this.thisYearExpense,
    required this.fuel,
    required this.docsCount,
    required this.docsExpired,
    required this.docsExpiring,
    required this.trend,
    required this.recentExpenses,
    required this.documents,
    this.members = const [],
  });

  factory VehicleDetail.fromJson(Map<String, dynamic> j) {
    final s = asMap(j['stats']);
    return VehicleDetail(
      vehicle: Vehicle.fromJson(j),
      totalExpense: asDouble(s['total_expense']),
      thisMonthExpense: asDouble(s['this_month_expense']),
      thisYearExpense: asDouble(s['this_year_expense']),
      fuel: FuelStats.fromJson(asMap(s['fuel'])),
      docsCount: asInt(s['documents_count']),
      docsExpired: asInt(s['documents_expired']),
      docsExpiring: asInt(s['documents_expiring']),
      trend: asList(j['monthly_trend']).map(MonthPoint.fromJson).toList(),
      recentExpenses: asList(j['recent_expenses']).map(Expense.fromJson).toList(),
      documents: asList(j['documents']).map(Doc.fromJson).toList(),
      members: asList(j['members']).map(VehicleMemberLink.fromJson).toList(),
    );
  }
}

// ---------------------------------------------------------------------------
// Family sharing

String accessLabel(String a) => a == 'view' ? 'View only' : (a == 'owner' ? 'Owner' : 'Full access');

class VehicleMemberLink {
  final int memberId;
  final String name, mobile, access;
  final String? relation;
  final bool joined;
  const VehicleMemberLink({required this.memberId, required this.name, required this.mobile, required this.access, this.relation, this.joined = false});
  factory VehicleMemberLink.fromJson(Map<String, dynamic> j) => VehicleMemberLink(
        memberId: asInt(j['member_id']),
        name: '${j['name'] ?? ''}',
        mobile: '${j['mobile'] ?? ''}',
        access: asStr(j['access']) ?? 'full',
        relation: asStr(j['relation']),
        joined: asBool(j['joined']),
      );
}

class SharedVehicleRef {
  final int id;
  final String regNumber, displayName, access;
  final String? vehicleType;
  const SharedVehicleRef({required this.id, required this.regNumber, required this.displayName, required this.access, this.vehicleType});
  factory SharedVehicleRef.fromJson(Map<String, dynamic> j) => SharedVehicleRef(
        id: asInt(j['id']),
        regNumber: '${j['reg_number'] ?? ''}',
        displayName: asStr(j['display_name']) ?? '${j['reg_number'] ?? ''}',
        access: asStr(j['access']) ?? 'full',
        vehicleType: asStr(j['vehicle_type']),
      );
}

class FamilyMember {
  final int id;
  final String name, mobile;
  final String? relation;
  final bool joined, paused;
  final List<SharedVehicleRef> vehicles;
  const FamilyMember({required this.id, required this.name, required this.mobile, this.relation, this.joined = false, this.paused = false, this.vehicles = const []});
  factory FamilyMember.fromJson(Map<String, dynamic> j) => FamilyMember(
        id: asInt(j['id']),
        name: '${j['name'] ?? ''}',
        mobile: '${j['mobile'] ?? ''}',
        relation: asStr(j['relation']),
        joined: asBool(j['joined']),
        paused: asBool(j['paused']),
        vehicles: asList(j['vehicles']).map(SharedVehicleRef.fromJson).toList(),
      );
  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    return (parts.first[0] + (parts.length > 1 ? parts.last[0] : '')).toUpperCase();
  }
}

class FamilyOwnerVehicle {
  final int id, membersCount;
  final String regNumber, displayName, vehicleType;
  const FamilyOwnerVehicle({required this.id, required this.regNumber, required this.displayName, required this.vehicleType, this.membersCount = 0});
  factory FamilyOwnerVehicle.fromJson(Map<String, dynamic> j) => FamilyOwnerVehicle(
        id: asInt(j['id']),
        regNumber: '${j['reg_number'] ?? ''}',
        displayName: asStr(j['display_name']) ?? '${j['reg_number'] ?? ''}',
        vehicleType: asStr(j['vehicle_type']) ?? 'car',
        membersCount: asInt(j['members_count']),
      );
}

class SharedWithMe {
  final int memberId;
  final String ownerName;
  final String? ownerMobile;
  final List<SharedVehicleRef> vehicles;
  const SharedWithMe({required this.memberId, required this.ownerName, this.ownerMobile, this.vehicles = const []});
  factory SharedWithMe.fromJson(Map<String, dynamic> j) {
    final o = asMap(j['owner']);
    return SharedWithMe(
      memberId: asInt(j['member_id']),
      ownerName: asStr(o['name']) ?? 'Family',
      ownerMobile: asStr(o['mobile']),
      vehicles: asList(j['vehicles']).map(SharedVehicleRef.fromJson).toList(),
    );
  }
}

class FamilyData {
  final bool enabled, canAdd;
  final int maxMembers, maxPerVehicle, usedMembers; // 0 = unlimited
  final List<String> relations;
  final List<FamilyMember> members;
  final List<FamilyOwnerVehicle> vehicles;
  final List<SharedWithMe> sharedWithMe;
  const FamilyData({
    this.enabled = false,
    this.canAdd = false,
    this.maxMembers = 0,
    this.maxPerVehicle = 0,
    this.usedMembers = 0,
    this.relations = const [],
    this.members = const [],
    this.vehicles = const [],
    this.sharedWithMe = const [],
  });
  factory FamilyData.fromJson(Map<String, dynamic> j) {
    final l = asMap(j['limits']);
    return FamilyData(
      enabled: asBool(l['enabled']),
      canAdd: asBool(l['can_add']),
      maxMembers: asInt(l['max_members']),
      maxPerVehicle: asInt(l['max_per_vehicle']),
      usedMembers: asInt(l['used_members']),
      relations: j['relations'] is List ? (j['relations'] as List).map((e) => '$e').toList() : const [],
      members: asList(j['members']).map(FamilyMember.fromJson).toList(),
      vehicles: asList(j['vehicles']).map(FamilyOwnerVehicle.fromJson).toList(),
      sharedWithMe: asList(j['shared_with_me']).map(SharedWithMe.fromJson).toList(),
    );
  }
}

// ---------------------------------------------------------------------------
class ExpenseCategory {
  final int id;
  final String name, slug;
  final String? icon, color;
  final bool isFuel, isCustom;

  ExpenseCategory({required this.id, required this.name, required this.slug, this.icon, this.color, this.isFuel = false, this.isCustom = false});

  factory ExpenseCategory.fromJson(Map<String, dynamic> j) => ExpenseCategory(
        id: asInt(j['id']),
        name: '${j['name'] ?? ''}',
        slug: asStr(j['slug']) ?? '',
        icon: asStr(j['icon']),
        color: asStr(j['color']),
        isFuel: asBool(j['is_fuel']),
        isCustom: asBool(j['is_custom']),
      );
}

class Expense {
  final int id, vehicleId, categoryId;
  final double amount;
  final DateTime date;
  final String? title, paymentMode, vendor, notes, receiptUrl;
  final int? odometer;
  final double? fuelQuantity, fuelPrice;
  final bool? fullTank;
  final ExpenseCategory? category;
  final String? vehicleReg, vehicleName;
  final AddedBy? addedBy;

  Expense({
    required this.id,
    required this.vehicleId,
    required this.categoryId,
    required this.amount,
    required this.date,
    this.title,
    this.paymentMode,
    this.vendor,
    this.notes,
    this.receiptUrl,
    this.odometer,
    this.fuelQuantity,
    this.fuelPrice,
    this.fullTank,
    this.category,
    this.vehicleReg,
    this.vehicleName,
    this.addedBy,
  });

  String get label => (title ?? '').isNotEmpty ? title! : (category?.name ?? 'Expense');

  factory Expense.fromJson(Map<String, dynamic> j) {
    final v = asMap(j['vehicle']);
    return Expense(
      id: asInt(j['id']),
      vehicleId: asInt(j['vehicle_id']),
      categoryId: asInt(j['category_id']),
      amount: asDouble(j['amount']),
      date: asDate(j['expense_date']) ?? DateTime.now(),
      title: asStr(j['title']),
      paymentMode: asStr(j['payment_mode']),
      vendor: asStr(j['vendor']),
      notes: asStr(j['notes']),
      receiptUrl: asStr(j['receipt_url']),
      odometer: asIntN(j['odometer']),
      fuelQuantity: asDoubleN(j['fuel_quantity']),
      fuelPrice: asDoubleN(j['fuel_price']),
      fullTank: j['is_full_tank'] == null ? null : asBool(j['is_full_tank']),
      category: j['category'] is Map ? ExpenseCategory.fromJson(asMap(j['category'])) : null,
      vehicleReg: asStr(v['reg_number']),
      vehicleName: asStr(v['display_name']),
      addedBy: AddedBy.fromJson(j['added_by']),
    );
  }
}

class CategorySlice {
  final int categoryId;
  final String name;
  final String? icon, color;
  final double total, percent;
  final int count;
  CategorySlice({required this.categoryId, required this.name, this.icon, this.color, required this.total, required this.percent, this.count = 0});
  factory CategorySlice.fromJson(Map<String, dynamic> j) => CategorySlice(
        categoryId: asInt(j['category_id']),
        name: '${j['name'] ?? ''}',
        icon: asStr(j['icon']),
        color: asStr(j['color']),
        total: asDouble(j['total']),
        percent: asDouble(j['percent']),
        count: asInt(j['count']),
      );
}

class MonthPoint {
  final String month, label;
  final double total;
  MonthPoint(this.month, this.label, this.total);
  factory MonthPoint.fromJson(Map<String, dynamic> j) => MonthPoint('${j['month']}', '${j['label']}', asDouble(j['total']));
}

class VehicleSlice {
  final int vehicleId;
  final String reg, name;
  final double total, percent;
  VehicleSlice(this.vehicleId, this.reg, this.name, this.total, this.percent);
  factory VehicleSlice.fromJson(Map<String, dynamic> j) => VehicleSlice(
      asInt(j['vehicle_id']), '${j['reg_number'] ?? ''}', '${j['display_name'] ?? ''}', asDouble(j['total']), asDouble(j['percent']));
}

class ExpenseSummary {
  final double total, avgPerEntry, avgPerMonth;
  final int count;
  final List<CategorySlice> byCategory;
  final List<MonthPoint> byMonth;
  final List<VehicleSlice> byVehicle;
  final FuelStats fuel;

  ExpenseSummary({required this.total, required this.avgPerEntry, required this.avgPerMonth, required this.count, required this.byCategory, required this.byMonth, required this.byVehicle, required this.fuel});

  factory ExpenseSummary.fromJson(Map<String, dynamic> j) => ExpenseSummary(
        total: asDouble(j['total']),
        avgPerEntry: asDouble(j['average_per_entry']),
        avgPerMonth: asDouble(j['average_per_month']),
        count: asInt(j['count']),
        byCategory: asList(j['by_category']).map(CategorySlice.fromJson).toList(),
        byMonth: asList(j['by_month']).map(MonthPoint.fromJson).toList(),
        byVehicle: asList(j['by_vehicle']).map(VehicleSlice.fromJson).toList(),
        fuel: FuelStats.fromJson(asMap(j['fuel'])),
      );
}

// ---------------------------------------------------------------------------
class DocField {
  final String key, label, type;
  final bool required;
  final List<String> options;
  final String? placeholder;
  DocField({required this.key, required this.label, required this.type, this.required = false, this.options = const [], this.placeholder});
  factory DocField.fromJson(Map<String, dynamic> j) => DocField(
        key: '${j['key']}',
        label: '${j['label'] ?? j['key']}',
        type: asStr(j['type']) ?? 'text',
        required: asBool(j['required']),
        options: j['options'] is List ? (j['options'] as List).map((e) => '$e').toList() : const [],
        placeholder: asStr(j['placeholder']),
      );
}

class DocType {
  final int id;
  final String name, slug, scope, numberLabel;
  final String? icon, color;
  final bool hasNumber, hasIssueDate, hasExpiry, expiryRequired, allowCustomTitle;
  final List<DocField> fields;
  final int maxFiles;

  DocType({
    required this.id,
    required this.name,
    required this.slug,
    required this.scope,
    required this.numberLabel,
    this.icon,
    this.color,
    this.hasNumber = true,
    this.hasIssueDate = true,
    this.hasExpiry = true,
    this.expiryRequired = false,
    this.allowCustomTitle = false,
    this.fields = const [],
    this.maxFiles = 4,
  });

  bool get isPersonal => scope == 'user';

  factory DocType.fromJson(Map<String, dynamic> j) => DocType(
        id: asInt(j['id']),
        name: '${j['name'] ?? ''}',
        slug: asStr(j['slug']) ?? '',
        scope: asStr(j['scope']) ?? 'vehicle',
        numberLabel: asStr(j['number_label']) ?? 'Document number',
        icon: asStr(j['icon']),
        color: asStr(j['color']),
        hasNumber: asBool(j['has_number'], true),
        hasIssueDate: asBool(j['has_issue_date'], true),
        hasExpiry: asBool(j['has_expiry'], true),
        expiryRequired: asBool(j['expiry_required']),
        allowCustomTitle: asBool(j['allow_custom_title']),
        fields: asList(j['fields']).map(DocField.fromJson).toList(),
        maxFiles: asInt(j['max_files'], 4),
      );
}

class DocFile {
  final int id;
  final String url;
  final String? name, mime, side;
  final bool isImage;
  final int size;
  DocFile({required this.id, required this.url, this.name, this.mime, this.side, this.isImage = false, this.size = 0});
  factory DocFile.fromJson(Map<String, dynamic> j) => DocFile(
        id: asInt(j['id']),
        url: '${j['url']}',
        name: asStr(j['original_name']),
        mime: asStr(j['mime']),
        side: asStr(j['side']),
        isImage: asBool(j['is_image']),
        size: asInt(j['size']),
      );
}

class Doc {
  final int id;
  final String displayTitle, status; // valid | expiring_soon | expired | no_expiry
  final String? title, number, issueDate, expiryDate, notes;
  final int? daysLeft;
  final Map<String, dynamic> fieldValues;
  final bool reminderEnabled, isSuperseded;
  final int? typeId, vehicleId;
  final String? typeName, typeSlug, typeIcon, typeColor, typeScope, vehicleReg, vehicleName;
  final List<DocFile> files;
  final AddedBy? addedBy;

  Doc({
    required this.id,
    required this.displayTitle,
    required this.status,
    this.title,
    this.number,
    this.issueDate,
    this.expiryDate,
    this.notes,
    this.daysLeft,
    this.fieldValues = const {},
    this.reminderEnabled = true,
    this.isSuperseded = false,
    this.typeId,
    this.vehicleId,
    this.typeName,
    this.typeSlug,
    this.typeIcon,
    this.typeColor,
    this.typeScope,
    this.vehicleReg,
    this.vehicleName,
    this.addedBy,
    this.files = const [],
  });

  factory Doc.fromJson(Map<String, dynamic> j) {
    final t = asMap(j['type']);
    final v = asMap(j['vehicle']);
    return Doc(
      id: asInt(j['id']),
      displayTitle: asStr(j['display_title']) ?? asStr(t['name']) ?? 'Document',
      status: asStr(j['status']) ?? 'no_expiry',
      title: asStr(j['title']),
      number: asStr(j['document_number']),
      issueDate: asStr(j['issue_date']),
      expiryDate: asStr(j['expiry_date']),
      notes: asStr(j['notes']),
      daysLeft: asIntN(j['days_left']),
      fieldValues: asMap(j['field_values']),
      reminderEnabled: asBool(j['reminder_enabled'], true),
      isSuperseded: asBool(j['is_superseded']),
      typeId: asIntN(t['id']),
      typeName: asStr(t['name']),
      typeSlug: asStr(t['slug']),
      typeIcon: asStr(t['icon']),
      typeColor: asStr(t['color']),
      typeScope: asStr(t['scope']),
      vehicleId: asIntN(v['id']),
      vehicleReg: asStr(v['reg_number']),
      vehicleName: asStr(v['display_name']),
      files: asList(j['files']).map(DocFile.fromJson).toList(),
      addedBy: AddedBy.fromJson(j['added_by']),
    );
  }
}

// ---------------------------------------------------------------------------
class AppNotification {
  final int id;
  final String type, title;
  final String? body;
  final bool isRead;
  final DateTime? createdAt;
  final Map<String, dynamic> data;
  final int? vehicleId, documentId;
  final String? vehicleReg, vehicleName;
  final Map<String, dynamic>? report; // qr_scan: category, message, reporter_contact

  AppNotification({
    required this.id,
    required this.type,
    required this.title,
    this.body,
    this.isRead = false,
    this.createdAt,
    this.data = const {},
    this.vehicleId,
    this.documentId,
    this.vehicleReg,
    this.vehicleName,
    this.report,
  });

  AppNotification copyRead() => AppNotification(
        id: id,
        type: type,
        title: title,
        body: body,
        isRead: true,
        createdAt: createdAt,
        data: data,
        vehicleId: vehicleId,
        documentId: documentId,
        vehicleReg: vehicleReg,
        vehicleName: vehicleName,
        report: report,
      );

  factory AppNotification.fromJson(Map<String, dynamic> j) {
    final v = asMap(j['vehicle']);
    return AppNotification(
      id: asInt(j['id']),
      type: asStr(j['type']) ?? 'system',
      title: '${j['title'] ?? ''}',
      body: asStr(j['body']),
      isRead: asBool(j['is_read']),
      createdAt: asDate(j['created_at']),
      data: asMap(j['data']),
      vehicleId: asIntN(v['id']),
      vehicleReg: asStr(v['reg_number']),
      vehicleName: asStr(v['display_name']),
      documentId: asIntN(j['document_id']),
      report: j['report'] is Map ? asMap(j['report']) : null,
    );
  }
}

class BannerItem {
  final int id;
  final String? title, subtitle, imageUrl, actionValue;
  final String actionType; // none | url | screen
  BannerItem({required this.id, this.title, this.subtitle, this.imageUrl, this.actionType = 'none', this.actionValue});
  factory BannerItem.fromJson(Map<String, dynamic> j) => BannerItem(
        id: asInt(j['id']),
        title: asStr(j['title']),
        subtitle: asStr(j['subtitle']),
        imageUrl: asStr(j['image_url']),
        actionType: asStr(j['action_type']) ?? 'none',
        actionValue: asStr(j['action_value']),
      );
}

class Renewal {
  final int id;
  final String title, status;
  final String? expiryDate, typeIcon, typeColor, vehicleReg;
  final int? daysLeft;
  Renewal({required this.id, required this.title, required this.status, this.expiryDate, this.typeIcon, this.typeColor, this.vehicleReg, this.daysLeft});
  factory Renewal.fromJson(Map<String, dynamic> j) {
    final t = asMap(j['type']);
    final v = asMap(j['vehicle']);
    return Renewal(
      id: asInt(j['id']),
      title: '${j['title'] ?? ''}',
      status: asStr(j['status']) ?? 'valid',
      expiryDate: asStr(j['expiry_date']),
      typeIcon: asStr(t['icon']),
      typeColor: asStr(t['color']),
      vehicleReg: asStr(v['reg_number']),
      daysLeft: asIntN(j['days_left']),
    );
  }
}

class HomeData {
  final String? userName, avatarUrl;
  final int profileCompletion;
  final String greeting;
  final List<BannerItem> slider, ads;
  final int vehicles, documents, docsExpired, docsExpiring, unread;
  final double thisMonth, lastMonth, thisYear, lifetime;
  final double? monthChange;
  final List<CategorySlice> byCategory;
  final List<MonthPoint> trend;
  final List<Renewal> renewals;
  final List<Expense> recent;
  final List<Map<String, dynamic>> vehicleCards;
  final SubscriptionInfo subscription;

  HomeData({
    this.userName,
    this.avatarUrl,
    this.profileCompletion = 0,
    this.greeting = 'Hello',
    this.slider = const [],
    this.ads = const [],
    this.vehicles = 0,
    this.documents = 0,
    this.docsExpired = 0,
    this.docsExpiring = 0,
    this.unread = 0,
    this.thisMonth = 0,
    this.lastMonth = 0,
    this.thisYear = 0,
    this.lifetime = 0,
    this.monthChange,
    this.byCategory = const [],
    this.trend = const [],
    this.renewals = const [],
    this.recent = const [],
    this.vehicleCards = const [],
    this.subscription = const SubscriptionInfo(),
  });

  /// Sticker se activate hui gaadiyan jinki details baaki hain
  List<Map<String, dynamic>> get incompleteVehicles => vehicleCards.where((v) => asBool(v['needs_details'])).toList();

  factory HomeData.fromJson(Map<String, dynamic> j) {
    final u = asMap(j['user']);
    final b = asMap(j['banners']);
    final s = asMap(j['stats']);
    return HomeData(
      userName: asStr(u['name']),
      avatarUrl: asStr(u['avatar_url']),
      profileCompletion: asInt(u['profile_completion']),
      greeting: asStr(j['greeting']) ?? 'Hello',
      slider: asList(b['slider']).map(BannerItem.fromJson).toList(),
      ads: asList(b['ads']).map(BannerItem.fromJson).toList(),
      vehicles: asInt(s['vehicles']),
      documents: asInt(s['documents']),
      docsExpired: asInt(s['documents_expired']),
      docsExpiring: asInt(s['documents_expiring']),
      unread: asInt(s['unread_notifications']),
      thisMonth: asDouble(s['this_month_expense']),
      lastMonth: asDouble(s['last_month_expense']),
      thisYear: asDouble(s['this_year_expense']),
      lifetime: asDouble(s['lifetime_expense']),
      monthChange: asDoubleN(s['month_change_percent']),
      byCategory: asList(j['expense_by_category']).map(CategorySlice.fromJson).toList(),
      trend: asList(j['monthly_trend']).map(MonthPoint.fromJson).toList(),
      renewals: asList(j['upcoming_renewals']).map(Renewal.fromJson).toList(),
      recent: asList(j['recent_expenses']).map(Expense.fromJson).toList(),
      vehicleCards: asList(j['vehicles']),
      subscription: SubscriptionInfo.fromJson(asMap(j['subscription'])),
    );
  }
}

class QrCheck {
  final String state; // unassigned | yours | taken | inactive | invalid
  final String message;
  final String? serial, token;
  final int? vehicleId;
  final String? vehicleReg;
  QrCheck({required this.state, required this.message, this.serial, this.token, this.vehicleId, this.vehicleReg});
  factory QrCheck.fromJson(Map<String, dynamic> j) {
    final v = asMap(j['vehicle']);
    return QrCheck(
      state: asStr(j['state']) ?? 'invalid',
      message: '${j['message'] ?? ''}',
      serial: asStr(j['serial']),
      token: asStr(j['token']),
      vehicleId: asIntN(v['id']),
      vehicleReg: asStr(v['reg_number']),
    );
  }
}

// ---------------------------------------------------------------------------
// Subscription
// ---------------------------------------------------------------------------
class PlanInfo {
  final int id;
  final String code, name, periodLabel;
  final String? description, playProductId, appleProductId;
  final int price, durationDays;
  final bool isFree, isHighlighted;
  final Map<String, dynamic> features;

  const PlanInfo({
    required this.id,
    required this.code,
    required this.name,
    this.periodLabel = 'month',
    this.description,
    this.playProductId,
    this.appleProductId,
    this.price = 0,
    this.durationDays = 0,
    this.isFree = false,
    this.isHighlighted = false,
    this.features = const {},
  });

  int get maxVehicles => asInt(features['max_vehicles']);
  bool has(String f) => asBool(features[f]);

  factory PlanInfo.fromJson(Map<String, dynamic> j) => PlanInfo(
        id: asInt(j['id']),
        code: '${j['code'] ?? ''}',
        name: '${j['name'] ?? ''}',
        periodLabel: asStr(j['period_label']) ?? 'month',
        description: asStr(j['description']),
        playProductId: asStr(j['play_product_id']),
        appleProductId: asStr(j['apple_product_id']),
        price: asInt(j['price']),
        durationDays: asInt(j['duration_days']),
        isFree: asBool(j['is_free']),
        isHighlighted: asBool(j['is_highlighted']),
        features: asMap(j['features']),
      );
}

class SubscriptionInfo {
  final bool enabled, isPremium, isTrial, autoRenew;
  final bool razorpayInApp; // Google ke choice screen par Razorpay ka option (alternative billing, India)
  final String? planCode, planName, status, source, playProductId, accountRef, packageName;
  final DateTime? expiresAt;
  final int? daysLeft;
  final Map<String, dynamic> features;
  final List<PlanInfo> plans;

  const SubscriptionInfo({
    this.enabled = false,
    this.isPremium = true,
    this.isTrial = false,
    this.autoRenew = false,
    this.razorpayInApp = false,
    this.planCode,
    this.planName,
    this.status,
    this.source,
    this.playProductId,
    this.accountRef,
    this.packageName,
    this.expiresAt,
    this.daysLeft,
    this.features = const {},
    this.plans = const [],
  });

  /// Paywall band ho to sab allowed
  bool can(String feature) => !enabled || asBool(features[feature], true);

  factory SubscriptionInfo.fromJson(Map<String, dynamic> j) {
    if (j.isEmpty) return const SubscriptionInfo();
    final plan = asMap(j['plan']);
    return SubscriptionInfo(
      enabled: asBool(j['enabled']),
      isPremium: asBool(j['is_premium'], true),
      isTrial: asBool(j['is_trial']),
      autoRenew: asBool(j['auto_renew']),
      razorpayInApp: asBool(j['razorpay_in_app']),
      planCode: asStr(plan['code']),
      planName: asStr(plan['name']),
      status: asStr(j['status']),
      source: asStr(j['source']),
      playProductId: asStr(j['play_product_id']),
      accountRef: asStr(j['account_ref']),
      packageName: asStr(j['package_name']),
      expiresAt: asDate(j['expires_at']),
      daysLeft: asIntN(j['days_left']),
      features: asMap(j['features']),
      plans: asList(j['plans']).map(PlanInfo.fromJson).toList(),
    );
  }
}

// ---------------------------------------------------------------------------
// Internet call (Agora)
// ---------------------------------------------------------------------------
class IncomingCall {
  final String callId, regNumber, vehicleLabel;
  final int? vehicleId;
  final DateTime expiresAt;

  IncomingCall({required this.callId, required this.regNumber, this.vehicleLabel = '', this.vehicleId, required this.expiresAt});

  bool get expired => DateTime.now().isAfter(expiresAt);

  /// FCM data (sab string) se
  factory IncomingCall.fromData(Map<String, dynamic> d) {
    final ms = asIntN(d['expires_at']);
    return IncomingCall(
      callId: '${d['call_id'] ?? ''}',
      regNumber: '${d['reg_number'] ?? ''}',
      vehicleLabel: '${d['vehicle_label'] ?? ''}',
      vehicleId: asIntN(d['vehicle_id']),
      expiresAt: ms != null
          ? DateTime.fromMillisecondsSinceEpoch(ms)
          : DateTime.now().add(Duration(seconds: asInt(d['ring_seconds'], 45))),
    );
  }

  Map<String, String> toData() => {
        'type': 'incoming_call',
        'call_id': callId,
        'reg_number': regNumber,
        'vehicle_label': vehicleLabel,
        if (vehicleId != null) 'vehicle_id': '$vehicleId',
        'expires_at': '${expiresAt.millisecondsSinceEpoch}',
      };
}

class CallJoin {
  final String callId, appId, channel, token;
  final int uid, maxSeconds;
  final String? regNumber;

  CallJoin({required this.callId, required this.appId, required this.channel, required this.token, required this.uid, required this.maxSeconds, this.regNumber});

  factory CallJoin.fromJson(Map<String, dynamic> j) => CallJoin(
        callId: '${j['call_id']}',
        appId: '${j['app_id']}',
        channel: '${j['channel']}',
        token: '${j['token']}',
        uid: asInt(j['uid']),
        maxSeconds: asInt(j['max_seconds'], 300),
        regNumber: asStr(j['reg_number']),
      );
}

// ---------------------------------------------------------------------------
// Rides (GPS)
// ---------------------------------------------------------------------------
class GeoPoint {
  final double lat, lng;
  final String? label;
  const GeoPoint(this.lat, this.lng, [this.label]);
  factory GeoPoint.fromJson(Map<String, dynamic> j) => GeoPoint(asDouble(j['lat']), asDouble(j['lng']), asStr(j['label']));
}

class Trip {
  final int id;
  final String source;
  final int? vehicleId;
  final String? vehicleReg, vehicleType;
  final DateTime startedAt, endedAt;
  final int durationS, movingS, avgSpeed, maxSpeed;
  final double distanceKm;
  final GeoPoint start, end;
  final String? destLabel, note, routeName, polyline, usualPolyline;
  final int? routeId, overlapPct;
  final bool routeIsDaily, isUnusual;

  Trip({
    required this.id,
    this.source = 'manual',
    this.vehicleId,
    this.vehicleReg,
    this.vehicleType,
    required this.startedAt,
    required this.endedAt,
    this.durationS = 0,
    this.movingS = 0,
    this.avgSpeed = 0,
    this.maxSpeed = 0,
    this.distanceKm = 0,
    required this.start,
    required this.end,
    this.destLabel,
    this.note,
    this.routeName,
    this.polyline,
    this.usualPolyline,
    this.routeId,
    this.overlapPct,
    this.routeIsDaily = false,
    this.isUnusual = false,
  });

  String get title {
    final a = start.label, b = end.label;
    if (a != null && b != null && a != b) return '$a → $b';
    return b ?? a ?? 'Ride';
  }

  factory Trip.fromJson(Map<String, dynamic> j) {
    final v = asMap(j['vehicle']);
    final r = asMap(j['route']);
    return Trip(
      id: asInt(j['id']),
      source: asStr(j['source']) ?? 'manual',
      vehicleId: asIntN(v['id']),
      vehicleReg: asStr(v['reg_number']),
      vehicleType: asStr(v['vehicle_type']),
      startedAt: asDate(j['started_at']) ?? DateTime.now(),
      endedAt: asDate(j['ended_at']) ?? DateTime.now(),
      durationS: asInt(j['duration_s']),
      movingS: asInt(j['moving_s']),
      avgSpeed: asInt(j['avg_speed_kmh']),
      maxSpeed: asInt(j['max_speed_kmh']),
      distanceKm: asDouble(j['distance_km']),
      start: GeoPoint.fromJson(asMap(j['start'])),
      end: GeoPoint.fromJson(asMap(j['end'])),
      destLabel: asStr(j['dest_label']),
      note: asStr(j['note']),
      routeName: asStr(r['name']),
      routeId: asIntN(r['id']),
      routeIsDaily: asBool(r['is_daily']),
      polyline: asStr(j['polyline']),
      usualPolyline: asStr(j['usual_polyline']),
      overlapPct: asIntN(j['overlap_pct']),
      isUnusual: asBool(j['is_unusual']),
    );
  }
}

class PlaceHit {
  final String placeId, title;
  final String? subtitle;
  PlaceHit(this.placeId, this.title, this.subtitle);
  factory PlaceHit.fromJson(Map<String, dynamic> j) => PlaceHit('${j['place_id']}', '${j['title'] ?? ''}', asStr(j['subtitle']));
}

class RoutePlan {
  final double distanceKm;
  final int? minutes;
  final String polyline;
  final bool isEstimate;
  RoutePlan(this.distanceKm, this.minutes, this.polyline, this.isEstimate);
  factory RoutePlan.fromJson(Map<String, dynamic> j) =>
      RoutePlan(asDouble(j['distance_km']), asIntN(j['minutes']), '${j['polyline'] ?? ''}', asBool(j['is_estimate']));
}

class RideStats {
  final Map<String, dynamic> totals, previous;
  final List<Map<String, dynamic>> byDay, byVehicle, topRoutes;
  final List<int> byHour;
  final List<double> byWeekday;
  final Trip? longest;
  final List<Trip> unusual;

  RideStats({
    required this.totals,
    required this.previous,
    required this.byDay,
    required this.byVehicle,
    required this.topRoutes,
    required this.byHour,
    required this.byWeekday,
    this.longest,
    this.unusual = const [],
  });

  factory RideStats.fromJson(Map<String, dynamic> j) => RideStats(
        totals: asMap(j['totals']),
        previous: asMap(j['previous']),
        byDay: asList(j['by_day']),
        byVehicle: asList(j['by_vehicle']),
        topRoutes: asList(j['top_routes']),
        byHour: (j['by_hour'] is List) ? (j['by_hour'] as List).map((e) => asInt(e)).toList() : List.filled(24, 0),
        byWeekday: (j['by_weekday'] is List) ? (j['by_weekday'] as List).map((e) => asDouble(e)).toList() : List.filled(7, 0),
        longest: j['longest'] is Map ? Trip.fromJson(asMap(j['longest'])) : null,
        unusual: asList(j['unusual']).map(Trip.fromJson).toList(),
      );
}


/// Family: kis member ne joda (kharcha / document)
class AddedBy {
  final int id;
  final String name;
  const AddedBy(this.id, this.name);
  static AddedBy? fromJson(dynamic j) {
    if (j is! Map) return null;
    final m = asMap(j);
    return AddedBy(asInt(m['id']), asStr(m['name']) ?? 'Family member');
  }
}

/// Logged-in device (Settings > Logged-in devices)
class LoginSession {
  final int id;
  final String name, platform;
  final bool current;
  final DateTime? lastUsedAt, createdAt;
  const LoginSession({required this.id, required this.name, required this.platform, this.current = false, this.lastUsedAt, this.createdAt});
  factory LoginSession.fromJson(Map<String, dynamic> j) => LoginSession(
        id: asInt(j['id']),
        name: asStr(j['name']) ?? 'Phone',
        platform: asStr(j['platform']) ?? 'android',
        current: asBool(j['current']),
        lastUsedAt: asDate(j['last_used_at']),
        createdAt: asDate(j['created_at']),
      );
}

/// Razorpay: sticker price aur kya on hai (/payments/config)
class PayConfig {
  final bool stickerPay, plansInApp;
  final int stickerPrice, shipping;
  const PayConfig({this.stickerPay = false, this.plansInApp = false, this.stickerPrice = 99, this.shipping = 0});
  factory PayConfig.fromJson(Map<String, dynamic> j) => PayConfig(
        stickerPay: asBool(j['sticker_pay']),
        plansInApp: asBool(j['plans_in_app']),
        stickerPrice: asInt(j['sticker_price'], 99),
        shipping: asInt(j['sticker_shipping']),
      );
}
