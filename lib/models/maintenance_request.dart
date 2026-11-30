class MaintenanceRequest {
  final int id;
  final String referenceNumber;
  final String title;
  final String description;
  final String issueType;
  final String priority;
  final String status;
  final String? submittedAt;
  final String? locationName;
  final String? departmentName;
  final String? reporterName;
  final String? assetName;
  final int photosCount;
  final ActiveAssignment? activeAssignment;

  const MaintenanceRequest({
    required this.id,
    required this.referenceNumber,
    required this.title,
    required this.description,
    required this.issueType,
    required this.priority,
    required this.status,
    this.submittedAt,
    this.locationName,
    this.departmentName,
    this.reporterName,
    this.assetName,
    this.photosCount = 0,
    this.activeAssignment,
  });

  factory MaintenanceRequest.fromJson(Map<String, dynamic> json) {
    final location = json['location'] is Map
        ? Map<String, dynamic>.from(json['location'])
        : <String, dynamic>{};

    final department = json['department'] is Map
        ? Map<String, dynamic>.from(json['department'])
        : <String, dynamic>{};

    final reporter = json['reporter'] is Map
        ? Map<String, dynamic>.from(json['reporter'])
        : <String, dynamic>{};

    final asset = json['asset'] is Map
        ? Map<String, dynamic>.from(json['asset'])
        : <String, dynamic>{};

    final assignment = json['active_assignment'] is Map
        ? ActiveAssignment.fromJson(
            Map<String, dynamic>.from(json['active_assignment']),
          )
        : null;

    return MaintenanceRequest(
      id: _toInt(json['id']),
      referenceNumber: _toText(json['reference_number'], 'N/A'),
      title: _toText(json['title'], 'Untitled complaint'),
      description: _toText(json['description'], ''),
      issueType: _toText(json['issue_type'], 'General'),
      priority: _toText(json['priority'], 'normal'),
      status: _toText(json['status'], 'submitted'),
      submittedAt: json['submitted_at']?.toString(),
      locationName: location['name']?.toString(),
      departmentName: department['name']?.toString(),
      reporterName: reporter['name']?.toString(),
      assetName: asset['item']?.toString(),
      photosCount: _toInt(json['photos_count']),
      activeAssignment: assignment,
    );
  }

  static int _toInt(dynamic value) {
    if (value is int) return value;
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static String _toText(dynamic value, String fallback) {
    final text = value?.toString().trim();
    return text == null || text.isEmpty ? fallback : text;
  }

  String get formattedDate {
    if (submittedAt == null) return 'Date unavailable';

    final date = DateTime.tryParse(submittedAt!);
    if (date == null) return 'Date unavailable';

    final local = date.toLocal();

    return '${local.day.toString().padLeft(2, '0')}/'
        '${local.month.toString().padLeft(2, '0')}/'
        '${local.year}';
  }
}

class ActiveAssignment {
  final int id;
  final String? assignedTo;
  final String? department;
  final String? deadlineAt;
  final String? acknowledgedAt;

  const ActiveAssignment({
    required this.id,
    this.assignedTo,
    this.department,
    this.deadlineAt,
    this.acknowledgedAt,
  });

  factory ActiveAssignment.fromJson(Map<String, dynamic> json) {
    return ActiveAssignment(
      id: MaintenanceRequest._toInt(json['id']),
      assignedTo: json['assigned_to']?.toString(),
      department: json['department']?.toString(),
      deadlineAt: json['deadline_at']?.toString(),
      acknowledgedAt: json['acknowledged_at']?.toString(),
    );
  }
}
