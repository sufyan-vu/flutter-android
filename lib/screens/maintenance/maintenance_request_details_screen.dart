import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
// import 'package:image_picker/image_picker.dart';

import '../../services/auth_service.dart';
import '../../services/maintenance_service.dart';

// import 'package:image_cropper/image_cropper.dart';

import 'square_camera_screen.dart';

class _ActionDialog extends StatefulWidget {
  final String title;
  final List<String> fields;
  final Set<String> requiredFields;

  const _ActionDialog({
    required this.title,
    required this.fields,
    required this.requiredFields,
  });

  @override
  State<_ActionDialog> createState() => _ActionDialogState();
}

class _ActionDialogState extends State<_ActionDialog> {
  late final Map<String, TextEditingController> controllers;

  @override
  void initState() {
    super.initState();

    controllers = {
      for (final field in widget.fields) field: TextEditingController(),
    };
  }

  @override
  void dispose() {
    for (final controller in controllers.values) {
      controller.dispose();
    }

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: widget.fields.map((field) {
            final isLong = {
              'Remarks',
              'Action Taken',
              'Reason',
              'Assignment Remarks',
              'Release Reason',
            }.contains(field);

            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TextField(
                controller: controllers[field],
                maxLines: isLong ? 4 : 1,
                decoration: InputDecoration(
                  labelText: field,
                  border: const OutlineInputBorder(),
                ),
              ),
            );
          }).toList(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final values = <String, String>{};

            for (final field in widget.fields) {
              final value = controllers[field]!.text.trim();

              if (widget.requiredFields.contains(field) && value.isEmpty) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text('$field is required.')));
                return;
              }

              values[field] = value;
            }

            Navigator.pop(context, values);
          },
          child: const Text('Continue'),
        ),
      ],
    );
  }
}

class MaintenanceRequestDetailsScreen extends StatefulWidget {
  final int requestId;

  const MaintenanceRequestDetailsScreen({super.key, required this.requestId});

  @override
  State<MaintenanceRequestDetailsScreen> createState() =>
      _MaintenanceRequestDetailsScreenState();
}

