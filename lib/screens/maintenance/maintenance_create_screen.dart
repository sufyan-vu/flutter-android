import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'dart:io';
import 'square_camera_screen.dart';
import '../../services/maintenance_service.dart';
import 'asset_scan_screen.dart';

class MaintenanceCreateScreen extends StatefulWidget {
  final Map<String, dynamic>? initialAsset;

  const MaintenanceCreateScreen({super.key, this.initialAsset});

  @override
  State<MaintenanceCreateScreen> createState() =>
      _MaintenanceCreateScreenState();
}

class _MaintenanceCreateScreenState extends State<MaintenanceCreateScreen> {
  final _formKey = GlobalKey<FormState>();

  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();

  final _assetSearchController = TextEditingController();

  final ImagePicker _picker = ImagePicker();

  List<Map<String, dynamic>> _locations = [];
  List<Map<String, dynamic>> _departments = [];
  List<Map<String, dynamic>> _assets = [];
  List<int> _locationPath = [];
  final List<XFile> _photos = [];

  int? _locationId;
  int? _departmentId;
  int? _assetId;

  String _issueType = 'Electrical';
  String _priority = 'normal';

  bool _loadingLookups = true;
  bool _submitting = false;

  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.initialAsset != null) {
      final asset = widget.initialAsset!;

      _assetId = int.tryParse(asset['id'].toString());
      _locationId = int.tryParse(asset['location_id'].toString());
      _departmentId = int.tryParse(asset['department_id'].toString());

      _assets = [asset];
      _assetSearchController.text = asset['barcode']?.toString() ?? '';
    }
    _loadLookups();
  }

  int? _parentId(Map<String, dynamic> location) {
    return int.tryParse(location['parent_id']?.toString() ?? '');
  }

  int _id(Map<String, dynamic> location) {
    return int.parse(location['id'].toString());
  }

  bool _hasDepartment(Map<String, dynamic> location, int departmentId) {
    final departmentIds = location['department_ids'];

    if (departmentIds is! List) return false;

    return departmentIds.any(
      (id) => int.tryParse(id.toString()) == departmentId,
    );
  }

  bool _hasDepartmentInSubtree(int locationId, int departmentId) {
    final location = _locations.firstWhere(
      (item) => _id(item) == locationId,
      orElse: () => <String, dynamic>{},
    );

    if (location.isEmpty) return false;

    if (_hasDepartment(location, departmentId)) return true;

    final children = _locations.where((item) => _parentId(item) == locationId);

    return children.any(
      (child) => _hasDepartmentInSubtree(_id(child), departmentId),
    );
  }

  List<Map<String, dynamic>> _availableLocations(int? parentId) {
    if (_departmentId == null) return [];

    return _locations.where((location) {
      return _parentId(location) == parentId &&
          _hasDepartmentInSubtree(_id(location), _departmentId!);
    }).toList();
  }

  List<int> _buildLocationPath(int locationId) {
    final path = <int>[];
    int? currentId = locationId;

    while (currentId != null) {
      final location = _locations.firstWhere(
        (item) => _id(item) == currentId,
        orElse: () => <String, dynamic>{},
      );

      if (location.isEmpty) break;

      path.insert(0, currentId);
      currentId = _parentId(location);
    }

    return path;
  }

  Future<void> _scanAsset() async {
    final asset = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (_) => const AssetScanScreen(complaintMode: true),
      ),
    );

    if (!mounted || asset == null) return;

    setState(() {
      _assetId = int.tryParse(asset['id'].toString());
      _departmentId = int.tryParse(asset['department_id'].toString());
      _locationId = int.tryParse(asset['location_id'].toString());

      _locationPath = _locationId == null
          ? []
          : _buildLocationPath(_locationId!);

      _assets = [asset];
      _assetSearchController.text = asset['barcode']?.toString() ?? '';
    });
  }

  List<Widget> _buildLocationSelectors() {
    final selectors = <Widget>[];

    for (int level = 0; level <= _locationPath.length; level++) {
      final parentId = level == 0 ? null : _locationPath[level - 1];
      final options = _availableLocations(parentId);

      if (options.isEmpty) break;

      final selectedId = level < _locationPath.length
          ? _locationPath[level]
          : null;

      selectors.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: DropdownButtonFormField<int>(
            initialValue: selectedId,
            isExpanded: true,
            decoration: _decoration(
              level == 0 ? 'Select building' : 'Select next location level',
            ),
            items: options.map((location) {
              return DropdownMenuItem<int>(
                value: _id(location),
                child: Text(
                  location['name'].toString(),
                  overflow: TextOverflow.ellipsis,
                ),
              );
            }).toList(),
            onChanged: (value) {
              if (value == null) return;

              setState(() {
                _locationPath = _locationPath.take(level).toList()..add(value);

                _locationId = value;

                _assetId = null;
                _assets = [];
                _assetSearchController.clear();
              });
            },
          ),
        ),
      );
    }

    if (_locationPath.isEmpty && selectors.isEmpty) {
      selectors.add(
        const Text('No locations are assigned to this department.'),
      );
    }

    return selectors;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _assetSearchController.dispose();
    super.dispose();
  }

  Future<void> _loadLookups() async {
    try {
      final result = await MaintenanceService.getLookups();

      if (!mounted) return;

      setState(() {
        _locations = _asMapList(result['locations']);
        _departments = _asMapList(result['departments']);

        if (widget.initialAsset != null && _locationId != null) {
          _locationPath = _buildLocationPath(_locationId!);
        }

        _loadingLookups = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _loadingLookups = false;
        _error = e.toString();
      });
    }
  }

  List<Map<String, dynamic>> _asMapList(dynamic value) {
    if (value is! List) return [];

    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Future<void> _pickPhotos() async {
    final remaining = 5 - _photos.length;

    if (remaining <= 0) {
      _showMessage('You can attach a maximum of five photos.');
      return;
    }

    try {
      final selected = await _picker.pickMultiImage(
        limit: remaining,
        imageQuality: 80,
        maxWidth: 1600,
      );

      if (!mounted || selected.isEmpty) return;

      setState(() {
        _photos.addAll(selected.take(remaining));
      });
    } catch (e) {
      _showMessage('Unable to select photos: $e');
    }
  }

Future<void> _takePhoto() async {
  if (_photos.length >= 5) {
    _showMessage('You can attach a maximum of five photos.');
    return;
  }

  try {
    final photoPath = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => const SquareCameraScreen(),
      ),
    );

    if (!mounted || photoPath == null) return;

    setState(() {
      _photos.add(XFile(photoPath));
    });
  } catch (e) {
    _showMessage('Unable to capture photo: $e');
  }
}

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    if (_locationId == null || _departmentId == null) {
      _showMessage('Please select a location and department.');
      return;
    }

    setState(() => _submitting = true);

    try {
      final response = await MaintenanceService.submitComplaint(
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        issueType: _issueType,
        priority: _priority,
        locationId: _locationId!,
        departmentId: _departmentId!,
        assetId: _assetId,
        photoPaths: _photos.map((photo) => photo.path).toList(),
      );

      if (!mounted) return;

      final data = response['data'] is Map
          ? Map<String, dynamic>.from(response['data'])
          : response;

      final reference =
          data['reference_number']?.toString() ??
          data['referenceNumber']?.toString() ??
          'Submitted successfully';

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.check_circle, color: Colors.green),
              SizedBox(width: 10),
              Expanded(child: Text('Complaint submitted')),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Your maintenance complaint has been registered.'),
              const SizedBox(height: 12),
              const Text('Reference number'),
              const SizedBox(height: 4),
              SelectableText(
                reference,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
            ],
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Done'),
            ),
          ],
        ),
      );

      if (!mounted) return;

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      _showMessage(e.toString());
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 10),
      child: Text(
        title,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    );
  }

  InputDecoration _decoration(String label) {
    return InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('New Maintenance Complaint')),
      body: _loadingLookups
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_error!),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () {
                        setState(() {
                          _loadingLookups = true;
                          _error = null;
                        });
                        _loadLookups();
                      },
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            )
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _sectionTitle('Complaint Information'),

                  TextFormField(
                    controller: _titleController,
                    maxLength: 255,
                    decoration: _decoration('Complaint title'),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Please enter a complaint title.';
                      }
                      return null;
                    },
                  ),

                  const SizedBox(height: 12),

                  TextFormField(
                    controller: _descriptionController,
                    maxLines: 4,
                    maxLength: 5000,
                    decoration: _decoration('Description'),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Please describe the problem.';
                      }
                      return null;
                    },
                  ),

                  const SizedBox(height: 12),

                  DropdownButtonFormField<String>(
                    initialValue: _issueType,
                    decoration: _decoration('Issue type'),
                    items:
                        const [
                          'Electrical',
                          'Plumbing',
                          'Carpentry',
                          'Civil',
                          'HVAC',
                          'IT',
                          'Other',
                        ].map((type) {
                          return DropdownMenuItem(
                            value: type,
                            child: Text(type),
                          );
                        }).toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _issueType = value);
                      }
                    },
                  ),

                  const SizedBox(height: 12),

                  DropdownButtonFormField<String>(
                    initialValue: _priority,
                    decoration: _decoration('Priority'),
                    items: const [
                      DropdownMenuItem(value: 'low', child: Text('Low')),
                      DropdownMenuItem(value: 'normal', child: Text('Normal')),
                      DropdownMenuItem(value: 'high', child: Text('High')),
                      DropdownMenuItem(value: 'urgent', child: Text('Urgent')),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _priority = value);
                      }
                    },
                  ),

                  _sectionTitle('Complaint Location'),

                  DropdownButtonFormField<int>(
                    initialValue: _departmentId,
                    isExpanded: true,
                    decoration: _decoration('Select department first'),
                    items: _departments.map((department) {
                      return DropdownMenuItem<int>(
                        value: int.tryParse(department['id'].toString()),
                        child: Text(department['name'].toString()),
                      );
                    }).toList(),
                    onChanged: (value) {
                      setState(() {
                        _departmentId = value;
                        _locationPath = [];
                        _locationId = null;

                        _assetId = null;
                        _assets = [];
                        _assetSearchController.clear();
                      });
                    },
                  ),

                  const SizedBox(height: 12),

                  if (_departmentId != null)
                    ..._buildLocationSelectors()
                  else
                    const Text(
                      'Select a department to view its available locations.',
                      style: TextStyle(color: Colors.black54),
                    ),

                  const SizedBox(height: 8),

                  _sectionTitle('Registered Asset (Optional)'),

                  const Text(
                    'Leave this section empty for general facility complaints.',
                    style: TextStyle(color: Colors.black54),
                  ),

                  const SizedBox(height: 10),

                  TextFormField(
                    controller: _assetSearchController,
                    readOnly: true,
                    decoration: InputDecoration(
                      labelText: 'Registered asset barcode',
                      hintText: 'Scan an asset barcode',
                      border: const OutlineInputBorder(),
                      prefixIcon: const Icon(Icons.qr_code),
                      suffixIcon: _assetId != null
                          ? const Icon(Icons.check_circle, color: Colors.green)
                          : const Icon(Icons.qr_code_scanner),
                    ),
                  ),

                  const SizedBox(height: 10),

                  OutlinedButton.icon(
                    onPressed: _scanAsset,
                    icon: const Icon(Icons.qr_code_scanner),
                    label: const Text('Scan Asset Barcode'),
                  ),

                  if (_assetId != null && _assets.isNotEmpty)
                    Card(
                      child: ListTile(
                        leading: const Icon(
                          Icons.verified,
                          color: Colors.green,
                        ),
                        title: Text(
                          _assets.first['item_name']?.toString() ??
                              'Registered Asset',
                        ),
                        subtitle: Text(
                          'Barcode: ${_assetSearchController.text}',
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            setState(() {
                              _assetId = null;
                              _assets = [];
                              _assetSearchController.clear();
                            });
                          },
                        ),
                      ),
                    ),

                  const SizedBox(height: 12),
                  _sectionTitle('Current Condition Photos'),

                  const Text(
                    'Attach up to five photos. Each photo must be no larger than 5 MB.',
                    style: TextStyle(color: Colors.black54),
                  ),

                  const SizedBox(height: 12),

                  Row(
                    children: [
                      OutlinedButton.icon(
                        onPressed: _photos.length >= 5 ? null : _pickPhotos,
                        icon: const Icon(Icons.photo_library_outlined),
                        label: const Text('Gallery'),
                      ),
                      const SizedBox(width: 10),
                      OutlinedButton.icon(
                        onPressed: _photos.length >= 5 ? null : _takePhoto,
                        icon: const Icon(Icons.camera_alt_outlined),
                        label: const Text('Camera'),
                      ),
                    ],
                  ),

                  if (_photos.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: List.generate(_photos.length, (index) {
                        return Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.file(
                                File(_photos[index].path),
                                width: 90,
                                height: 90,
                                fit: BoxFit.cover,
                              ),
                            ),
                            Positioned(
                              top: 2,
                              right: 2,
                              child: InkWell(
                                onTap: () {
                                  setState(() {
                                    _photos.removeAt(index);
                                  });
                                },
                                child: const CircleAvatar(
                                  radius: 12,
                                  backgroundColor: Colors.black87,
                                  child: Icon(
                                    Icons.close,
                                    size: 15,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        );
                      }),
                    ),
                  ],

                  const SizedBox(height: 28),

                  SizedBox(
                    height: 50,
                    child: FilledButton.icon(
                      onPressed: _submitting ? null : _submit,
                      icon: _submitting
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.send),
                      label: Text(
                        _submitting ? 'Submitting...' : 'Submit Complaint',
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),
                ],
              ),
            ),
    );
  }
}
