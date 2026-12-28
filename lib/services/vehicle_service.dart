import '../config/api_config.dart';
import '../models/vehicle_model.dart';
import 'dio_client.dart';

class VehicleService {
  final _client = DioClient.instance;  // 👈 yeh line honi chahiye

  Future<List<VehicleModel>> getVehicles() async {
    final res = await _client.get(ApiConfig.vehicles);
    final data = res.data;

    List list = [];
    if (data is Map) {
      if (data['vehicles'] is List) {
        list = data['vehicles'];
      } else if (data['data'] is List) {
        list = data['data'];
      } else if (data['data'] is Map && data['data']['data'] is List) {
        list = data['data']['data'];
      }
    } else if (data is List) {
      list = data;
    }

    return list
        .map((e) => VehicleModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<VehicleModel> getVehicle(int id) async {
    final res = await _client.get(ApiConfig.vehicleById(id));
    final data = res.data;
    final raw = (data is Map && data['vehicle'] is Map)
        ? Map<String, dynamic>.from(data['vehicle'])
        : (data is Map && data['data'] is Map
        ? Map<String, dynamic>.from(data['data'])
        : Map<String, dynamic>.from(data is Map ? data : {}));
    return VehicleModel.fromJson(raw);
  }

  Future<VehicleModel> createVehicle({
    required String regNumber,
    required String vehicleType,
    String? brand,
    String? model,
    String? color,
    String? photoPath,
  }) async {
    final res = await _client.postMultipart(
      ApiConfig.vehicles,
      fields: {
        'reg_number': regNumber,
        'vehicle_type': vehicleType,
        'brand': brand,
        'model': model,
        'color': color,
      },
      files: photoPath != null ? {'photo': photoPath} : null,
    );

    final data = res.data;
    final raw = (data is Map && data['vehicle'] is Map)
        ? Map<String, dynamic>.from(data['vehicle'])
        : (data is Map && data['data'] is Map
        ? Map<String, dynamic>.from(data['data'])
        : Map<String, dynamic>.from(data is Map ? data : {}));

    return VehicleModel.fromJson(raw);
  }

  Future<void> deleteVehicle(int id) async {
    await _client.delete(ApiConfig.vehicleById(id));
  }

  Future<QrInfo> getQr(int id) async {
    final res = await _client.get(ApiConfig.vehicleQr(id));
    final data = res.data;
    final raw = (data is Map && data['qr'] is Map)
        ? Map<String, dynamic>.from(data['qr'])
        : (data is Map && data['data'] is Map
        ? Map<String, dynamic>.from(data['data'])
        : Map<String, dynamic>.from(data is Map ? data : {}));
    return QrInfo.fromJson(raw);
  }

  Future<void> regenerateQr(int id) async {
    await _client.post(ApiConfig.vehicleQrRegenerate(id));
  }

  Future<void> deactivateQr(int id) async {
    await _client.post(ApiConfig.vehicleQrDeactivate(id));
  }

  Future<List<int>> downloadQrPng(int id) async {
    final res = await _client.downloadBytes(ApiConfig.vehicleQrPng(id));
    return res.data ?? [];
  }

  Future<List<int>> downloadQrPdf(int id) async {
    final res = await _client.downloadBytes(ApiConfig.vehicleQrPdf(id));
    return res.data ?? [];
  }
}