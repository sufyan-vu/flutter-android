import 'dart:async';

import 'package:flutter/material.dart';

import '../../services/inventory_service.dart';
import '../../services/maintenance_service.dart';

import 'dart:io';

import 'package:image_picker/image_picker.dart';

class AssetCreateScreen extends StatefulWidget {
  const AssetCreateScreen({super.key});

  @override
  State<AssetCreateScreen> createState() => _AssetCreateScreenState();
}

class _AssetCreateScreenState extends State<AssetCreateScreen> {
  final _formKey = GlobalKey<FormState>();

  final _itemSearchController = TextEditingController();
  final _serialController = TextEditingController();
  final _notesController = TextEditingController();

  List<Map<String, dynamic>> _items = [];
  List<Map<String, dynamic>> _departments = [];
  List<Map<String, dynamic>> _locations = [];

  Map<String, dynamic>? _selectedItem;

  int? _departmentId;
  int? _locationId;

  List<int> _locationPath = [];

  String _condition = 'good';
  String _status = 'active';

  DateTime? _purchaseDate;
  DateTime? _warrantyExpiry;

  bool _loading = true;
  bool _searchingItems = false;
  bool _submitting = false;

  String? _error;
  Timer? _searchTimer;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _searchTimer?.cancel();
    _itemSearchController.dispose();
    _serialController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  int? _toInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    return int.tryParse(value.toString());
  }

  final ImagePicker _imagePicker = ImagePicker();

  final List<XFile> _selectedPhotos = [];

  Future<void> _pickPhotos() async {
    final remaining = 10 - _selectedPhotos.length;

    if (remaining <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Maximum 10 photographs allowed.')),
      );
      return;
    }

    final photos = await _imagePicker.pickMultiImage(
      imageQuality: 80,
      limit: remaining,
    );

    if (!mounted || photos.isEmpty) return;

    setState(() {
      _selectedPhotos.addAll(photos);
    });
  }

  void _removePhoto(int index) {
    setState(() {
      _selectedPhotos.removeAt(index);
    });
  }

  Widget _buildAssetPhotosSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Asset Photographs',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        const Text(
          'Take or select photographs of the actual equipment and its installation location.',
          style: TextStyle(color: Colors.grey, fontSize: 12),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _pickPhotos,
          icon: const Icon(Icons.add_a_photo_outlined),
          label: const Text('Add Photographs'),
        ),
        if (_selectedPhotos.isNotEmpty) ...[
          const SizedBox(height: 12),
          SizedBox(
            height: 105,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _selectedPhotos.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                return Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.file(
                        File(_selectedPhotos[index].path),
                        width: 105,
                        height: 105,
                        fit: BoxFit.cover,
                      ),
                    ),
                    Positioned(
                      top: 3,
                      right: 3,
                      child: InkWell(
                        onTap: () => _removePhoto(index),
                        child: const CircleAvatar(
                          radius: 13,
                          backgroundColor: Colors.black54,
                          child: Icon(
                            Icons.close,
                            size: 16,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _loadData() async {
    try {
      final results = await Future.wait([
        MaintenanceService.getLookups(),
        InventoryService.getItems(),
      ]);

      final lookups = results[0] as Map<String, dynamic>;
      final items = results[1] as List<Map<String, dynamic>>;

      if (!mounted) return;

      setState(() {
        _departments = (lookups['departments'] as List? ?? [])
            .map((e) => Map<String, dynamic>.from(e))
            .toList();

        _locations = (lookups['locations'] as List? ?? [])
            .map((e) => Map<String, dynamic>.from(e))
            .toList();

        _items = items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _searchItems(String query) async {
    _searchTimer?.cancel();

    _searchTimer = Timer(const Duration(milliseconds: 350), () async {
      if (!mounted) return;

      setState(() => _searchingItems = true);

      try {
        final results = await InventoryService.getItems(search: query);

        if (!mounted) return;

        setState(() {
          _items = results;
          _searchingItems = false;
        });
      } catch (e) {
        if (!mounted) return;

        setState(() {
          _searchingItems = false;
          _error = e.toString();
        });
      }
    });
  }

  bool _hasDepartment(Map<String, dynamic> location) {
    if (_departmentId == null) return false;

    final departmentIds = location['department_ids'];

    if (departmentIds is! List) return false;

    return departmentIds.any((id) => _toInt(id) == _departmentId);
  }

  List<Map<String, dynamic>> _availableLocations(int? parentId) {
    return _locations.where((location) {
      final locationParentId = _toInt(location['parent_id']);

      return locationParentId == parentId && _hasDepartment(location);
    }).toList();
  }

  void _selectLocation(int level, int? value) {
    setState(() {
      if (value == null) {
        _locationPath = _locationPath.take(level).toList();
      } else {
        _locationPath = [..._locationPath.take(level), value];
      }

      _locationId = _locationPath.isEmpty ? null : _locationPath.last;
    });
  }

  List<Widget> _buildLocationSelectors() {
    final widgets = <Widget>[];

    for (int level = 0; level <= _locationPath.length; level++) {
      final parentId = level == 0 ? null : _locationPath[level - 1];

      final options = _availableLocations(parentId);

      if (options.isEmpty) break;

      final selectedId = level < _locationPath.length
          ? _locationPath[level]
          : null;

      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: DropdownButtonFormField<int>(
            initialValue: selectedId,
            isExpanded: true,
            decoration: _decoration(
              level == 0 ? 'Building / Main Location' : 'Select Sub-location',
            ),
            hint: const Text('Select location'),
            items: options.map((location) {
              return DropdownMenuItem<int>(
                value: _toInt(location['id']),
                child: Text(location['name'].toString()),
              );
            }).toList(),
            onChanged: (value) {
              _selectLocation(level, value);
            },
          ),
        ),
      );
    }

    return widgets;
  }

  InputDecoration _decoration(String label) {
    return InputDecoration(
      labelText: label,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    );
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 12),
      child: Text(
        title,
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _buildItemSelector() {
    final filteredItems = _items;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _itemSearchController,
          decoration: _decoration('Search inventory catalogue').copyWith(
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _searchingItems
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      _itemSearchController.clear();
                      _searchItems('');
                    },
                  ),
          ),
          onChanged: _searchItems,
        ),

        const SizedBox(height: 10),

        if (_selectedItem != null)
          Card(
            child: ListTile(
              leading: const Icon(Icons.inventory_2_outlined),
              title: Text(_selectedItem!['name'].toString()),
              subtitle: Text('Code: ${_selectedItem!['code'] ?? 'N/A'}'),
              trailing: IconButton(
                icon: const Icon(Icons.close),
                onPressed: () {
                  setState(() => _selectedItem = null);
                },
              ),
            ),
          ),

        if (_selectedItem == null && filteredItems.isNotEmpty)
          Container(
            constraints: const BoxConstraints(maxHeight: 220),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade300),
              borderRadius: BorderRadius.circular(8),
            ),
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: filteredItems.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final item = filteredItems[index];

                return ListTile(
                  dense: true,
                  title: Text(item['name'].toString()),
                  subtitle: Text('Code: ${item['code'] ?? 'N/A'}'),
                  trailing: const Icon(Icons.add_circle_outline),
                  onTap: () {
                    setState(() {
                      _selectedItem = item;
                      _itemSearchController.text = item['name'].toString();
                    });
                  },
                );
              },
            ),
          ),

        if (_selectedItem == null && filteredItems.isEmpty && !_searchingItems)
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text('No matching inventory items found.'),
          ),
      ],
    );
  }

  Future<void> _selectDate(bool purchase) async {
    final initialDate = purchase
        ? _purchaseDate ?? DateTime.now()
        : _warrantyExpiry ?? _purchaseDate ?? DateTime.now();

    final firstDate = DateTime(2000);
    final lastDate = DateTime(2100);

    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
    );

    if (picked == null || !mounted) return;

    setState(() {
      if (purchase) {
        _purchaseDate = picked;

        if (_warrantyExpiry != null && _warrantyExpiry!.isBefore(picked)) {
          _warrantyExpiry = null;
        }
      } else {
        _warrantyExpiry = picked;
      }
    });
  }

  String _formatDate(DateTime? date) {
    if (date == null) return '';

    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  Widget _dateField({
    required String label,
    required DateTime? date,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: InputDecorator(
        decoration: _decoration(label)
            .copyWith(suffixIcon: const Icon(Icons.calendar_month)),
        child: Text(
          date == null ? 'Select date' : _formatDate(date),
          style: TextStyle(color: date == null ? Colors.grey : null),
        ),
      ),
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedItem == null) {
      _showMessage('Please select an inventory item.');
      return;
    }

    if (_departmentId == null) {
      _showMessage('Please select a department.');
      return;
    }

    if (_locationId == null) {
      _showMessage('Please select a location.');
      return;
    }

    setState(() => _submitting = true);

    try {
      final asset = await InventoryService.registerAsset(
        inventoryItemId: _toInt(_selectedItem!['id'])!,
        departmentId: _departmentId!,
        locationId: _locationId!,
        condition: _condition,
        status: _status,
        serialNumber: _serialController.text,
        purchaseDate: _formatDate(_purchaseDate).isEmpty
            ? null
            : _formatDate(_purchaseDate),
        warrantyExpiry: _formatDate(_warrantyExpiry).isEmpty
            ? null
            : _formatDate(_warrantyExpiry),
        notes: _notesController.text,
      );
      if (_selectedPhotos.isNotEmpty) {
        try {
          await InventoryService.uploadAssetPhotos(
            assetId: int.parse(asset['id'].toString()),
            imagePaths: _selectedPhotos.map((photo) => photo.path).toList(),
            caption: 'Asset registration photograph',
          );
        } catch (e) {
          throw Exception(
            'Asset was registered (${asset['barcode']}), '
            'but photograph upload failed: $e',
          );
        }
      }

      if (!mounted) return;

      final barcode = asset['barcode']?.toString() ?? 'Generated';

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (context) {
          return AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.check_circle, color: Colors.green),
                SizedBox(width: 10),
                Expanded(child: Text('Asset Registered')),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('The asset has been registered successfully.'),
                const SizedBox(height: 16),
                const Text('Generated Barcode'),
                const SizedBox(height: 5),
                SelectableText(
                  barcode,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            actions: [
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Done'),
              ),
            ],
          );
        },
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Register Asset')),
      body: _loading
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
                          _loading = true;
                          _error = null;
                        });
                        _loadData();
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
                  _sectionTitle('Inventory Item'),
                  _buildItemSelector(),

                  _sectionTitle('Asset Information'),
                  TextFormField(
                    controller: _serialController,
                    decoration: _decoration('Serial number'),
                  ),

                  const SizedBox(height: 12),

                  DropdownButtonFormField<String>(
                    initialValue: _condition,
                    decoration: _decoration('Condition'),
                    items: const [
                      DropdownMenuItem(value: 'good', child: Text('Good')),
                      DropdownMenuItem(value: 'fair', child: Text('Fair')),
                      DropdownMenuItem(
                        value: 'damaged',
                        child: Text('Damaged'),
                      ),
                      DropdownMenuItem(
                        value: 'non_functional',
                        child: Text('Non-functional'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _condition = value);
                      }
                    },
                  ),

                  const SizedBox(height: 12),

                  DropdownButtonFormField<String>(
                    initialValue: _status,
                    decoration: _decoration('Operational status'),
                    items: const [
                      DropdownMenuItem(value: 'active', child: Text('Active')),
                      DropdownMenuItem(
                        value: 'in_repair',
                        child: Text('In Repair'),
                      ),
                      DropdownMenuItem(
                        value: 'retired',
                        child: Text('Retired'),
                      ),
                      DropdownMenuItem(value: 'lost', child: Text('Lost')),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _status = value);
                      }
                    },
                  ),

                  _sectionTitle('Department & Location'),

                  DropdownButtonFormField<int>(
                    initialValue: _departmentId,
                    isExpanded: true,
                    decoration: _decoration('Department'),
                    hint: const Text('Select department'),
                    items: _departments.map((department) {
                      return DropdownMenuItem<int>(
                        value: _toInt(department['id']),
                        child: Text(department['name'].toString()),
                      );
                    }).toList(),
                    onChanged: (value) {
                      setState(() {
                        _departmentId = value;
                        _locationPath = [];
                        _locationId = null;
                      });
                    },
                    validator: (value) {
                      if (value == null) {
                        return 'Please select a department.';
                      }
                      return null;
                    },
                  ),

                  const SizedBox(height: 12),

                  if (_departmentId != null) ..._buildLocationSelectors(),

                  if (_departmentId != null &&
                      _availableLocations(null).isEmpty)
                    const Text(
                      'No locations are assigned to this department.',
                      style: TextStyle(color: Colors.red),
                    ),

                  _sectionTitle('Purchase & Warranty'),

                  _dateField(
                    label: 'Purchase date',
                    date: _purchaseDate,
                    onTap: () => _selectDate(true),
                  ),

                  const SizedBox(height: 12),

                  _dateField(
                    label: 'Warranty expiry',
                    date: _warrantyExpiry,
                    onTap: () => _selectDate(false),
                  ),

                  _sectionTitle('Additional Information'),

                  TextFormField(
                    controller: _notesController,
                    maxLines: 3,
                    maxLength: 5000,
                    decoration: _decoration('Notes'),
                  ),

                  _sectionTitle('Asset Photographs'),

                  _buildAssetPhotosSection(),

                  const SizedBox(height: 24),

                  SizedBox(
                    height: 50,
                    child: FilledButton.icon(
                      onPressed: _submitting ? null : _submit,
                      icon: _submitting
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.save),
                      label: Text(
                        _submitting ? 'Registering...' : 'Register Asset',
                      ),
                    ),
                  ),

                  const SizedBox(height: 30),
                ],
              ),
            ),
    );
  }
}
