import 'package:flutter/material.dart';

import '../../models/maintenance_request.dart';
import '../../services/maintenance_service.dart';
import 'maintenance_create_screen.dart';
import 'maintenance_request_details_screen.dart';

class MaintenanceListScreen extends StatefulWidget {
  const MaintenanceListScreen({super.key});

  @override
  State<MaintenanceListScreen> createState() => _MaintenanceListScreenState();
}

class _MaintenanceListScreenState extends State<MaintenanceListScreen> {
  List<MaintenanceRequest> _requests = [];
  bool _loading = true;
  String? _error;

  final TextEditingController _searchController = TextEditingController();

  String _selectedStatus = 'all';

  final List<Map<String, String>> _statuses = [
    {'value': 'all', 'label': 'All'},
    {'value': 'submitted', 'label': 'Submitted'},
    {'value': 'assigned', 'label': 'Assigned'},
    {'value': 'acknowledged', 'label': 'Acknowledged'},
    {'value': 'in_progress', 'label': 'In Progress'},
    {'value': 'awaiting_verification', 'label': 'Verification'},
    {'value': 'verified', 'label': 'Verified'},
    {'value': 'closed', 'label': 'Closed'},
    {'value': 'rejected', 'label': 'Rejected'},
    {'value': 'cancelled', 'label': 'Cancelled'},
  ];

  @override
  void initState() {
    super.initState();
    _loadRequests();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadRequests() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final result = await MaintenanceService.getRequests();

      if (!mounted) return;

      setState(() {
        _requests = result;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  Future<void> _refresh() async {
    await _loadRequests();
  }

  Future<void> _newComplaint() async {
    final submitted = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const MaintenanceCreateScreen()),
    );

    if (submitted == true && mounted) {
      await _loadRequests();
    }
  }

  Future<void> _openDetails(MaintenanceRequest request) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MaintenanceRequestDetailsScreen(requestId: request.id),
      ),
    );

    if (mounted) {
      await _loadRequests();
    }
  }

  List<MaintenanceRequest> get _filteredRequests {
    final query = _searchController.text.trim().toLowerCase();

    return _requests.where((request) {
      final matchesStatus =
          _selectedStatus == 'all' || request.status == _selectedStatus;

      final searchableText = [
        request.referenceNumber,
        request.title,
        request.description,
        request.locationName ?? '',
        request.departmentName ?? '',
        request.reporterName ?? '',
        request.assetName ?? '',
      ].join(' ').toLowerCase();

      return matchesStatus && (query.isEmpty || searchableText.contains(query));
    }).toList();
  }

  int get _openCount => _requests
      .where(
        (request) =>
            !['closed', 'rejected', 'cancelled'].contains(request.status),
      )
      .length;

  int get _newCount =>
      _requests.where((request) => request.status == 'submitted').length;

  int get _closedCount =>
      _requests.where((request) => request.status == 'closed').length;

  String _statusLabel(String status) {
    return status
        .replaceAll('_', ' ')
        .split(' ')
        .map(
          (word) => word.isEmpty
              ? word
              : '${word[0].toUpperCase()}${word.substring(1)}',
        )
        .join(' ');
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'submitted':
        return Colors.blue;
      case 'assigned':
        return Colors.indigo;
      case 'acknowledged':
        return Colors.teal;
      case 'in_progress':
        return Colors.orange;
      case 'awaiting_verification':
        return Colors.deepPurple;
      case 'verified':
      case 'closed':
        return Colors.green;
      case 'rejected':
      case 'cancelled':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  Color _priorityColor(String priority) {
    switch (priority.toLowerCase()) {
      case 'urgent':
        return Colors.red;
      case 'high':
        return Colors.deepOrange;
      case 'normal':
        return Colors.blueGrey;
      case 'low':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredRequests;

    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: _summaryCard(
                    'Total',
                    _requests.length,
                    Icons.assignment_outlined,
                  ),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: _summaryCard(
                    'Open',
                    _openCount,
                    Icons.pending_actions,
                  ),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: _summaryCard(
                    'New',
                    _newCount,
                    Icons.fiber_new_outlined,
                  ),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: _summaryCard(
                    'Closed',
                    _closedCount,
                    Icons.check_circle_outline,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search complaints...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () {
                          _searchController.clear();
                          setState(() {});
                        },
                        icon: const Icon(Icons.clear),
                      ),
              ),
            ),
          ),
          SizedBox(
            height: 49,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: _statuses.map((status) {
                final selected = _selectedStatus == status['value'];

                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceChip(
                    label: Text(status['label']!),
                    selected: selected,
                    onSelected: (_) {
                      setState(() {
                        _selectedStatus = status['value']!;
                      });
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          Expanded(child: _buildContent(filtered)),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _newComplaint,
        icon: const Icon(Icons.add),
        label: const Text('New Complaint'),
      ),
    );
  }

  Widget _summaryCard(String label, int value, IconData icon) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 3),
        child: Column(
          children: [
            Icon(icon, size: 19, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 5),
            Text(
              value.toString(),
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(fontSize: 10),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(List<MaintenanceRequest> requests) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(25),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                'Unable to load maintenance requests',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _loadRequests,
                child: const Text('Try Again'),
              ),
            ],
          ),
        ),
      );
    }

    if (requests.isEmpty) {
      return RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 90),
            const Icon(Icons.inbox_outlined, size: 48, color: Colors.grey),
            const SizedBox(height: 14),
            Center(
              child: Text(
                _searchController.text.isNotEmpty || _selectedStatus != 'all'
                    ? 'No matching complaints found.'
                    : 'No maintenance requests found.',
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: requests.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          return _requestCard(requests[index]);
        },
      ),
    );
  }

  Widget _requestCard(MaintenanceRequest request) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => _openDetails(request),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      request.referenceNumber,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.primary,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  _statusChip(request.status),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                request.title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                request.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: Colors.grey.shade700),
              ),
              const Divider(height: 22),
              _infoRow('Issue Type', request.issueType),
              _infoRow(
                'Priority',
                request.priority.toUpperCase(),
                valueColor: _priorityColor(request.priority),
              ),
              _infoRow('Location', request.locationName ?? 'Not specified'),
              _infoRow('Department', request.departmentName ?? 'Not specified'),
              _infoRow('Asset', request.assetName ?? 'General complaint'),
              _infoRow('Reported By', request.reporterName ?? 'Unknown'),
              _infoRow('Submitted', request.formattedDate),
              if (request.photosCount > 0)
                _infoRow('Photographs', '${request.photosCount} attached'),
              if (request.activeAssignment != null) ...[
                const Divider(height: 22),
                const Text(
                  'Active Assignment',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                _infoRow(
                  'Assigned To',
                  request.activeAssignment!.assignedTo ?? 'Not specified',
                ),
                _infoRow(
                  'Team',
                  request.activeAssignment!.department ?? 'Not specified',
                ),
              ],
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  'View details  ›',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 105,
            child: Text(
              label,
              style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: valueColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusChip(String status) {
    final color = _statusColor(status);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        _statusLabel(status),
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