class _MaintenanceRequestDetailsScreenState
    extends State<MaintenanceRequestDetailsScreen> {
  late Future<Map<String, dynamic>> _detailsFuture;

  bool _busy = false;
  late Map<String, dynamic> _currentUser;

  @override
  void initState() {
    super.initState();
    _loadDetails();
  }

  void _loadDetails() {
    _detailsFuture = _loadScreenData();
  }

  Future<Map<String, dynamic>> _loadScreenData() async {
    final results = await Future.wait([
      MaintenanceService.getRequestDetails(widget.requestId),
      AuthService.getUser(),
    ]);

    final data = Map<String, dynamic>.from(results[0]);
    data['_current_user'] = results[1];

    return data;
  }

  Future<void> _refresh() async {
    setState(_loadDetails);
    await _detailsFuture;
  }

  String _value(dynamic value, [String fallback = 'Not available']) {
    if (value == null || value.toString().trim().isEmpty) {
      return fallback;
    }
    return value.toString();
  }

  bool _can(String permission, {int? departmentId}) {
    return AuthService.hasPermission(
      _currentUser,
      permission,
      departmentId: departmentId,
    );
  }

  String _date(dynamic value) {
    if (value == null) return 'Not available';

    final date = DateTime.tryParse(value.toString());
    if (date == null) return 'Not available';

    final local = date.toLocal();

    return '${local.day.toString().padLeft(2, '0')}/'
        '${local.month.toString().padLeft(2, '0')}/'
        '${local.year} '
        '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
  }

  String _label(String value) {
    return value
        .replaceAll('_', ' ')
        .split(' ')
        .map(
          (word) => word.isEmpty
              ? word
              : '${word[0].toUpperCase()}${word.substring(1)}',
        )
        .join(' ');
  }

  Map<String, dynamic> _map(dynamic value) {
    if (value is Map) return Map<String, dynamic>.from(value);
    return {};
  }

  List<Map<String, dynamic>> _list(dynamic value) {
    if (value is! List) return [];

    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  // ---------------------------------------------------------
  // General workflow action handling
  // ---------------------------------------------------------

  Future<void> _runAction(
    String successMessage,
    Future<void> Function() action,
  ) async {
    if (_busy) return;

    setState(() => _busy = true);

    try {
      await action();

      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(successMessage)));

      await _refresh();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Action failed: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<Map<String, String>?> _showActionDialog({
    required String title,
    required List<String> fields,
    Set<String> requiredFields = const {},
  }) async {
    return showDialog<Map<String, String>>(
      context: context,
      builder: (dialogContext) => _ActionDialog(
        title: title,
        fields: fields,
        requiredFields: requiredFields,
      ),
    );
  }

  Future<bool?> _confirmAction(String title, String message) {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
  }

  Future<List<String>> _pickPhotos({int limit = 5}) async {
    final photos = <String>[];

    while (photos.length < limit && mounted) {
      final navigator = Navigator.of(context);

      final photoPath = await navigator.push<String>(
        MaterialPageRoute(builder: (_) => const SquareCameraScreen()),
      );

      if (!mounted || photoPath == null) break;

      photos.add(photoPath);

      if (photos.length >= limit) break;

      final takeAnother = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Photograph captured'),
          content: Text(
            '${photos.length} photograph(s) captured. '
            'Would you like to take another?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Finish'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Take Another'),
            ),
          ],
        ),
      );

      if (!mounted || takeAnother != true) break;
    }

    return photos;
  }
  // ---------------------------------------------------------
  // Assignment actions
  // ---------------------------------------------------------

  Future<void> _assignRequest(int requestId) async {
    try {
      final lookups = await MaintenanceService.getLookups();

      if (!mounted) return;

      final rawDepartments = lookups['departments'];

      if (rawDepartments is! List) {
        throw Exception('Unable to load departments.');
      }

      final departments = rawDepartments
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .where((department) {
            final id = int.tryParse(department['id']?.toString() ?? '');

            return id != null && _can('maintenance.assign', departmentId: id);
          })
          .toList();

      if (departments.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'You are not authorized to assign requests to any department.',
            ),
          ),
        );
        return;
      }

      final values = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (_) => _AssignmentDialog(departments: departments),
      );

      if (!mounted || values == null) return;

      final departmentId = values['department_id'] as int;
      final technicianId = values['technician_id'] as int;
      final deadline = values['deadline'] as DateTime;

      if (!deadline.isAfter(DateTime.now())) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please select a future deadline.')),
        );
        return;
      }

      await _runAction(
        'Maintenance request assigned successfully.',
        () => MaintenanceService.assignRequest(
          requestId: requestId,
          departmentId: departmentId,
          assignedTo: technicianId,
          deadlineAt: deadline.toIso8601String(),
          remarks: values['remarks'] as String?,
          releaseReason: values['release_reason'] as String?,
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _acknowledge(int assignmentId) async {
    final confirmed = await _confirmAction(
      'Acknowledge Assignment',
      'Do you want to acknowledge this maintenance assignment?',
    );

    if (!mounted) return;
    if (confirmed != true) return;

    await _runAction(
      'Assignment acknowledged successfully.',
      () => MaintenanceService.acknowledgeAssignment(assignmentId),
    );
  }

  // ---------------------------------------------------------
  // Technician work actions
  // ---------------------------------------------------------

  Future<void> _startWork(int assignmentId) async {
    final values = await _showActionDialog(
      title: 'Start Work',
      fields: ['Remarks'],
    );

    if (!mounted) return;
    if (values == null) return;

    await _runAction(
      'Work started successfully.',
      () => MaintenanceService.startWork(
        assignmentId,
        remarks: values['Remarks'],
      ),
    );
  }

  Future<void> _recordInspection(int assignmentId) async {
    final values = await _showActionDialog(
      title: 'Record Inspection',
      fields: ['Remarks', 'Action Taken'],
    );

    if (!mounted) return;
    if (values == null) return;

    final photos = await _pickPhotos();

    if (!mounted) return;

    await _runAction(
      'Inspection recorded successfully.',
      () => MaintenanceService.recordInspection(
        assignmentId,
        remarks: values['Remarks'],
        actionTaken: values['Action Taken'],
        photoPaths: photos,
      ),
    );
  }

  Future<void> _recordProgress(int assignmentId) async {
    final values = await _showActionDialog(
      title: 'Update Work Progress',
      fields: ['Remarks', 'Action Taken'],
    );

    if (!mounted) return;
    if (values == null) return;

    final photos = await _pickPhotos();

    if (!mounted) return;

    await _runAction(
      'Work progress updated successfully.',
      () => MaintenanceService.recordProgress(
        assignmentId,
        remarks: values['Remarks'],
        actionTaken: values['Action Taken'],
        photoPaths: photos,
      ),
    );
  }

  Future<void> _submitCompletion(int assignmentId) async {
    final values = await _showActionDialog(
      title: 'Submit for Verification',
      fields: ['Action Taken', 'Remarks'],
      requiredFields: {'Action Taken'},
    );

    if (!mounted) return;
    if (values == null) return;

    final photos = await _pickPhotos();

    if (!mounted) return;

    if (photos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('At least one completion photograph is required.'),
        ),
      );
      return;
    }

    await _runAction(
      'Completion submitted for verification.',
      () => MaintenanceService.submitForVerification(
        assignmentId,
        actionTaken: values['Action Taken']!,
        remarks: values['Remarks'],
        photoPaths: photos,
      ),
    );
  }

  // ---------------------------------------------------------
  // Verification and closure actions
  // ---------------------------------------------------------

  Future<void> _verifyRequest(int requestId) async {
    final values = await _showActionDialog(
      title: 'Verify Complaint',
      fields: ['Remarks'],
    );

    if (!mounted) return;
    if (values == null) return;

    await _runAction(
      'Complaint verified successfully.',
      () => MaintenanceService.verifyRequest(
        requestId,
        remarks: values['Remarks'],
      ),
    );
  }

  Future<void> _rejectVerification(int requestId) async {
    final values = await _showActionDialog(
      title: 'Reject Verification',
      fields: ['Reason'],
      requiredFields: {'Reason'},
    );

    if (!mounted) return;
    if (values == null) return;

    if (values['Reason']!.length < 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Reason must be at least 5 characters.')),
      );
      return;
    }

    await _runAction(
      'Verification rejected. The technician can continue the work.',
      () => MaintenanceService.rejectVerification(
        requestId,
        reason: values['Reason']!,
      ),
    );
  }

  Future<void> _closeRequest(int requestId) async {
    final values = await _showActionDialog(
      title: 'Close Complaint',
      fields: ['Remarks'],
      requiredFields: {'Remarks'},
    );

    if (!mounted) return;
    if (values == null) return;

    if (values['Remarks']!.length < 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Remarks must be at least 5 characters.')),
      );
      return;
    }

    await _runAction(
      'Complaint closed successfully.',
      () => MaintenanceService.closeRequest(
        requestId,
        remarks: values['Remarks']!,
      ),
    );
  }

  // ---------------------------------------------------------
  // Main screen
  // ---------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Complaint Details')),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _detailsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Unable to load complaint details.'),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () => setState(_loadDetails),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            );
          }

          final data = snapshot.data ?? {};

          _currentUser = _map(data['_current_user']);

          final currentUserId = int.tryParse(
            _currentUser['id']?.toString() ?? '',
          );

          final department = _map(data['department']);
          final assignment = _map(data['active_assignment']);
          final location = _map(data['location']);
          final asset = _map(data['asset']);
          final reporter = _map(data['reporter']);
          final verification = _map(data['verification']);
          final closure = _map(data['closure']);

          final reportingDepartmentId = int.tryParse(
            department['id']?.toString() ?? '',
          );

          final assignmentDepartmentId = int.tryParse(
            assignment['department_id']?.toString() ?? '',
          );

          final assignmentId = int.tryParse(assignment['id']?.toString() ?? '');

          // Current complaint status
          final status = _value(data['status'], '').toLowerCase();

          // Assignment is allowed only during these workflow stages.
          const assignableStatuses = {
            'submitted',
            'assigned',
            'acknowledged',
            'in_progress',
          };

          final canAssign =
              _can('maintenance.assign') && assignableStatuses.contains(status);

          // Verification permission is scoped to the reporting department.
          final canVerify = _can(
            'maintenance.verify',
            departmentId: reportingDepartmentId,
          );

          final canUpdateAssignment = _can(
            'maintenance.update',
            departmentId: assignmentDepartmentId,
          );

          final canCompleteAssignment = _can(
            'maintenance.complete',
            departmentId: assignmentDepartmentId,
          );

          final isAssignedTechnician =
              currentUserId != null &&
              int.tryParse(assignment['assigned_to_id']?.toString() ?? '') ==
                  currentUserId;

          final canAcknowledge =
              isAssignedTechnician &&
              canUpdateAssignment &&
              status == 'assigned';

          final canStartWork =
              isAssignedTechnician &&
              canUpdateAssignment &&
              status == 'acknowledged';

          final canUpdateWork =
              isAssignedTechnician &&
              canUpdateAssignment &&
              status == 'in_progress';

          final canSubmitCompletion =
              isAssignedTechnician &&
              canCompleteAssignment &&
              status == 'in_progress';

          final canVerifyRequest =
              canVerify && status == 'awaiting_verification';

          final canRejectRequest =
              canVerify && status == 'awaiting_verification';

          final canCloseRequest = canVerify && status == 'verified';

          final assignments = _list(data['assignments']);
          final updates = _list(data['updates']);
          final photos = _list(data['photos']);

          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  _value(data['reference_number']),
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),

                Text(
                  _value(data['title']),
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),

                Row(
                  children: [
                    _chip(_label(_value(data['status']))),
                    const SizedBox(width: 8),
                    _chip('Priority: ${_label(_value(data['priority']))}'),
                  ],
                ),

                const SizedBox(height: 20),

                // Workflow Actions
                if (canAssign ||
                    canAcknowledge ||
                    canStartWork ||
                    canUpdateWork ||
                    canSubmitCompletion ||
                    canVerifyRequest ||
                    canRejectRequest ||
                    canCloseRequest)
                  _section('Workflow Actions', [
                    if (_busy)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 12),
                        child: LinearProgressIndicator(),
                      ),

                    if (canAssign)
                      _actionButton(
                        'Assign / Reassign',
                        Icons.assignment_ind_outlined,
                        () => _assignRequest(widget.requestId),
                      ),

                    if (canAcknowledge && assignmentId != null)
                      _actionButton(
                        'Acknowledge Assignment',
                        Icons.check_circle_outline,
                        () => _acknowledge(assignmentId),
                      ),

                    if (canStartWork && assignmentId != null)
                      _actionButton(
                        'Start Work',
                        Icons.play_arrow,
                        () => _startWork(assignmentId),
                      ),

                    if (canUpdateWork && assignmentId != null) ...[
                      _actionButton(
                        'Record Inspection',
                        Icons.fact_check_outlined,
                        () => _recordInspection(assignmentId),
                      ),
                      _actionButton(
                        'Update Progress',
                        Icons.update,
                        () => _recordProgress(assignmentId),
                      ),
                    ],

                    if (canSubmitCompletion && assignmentId != null)
                      _actionButton(
                        'Submit for Verification',
                        Icons.task_alt,
                        () => _submitCompletion(assignmentId),
                      ),

                    if (canVerifyRequest) ...[
                      _actionButton(
                        'Verify Complaint',
                        Icons.verified_outlined,
                        () => _verifyRequest(widget.requestId),
                      ),
                      _actionButton(
                        'Reject Verification',
                        Icons.cancel_outlined,
                        () => _rejectVerification(widget.requestId),
                      ),
                    ],

                    if (canCloseRequest)
                      _actionButton(
                        'Close Complaint',
                        Icons.lock_outline,
                        () => _closeRequest(widget.requestId),
                      ),
                  ]),

                _section('Complaint Information', [
                  _field('Description', data['description']),
                  _field('Issue Type', data['issue_type']),
                  _field('Submitted', _date(data['submitted_at'])),
                  _field('Reported By', reporter['name']),
                ]),

                _section('Location and Asset', [
                  _field('Department', department['name']),
                  _field('Location', location['name']),
                  _field('Location Type', location['type']),
                  _field('Asset', asset['item']),
                  _field('Barcode', asset['barcode']),
                  _field('Serial Number', asset['serial_number']),
                ]),

                if (assignment.isNotEmpty)
                  _section('Active Assignment', [
                    _field('Assigned To', assignment['assigned_to']),
                    _field('Department', assignment['department']),
                    _field('Deadline', _date(assignment['deadline_at'])),
                    _field(
                      'Acknowledged',
                      _date(assignment['acknowledged_at']),
                    ),
                  ]),

                if (assignments.isNotEmpty)
                  _section(
                    'Assignment History',
                    assignments.map((item) {
                      return _assignmentCard(item);
                    }).toList(),
                  ),

                _section(
                  'Photographs (${photos.length})',
                  photos.isEmpty
                      ? [const Text('No photographs attached.')]
                      : photos.map((photo) {
                          return _photoRecord(photo);
                        }).toList(),
                ),

                _section('Verification', [
                  _field('Verified At', _date(verification['verified_at'])),
                  _field('Verified By', verification['verified_by']),
                ]),

                _section('Closure', [
                  _field('Closed At', _date(closure['closed_at'])),
                  _field('Closed By', closure['closed_by']),
                  _field('Remarks', closure['remarks']),
                ]),

                _section(
                  'Complaint Timeline',
                  updates.isEmpty
                      ? [const Text('No timeline updates available.')]
                      : updates.map((update) {
                          return _timelineItem(update);
                        }).toList(),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ---------------------------------------------------------
  // Reusable widgets
  // ---------------------------------------------------------

  Widget _actionButton(String label, IconData icon, VoidCallback onPressed) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: _busy ? null : onPressed,
          icon: Icon(icon),
          label: Text(label),
          style: OutlinedButton.styleFrom(
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          ),
        ),
      ),
    );
  }

  Widget _section(String title, List<Widget> children) {
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const Divider(height: 22),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _field(String label, dynamic value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 3),
          Text(_value(value), style: const TextStyle(fontSize: 14)),
        ],
      ),
    );
  }

  Widget _chip(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(text, style: const TextStyle(fontSize: 12)),
    );
  }

  // ---------------------------------------------------------
  // Photographs
  // ---------------------------------------------------------

  Widget _photoRecord(Map<String, dynamic> photo) {
    final photoId = int.tryParse(photo['id'].toString());

    if (photoId == null) {
      return const Text('Invalid photograph record.');
    }

    return FutureBuilder<http.Response>(
      future: MaintenanceService.getMaintenancePhoto(widget.requestId, photoId),
      builder: (context, snapshot) {
        Widget image;

        if (snapshot.connectionState == ConnectionState.waiting) {
          image = const SizedBox(
            height: 180,
            child: Center(child: CircularProgressIndicator()),
          );
        } else if (snapshot.hasError ||
            !snapshot.hasData ||
            snapshot.data!.statusCode != 200) {
          image = Container(
            height: 180,
            alignment: Alignment.center,
            color: Colors.grey.shade200,
            child: const Text('Unable to load photograph'),
          );
        } else {
          image = Image.memory(
            snapshot.data!.bodyBytes,
            width: double.infinity,
            height: double.infinity,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) =>
                const Center(child: Text('Invalid image')),
          );
        }

        return Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _label(_value(photo['photo_type'])),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: Container(
                    width: double.infinity,
                    color: Colors.grey.shade100,
                    child: image,
                  ),
                ),
              ),
              if (_value(photo['caption'], '').isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(photo['caption'].toString()),
              ],
              const SizedBox(height: 6),
              Text(
                'Uploaded by ${_value(photo['uploaded_by'])}\n'
                '${_date(photo['uploaded_at'])}',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
              const Divider(height: 24),
            ],
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------
  // Assignment history
  // ---------------------------------------------------------

  Widget _assignmentCard(Map<String, dynamic> assignment) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _field('Assigned To', assignment['assigned_to']),
          _field('Department', assignment['department']),
          _field('Deadline', _date(assignment['deadline_at'])),
          _field('Acknowledged', _date(assignment['acknowledged_at'])),
          const Divider(),
        ],
      ),
    );
  }

  // ---------------------------------------------------------
  // Complaint timeline
  // ---------------------------------------------------------

  Widget _timelineItem(Map<String, dynamic> update) {
    final remarks = _value(update['remarks'], '');
    final actionTaken = _value(update['action_taken'], '');
    final photos = _list(update['photos']);

    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 9,
            height: 9,
            margin: const EdgeInsets.only(top: 5, right: 12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary,
              shape: BoxShape.circle,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _label(_value(update['event_type'])),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  '${_value(update['user'])} • '
                  '${_date(update['created_at'])}',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
                if (remarks.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(remarks),
                ],
                if (actionTaken.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text('Action taken: $actionTaken'),
                ],
                if (photos.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text('${photos.length} photograph(s) attached'),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AssignmentDialog extends StatefulWidget {
  final List<Map<String, dynamic>> departments;

  const _AssignmentDialog({required this.departments});

  @override
  State<_AssignmentDialog> createState() => _AssignmentDialogState();
}

class _AssignmentDialogState extends State<_AssignmentDialog> {
  int? selectedDepartmentId;
  int? selectedTechnicianId;

  List<Map<String, dynamic>> technicians = [];

  bool loadingTechnicians = false;
  String? technicianError;

  DateTime? deadline;

  final remarksController = TextEditingController();
  final releaseReasonController = TextEditingController();

  @override
  void initState() {
    super.initState();

    if (widget.departments.isNotEmpty) {
      selectedDepartmentId = int.tryParse(
        widget.departments.first['id'].toString(),
      );

      if (selectedDepartmentId != null) {
        _loadTechnicians(selectedDepartmentId!);
      }
    }
  }

  @override
  void dispose() {
    remarksController.dispose();
    releaseReasonController.dispose();
    super.dispose();
  }

  Future<void> _loadTechnicians(int departmentId) async {
    setState(() {
      loadingTechnicians = true;
      selectedTechnicianId = null;
      technicians = [];
      technicianError = null;
    });

    try {
      final result = await MaintenanceService.getTechnicians(departmentId);

      if (!mounted) return;

      setState(() {
        technicians = result;
        loadingTechnicians = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        loadingTechnicians = false;
        technicianError = e.toString();
      });
    }
  }

  Future<void> _selectDeadline() async {
    final now = DateTime.now();

    final initialDate = deadline ?? now.add(const Duration(days: 1));

    final selectedDate = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 10),
    );

    if (!mounted || selectedDate == null) return;

    final selectedTime = await showTimePicker(
      context: context,
      initialTime: deadline != null
          ? TimeOfDay.fromDateTime(deadline!)
          : const TimeOfDay(hour: 17, minute: 0),
    );

    if (!mounted || selectedTime == null) return;

    final selectedDateTime = DateTime(
      selectedDate.year,
      selectedDate.month,
      selectedDate.day,
      selectedTime.hour,
      selectedTime.minute,
    );

    if (!selectedDateTime.isAfter(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a future date and time.')),
      );
      return;
    }

    setState(() {
      deadline = selectedDateTime;
    });
  }

  String _formatDeadline(DateTime value) {
    final date =
        '${value.year}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

    final time =
        '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';

    return '$date $time';
  }

  void _submit() {
    if (selectedDepartmentId == null) return;

    if (selectedTechnicianId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a technician.')),
      );
      return;
    }

    if (deadline == null || !deadline!.isAfter(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a valid future deadline.')),
      );
      return;
    }

    Navigator.pop<Map<String, dynamic>>(context, {
      'department_id': selectedDepartmentId,
      'technician_id': selectedTechnicianId,
      'deadline': deadline,
      'remarks': remarksController.text.trim(),
      'release_reason': releaseReasonController.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Assign Maintenance Request'),
      content: SizedBox(
        width: 450,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DropdownButtonFormField<int>(
                initialValue: selectedDepartmentId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Maintenance Department',
                  border: OutlineInputBorder(),
                ),
                items: widget.departments.map((department) {
                  final id = int.parse(department['id'].toString());

                  return DropdownMenuItem<int>(
                    value: id,
                    child: Text(
                      department['name']?.toString() ?? '',
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                }).toList(),
                onChanged: (value) {
                  if (value == null) return;

                  setState(() {
                    selectedDepartmentId = value;
                  });

                  _loadTechnicians(value);
                },
              ),

              const SizedBox(height: 16),

              DropdownButtonFormField<int>(
                initialValue: selectedTechnicianId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Assign Technician',
                  border: OutlineInputBorder(),
                ),
                hint: Text(
                  loadingTechnicians
                      ? 'Loading technicians...'
                      : 'Select technician',
                ),
                items: technicians.map((technician) {
                  final id = int.parse(technician['id'].toString());

                  final name = technician['name']?.toString() ?? '';

                  final employeeId =
                      technician['employee_id']?.toString() ?? '';

                  return DropdownMenuItem<int>(
                    value: id,
                    child: Text(
                      employeeId.isNotEmpty ? '$name ($employeeId)' : name,
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                }).toList(),
                onChanged: loadingTechnicians || technicians.isEmpty
                    ? null
                    : (value) {
                        setState(() {
                          selectedTechnicianId = value;
                        });
                      },
              ),

              if (loadingTechnicians)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: LinearProgressIndicator(),
                ),

              if (technicianError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    technicianError!,
                    style: const TextStyle(color: Colors.red),
                  ),
                ),

              if (!loadingTechnicians &&
                  technicianError == null &&
                  technicians.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'No eligible technicians found in this department.',
                    style: TextStyle(color: Colors.orange),
                  ),
                ),

              const SizedBox(height: 20),

              const Text(
                'Completion Deadline',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),

              const SizedBox(height: 8),

              OutlinedButton.icon(
                onPressed: _selectDeadline,
                icon: const Icon(Icons.calendar_month),
                label: Text(
                  deadline == null
                      ? 'Select Date and Time'
                      : _formatDeadline(deadline!),
                ),
              ),

              const SizedBox(height: 16),

              TextField(
                controller: remarksController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Assignment Remarks',
                  border: OutlineInputBorder(),
                ),
              ),

              const SizedBox(height: 16),

              TextField(
                controller: releaseReasonController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Release Reason (For Reassignment)',
                  hintText: 'Enter reason if replacing an existing assignment',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: loadingTechnicians ? null : _submit,
          child: const Text('Assign'),
        ),
      ],
    );
  }
}
