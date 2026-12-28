class NotificationModel {
  final int id;
  final String title;
  final String message;
  final String? type;
  final bool isRead;
  final String? reporterContact;
  final String? contactMobile;
  final String? contactEmail;
  final int? vehicleId;
  final String? vehicleRegNumber;
  final String? vehicleName;
  final String? category;
  final String? status;
  final DateTime? createdAt;

  NotificationModel({
    required this.id,
    required this.title,
    required this.message,
    this.type,
    this.isRead = false,
    this.reporterContact,
    this.contactMobile,
    this.contactEmail,
    this.vehicleId,
    this.vehicleRegNumber,
    this.vehicleName,
    this.category,
    this.status,
    this.createdAt,
  });

  factory NotificationModel.fromJson(Map<String, dynamic> json) {
    // ---------- Vehicle ----------
    String? regNumber;
    String? vehicleName;

    if (json['vehicle'] is Map) {
      final v = Map<String, dynamic>.from(json['vehicle']);
      regNumber = v['reg_number']?.toString();
      final brand = v['brand']?.toString();
      final model = v['model']?.toString();
      final parts = [brand, model]
          .whereType<String>()
          .where((e) => e.isNotEmpty)
          .toList();
      vehicleName = parts.isEmpty ? null : parts.join(' ');
    }
    regNumber ??= json['reg_number']?.toString();
    vehicleName ??= json['vehicle_name']?.toString();

    // ---------- Category ----------
    String? category;
    if (json['category'] is Map) {
      final c = Map<String, dynamic>.from(json['category']);
      category = c['name']?.toString() ?? c['title']?.toString();
    } else {
      category = json['category']?.toString();
    }

    // ---------- Reporter Contact (single string) ----------
    final rawContact = json['reporter_contact']?.toString().trim();
    String? mobile;
    String? email;

    if (rawContact != null && rawContact.isNotEmpty) {
      // Agar email jaisa dikhe to email, warna mobile
      if (rawContact.contains('@')) {
        email = rawContact;
      } else {
        mobile = rawContact;
      }
    }

    // Fallback: alag-alag fields bhi check karo (agar future mein backend badle)
    mobile ??= json['contact_mobile']?.toString() ??
        json['reporter_mobile']?.toString() ??
        json['mobile']?.toString();
    email ??= json['contact_email']?.toString() ??
        json['reporter_email']?.toString() ??
        json['email']?.toString();

    return NotificationModel(
      id: json['id'] is int
          ? json['id']
          : int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      title: _resolveTitle(json),
      message: json['message']?.toString() ?? '',
      type: json['type']?.toString(),
      isRead: json['status']?.toString() == 'read' ||
          json['is_read'] == true ||
          json['is_read'] == 1,
      reporterContact: rawContact,
      contactMobile: mobile,
      contactEmail: email,
      vehicleId: json['vehicle_id'] is int
          ? json['vehicle_id']
          : int.tryParse(json['vehicle_id']?.toString() ?? ''),
      vehicleRegNumber: regNumber,
      vehicleName: vehicleName,
      category: category,
      status: json['status']?.toString(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }



  bool get hasContact =>
      (contactMobile != null && contactMobile!.isNotEmpty) ||
          (contactEmail != null && contactEmail!.isNotEmpty);

  /// Vehicle display string — reg number + name
  String? get vehicleDisplay {
    final parts = <String>[];
    if (vehicleRegNumber != null && vehicleRegNumber!.isNotEmpty) {
      parts.add(vehicleRegNumber!.toUpperCase());
    }
    if (vehicleName != null && vehicleName!.isNotEmpty) {
      parts.add(vehicleName!);
    }
    return parts.isEmpty ? null : parts.join(' • ');
  }

  /// Title fallback — category name if title missing
  String get displayTitle {
    if (title.isNotEmpty && title != 'Notification') return title;
    if (category != null && category!.isNotEmpty) return category!;
    return 'Notification';
  }

  static String _resolveTitle(Map<String, dynamic> json) {
    final t = json['title']?.toString();
    if (t != null && t.isNotEmpty) return t;

    final cat = json['category'];
    if (cat is Map) {
      final name = cat['name']?.toString();
      if (name != null && name.isNotEmpty) return name;
    } else if (cat != null) {
      final s = cat.toString();
      if (s.isNotEmpty) return s;
    }
    return 'Notification';
  }
}