import '../config/api_config.dart';

class VehicleModel {
  final int id;
  final String regNumber;
  final String vehicleType;
  final String? brand;
  final String? model;
  final String? color;
  final String? photoUrl;
  final bool isActive;
  final QrInfo? activeQr;

  VehicleModel({
    required this.id,
    required this.regNumber,
    required this.vehicleType,
    this.brand,
    this.model,
    this.color,
    this.photoUrl,
    this.isActive = true,
    this.activeQr,
  });

  factory VehicleModel.fromJson(Map<String, dynamic> json) {
    // Handle both raw id and missing id safely
    final idRaw = json['id'];
    final id = idRaw is int ? idRaw : int.tryParse(idRaw?.toString() ?? '0') ?? 0;

    // photo: prefer full url, fallback to photo_path with base host
    String? photo;
    if (json['photo_url'] != null && json['photo_url'].toString().isNotEmpty) {
      photo = json['photo_url'].toString();
    } else if (json['photo_path'] != null &&
        json['photo_path'].toString().isNotEmpty) {
      final path = json['photo_path'].toString();
      // If already absolute, keep as is
      if (path.startsWith('http')) {
        photo = path;
      } else {
        // Strip trailing "/api" from base url to get host root
        final host = ApiConfig.baseUrl.replaceAll(RegExp(r'/api/?$'), '');
        photo = '$host/storage/$path';
      }
    } else if (json['photo'] != null) {
      photo = json['photo'].toString();
    }

    // active QR: handle both camelCase and snake_case
    final qrRaw = json['activeQr'] ?? json['active_qr'];
    final qr = qrRaw is Map
        ? QrInfo.fromJson(Map<String, dynamic>.from(qrRaw))
        : null;

    return VehicleModel(
      id: id,
      regNumber: json['reg_number']?.toString() ?? '',
      vehicleType: json['vehicle_type']?.toString() ?? 'other',
      brand: json['brand']?.toString(),
      model: json['model']?.toString(),
      color: json['color']?.toString(),
      photoUrl: photo,
      isActive: json['is_active'] == true ||
          json['is_active'] == 1 ||
          json['is_active'] == null, // default true if missing
      activeQr: qr,
    );
  }

  String get displayName {
    final parts =
    [brand, model].whereType<String>().where((e) => e.isNotEmpty);
    return parts.isEmpty ? regNumber : parts.join(' ');
  }
}

class QrInfo {
  final String? token;
  final String? url;
  final String? pngUrl;
  final String? pdfUrl;
  final String? status;

  QrInfo({this.token, this.url, this.pngUrl, this.pdfUrl, this.status});

  factory QrInfo.fromJson(Map<String, dynamic> json) {
    return QrInfo(
      token: json['token']?.toString(),
      url: json['url']?.toString(),
      pngUrl: json['png_url']?.toString(),
      pdfUrl: json['pdf_url']?.toString(),
      status: json['status']?.toString(),
    );
  }

  bool get isActive => status == null || status == 'active';
}