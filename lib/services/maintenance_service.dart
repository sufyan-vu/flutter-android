import '../models/maintenance_request.dart';
import 'api_service.dart';
import 'auth_service.dart';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';

class MaintenanceService {
  static Future<String> _token() async {
    final token = await AuthService.getToken();
    if (token == null) {
      throw Exception('You are not logged in.');
    }
    return token;
  }

  static Future<List<MaintenanceRequest>> getRequests({String? status}) async {
    final token = await _token();

    final response = await ApiService.get(
      '/maintenance/requests',
      token: token,
    );

    dynamic records = response['data'];

    if (records is Map) {
      records = records['data'] ?? [];
    }

    if (records is! List) return [];

    return records
        .whereType<Map>()
        .map(
          (item) =>
              MaintenanceRequest.fromJson(Map<String, dynamic>.from(item)),
        )
        .toList();
  }

  static Future<MaintenanceRequest> getRequest(int id) async {
    final token = await _token();

    final response = await ApiService.get(
      '/maintenance/requests/$id',
      token: token,
    );

    final data = response['data'] ?? response;

    return MaintenanceRequest.fromJson(Map<String, dynamic>.from(data));
  }

  static Future<Map<String, dynamic>> getRequestDetails(int id) async {
    final token = await _token();

    final response = await ApiService.get(
      '/maintenance/requests/$id',
      token: token,
    );

    final data = response['data'];

    if (data is! Map) {
      throw Exception('Invalid maintenance request response.');
    }

    return Map<String, dynamic>.from(data);
  }

  static Future<Map<String, dynamic>> getLookups() async {
    final token = await _token();

    final response = await ApiService.get('/maintenance/lookups', token: token);

    return Map<String, dynamic>.from(response['data'] ?? response);
  }

  static Future<List<Map<String, dynamic>>> searchAssets(String search) async {
    final token = await _token();

    final response = await ApiService.get(
      '/maintenance/lookups/assets?search=${Uri.encodeQueryComponent(search)}',
      token: token,
    );

    final data = response['data'];

    if (data is! List) return [];

    return data
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  static Future<List<Map<String, dynamic>>> getTechnicians(
    int departmentId,
  ) async {
    final token = await _token();

    final response = await ApiService.get(
      '/maintenance/lookups/technicians?department_id=$departmentId',
      token: token,
    );

    final data = response['data'];

    if (data is! List) return [];

    return data
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  static Future<http.Response> getMaintenancePhoto(
    int requestId,
    int photoId,
  ) async {
    final token = await _token();

    return await http
        .get(
          Uri.parse(
            '${ApiConfig.baseUrl}/maintenance/requests/$requestId/photos/$photoId',
          ),
          headers: {'Authorization': 'Bearer $token', 'Accept': 'image/*'},
        )
        .timeout(ApiConfig.timeout);
  }

  static Future<Map<String, dynamic>> submitComplaint({
    required String title,
    required String description,
    required String issueType,
    required String priority,
    required int locationId,
    required int departmentId,
    int? assetId,
    required List<String> photoPaths,
  }) async {
    final token = await _token();

    final fields = <String, String>{
      'title': title,
      'description': description,
      'issue_type': issueType,
      'priority': priority,
      'location_id': locationId.toString(),
      'department_id': departmentId.toString(),
    };

    if (assetId != null) {
      fields['individual_asset_id'] = assetId.toString();
    }

    return ApiService.postMultipart(
      '/maintenance/requests',
      fields: fields,
      filePaths: photoPaths,
      token: token,
    );
  }

  static Future<void> assignRequest({
    required int requestId,
    required int departmentId,
    required int assignedTo,
    required String deadlineAt,
    String? remarks,
    String? releaseReason,
  }) async {
    final token = await _token();

    await ApiService.post(
      '/maintenance/requests/$requestId/assign',
      token: token,
      body: {
        'department_id': departmentId,
        'assigned_to': assignedTo,
        'deadline_at': deadlineAt,
        if (remarks != null && remarks.trim().isNotEmpty)
          'assignment_remarks': remarks.trim(),
        if (releaseReason != null && releaseReason.trim().isNotEmpty)
          'release_reason': releaseReason.trim(),
      },
    );
  }

  static Future<void> acknowledgeAssignment(int assignmentId) async {
    final token = await _token();

    await ApiService.post(
      '/maintenance/assignments/$assignmentId/acknowledge',
      token: token,
    );
  }

  static Future<void> startWork(int assignmentId, {String? remarks}) async {
    final token = await _token();

    await ApiService.post(
      '/maintenance/assignments/$assignmentId/start',
      token: token,
      body: {
        if (remarks != null && remarks.trim().isNotEmpty)
          'remarks': remarks.trim(),
      },
    );
  }

  static Future<void> recordInspection(
    int assignmentId, {
    String? remarks,
    String? actionTaken,
    List<String> photoPaths = const [],
  }) async {
    final token = await _token();

    await ApiService.postMultipart(
      '/maintenance/assignments/$assignmentId/inspection',
      token: token,
      fields: {
        if (remarks != null && remarks.trim().isNotEmpty)
          'remarks': remarks.trim(),
        if (actionTaken != null && actionTaken.trim().isNotEmpty)
          'action_taken': actionTaken.trim(),
      },
      filePaths: photoPaths,
    );
  }

  static Future<void> recordProgress(
    int assignmentId, {
    String? remarks,
    String? actionTaken,
    List<String> photoPaths = const [],
  }) async {
    final token = await _token();

    await ApiService.postMultipart(
      '/maintenance/assignments/$assignmentId/progress',
      token: token,
      fields: {
        if (remarks != null && remarks.trim().isNotEmpty)
          'remarks': remarks.trim(),
        if (actionTaken != null && actionTaken.trim().isNotEmpty)
          'action_taken': actionTaken.trim(),
      },
      filePaths: photoPaths,
    );
  }

  static Future<void> submitForVerification(
    int assignmentId, {
    required String actionTaken,
    String? remarks,
    required List<String> photoPaths,
  }) async {
    final token = await _token();

    await ApiService.postMultipart(
      '/maintenance/assignments/$assignmentId/submit-for-verification',
      token: token,
      fields: {
        'action_taken': actionTaken.trim(),
        if (remarks != null && remarks.trim().isNotEmpty)
          'remarks': remarks.trim(),
      },
      filePaths: photoPaths,
    );
  }

  static Future<void> verifyRequest(int requestId, {String? remarks}) async {
    final token = await _token();

    await ApiService.post(
      '/maintenance/requests/$requestId/verify',
      token: token,
      body: {
        if (remarks != null && remarks.trim().isNotEmpty)
          'remarks': remarks.trim(),
      },
    );
  }

  static Future<void> rejectVerification(
    int requestId, {
    required String reason,
  }) async {
    final token = await _token();

    await ApiService.post(
      '/maintenance/requests/$requestId/reject-verification',
      token: token,
      body: {'reason': reason.trim()},
    );
  }

  static Future<void> closeRequest(
    int requestId, {
    required String remarks,
  }) async {
    final token = await _token();

    await ApiService.post(
      '/maintenance/requests/$requestId/close',
      token: token,
      body: {'remarks': remarks.trim()},
    );
  }

  static String _analyticsUrl(String path, {DateTimeRange? period}) {
    if (period == null) return path;

    final from =
        '${period.start.year.toString().padLeft(4, '0')}-'
        '${period.start.month.toString().padLeft(2, '0')}-'
        '${period.start.day.toString().padLeft(2, '0')}';

    final to =
        '${period.end.year.toString().padLeft(4, '0')}-'
        '${period.end.month.toString().padLeft(2, '0')}-'
        '${period.end.day.toString().padLeft(2, '0')}';

    return '$path?from=$from&to=$to';
  }

  static Future<Map<String, dynamic>> _getAnalytics(
    String path, {
    DateTimeRange? period,
  }) async {
    final token = await _token();

    final response = await ApiService.get(
      _analyticsUrl(path, period: period),
      token: token,
    );

    final data = response['data'];

    if (data is! Map) {
      throw Exception('Invalid analytics response.');
    }

    return Map<String, dynamic>.from(data);
  }

  static Future<Map<String, dynamic>> getAnalyticsSummary({
    DateTimeRange? period,
  }) {
    return _getAnalytics('/maintenance/analytics/summary', period: period);
  }

  static Future<Map<String, dynamic>> getAnalyticsBreakdowns({
    DateTimeRange? period,
  }) {
    return _getAnalytics('/maintenance/analytics/breakdowns', period: period);
  }

  static Future<Map<String, dynamic>> getAnalyticsDepartments({
    DateTimeRange? period,
  }) {
    return _getAnalytics('/maintenance/analytics/departments', period: period);
  }

  static Future<Map<String, dynamic>> getAnalyticsPerformance({
    DateTimeRange? period,
  }) {
    return _getAnalytics('/maintenance/analytics/performance', period: period);
  }
}
