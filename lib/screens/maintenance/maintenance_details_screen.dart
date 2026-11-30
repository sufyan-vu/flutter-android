import 'package:flutter/material.dart';

import '../../models/maintenance_request.dart';
import '../../services/maintenance_service.dart';
import '../../theme/app_theme.dart';

class MaintenanceDetailsScreen extends StatefulWidget {
  final int requestId;

  const MaintenanceDetailsScreen({super.key, required this.requestId});

  @override
  State<MaintenanceDetailsScreen> createState() =>
      _MaintenanceDetailsScreenState();
}

class _MaintenanceDetailsScreenState extends State<MaintenanceDetailsScreen> {
  late Future<MaintenanceRequest> _requestFuture;

  @override
  void initState() {
    super.initState();
    _requestFuture = MaintenanceService.getRequest(widget.requestId);
  }

  void _reload() {
    setState(() {
      _requestFuture = MaintenanceService.getRequest(widget.requestId);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Complaint Details')),
      body: FutureBuilder<MaintenanceRequest>(
        future: _requestFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(25),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      size: 48,
                      color: Colors.grey,
                    ),
                    const SizedBox(height: 12),
                    const Text('Unable to load complaint details.'),
                    const SizedBox(height: 15),
                    ElevatedButton(
                      onPressed: _reload,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            );
          }

          final request = snapshot.data!;

          return RefreshIndicator(
            onRefresh: () async => _reload(),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(17),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'REFERENCE NUMBER',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          request.referenceNumber,
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primary,
                          ),
                        ),
                        const SizedBox(height: 17),
                        Text(
                          request.title,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _statusTag(request.status),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 15),

                _section('Complaint Information', [
                  _detail('Description', request.description),
                  _detail('Issue Type', request.issueType),
                  _detail('Priority', request.priority.toUpperCase()),
                  _detail('Submitted', request.formattedDate),
                ]),

                const SizedBox(height: 15),

                _section('Location and Assignment', [
                  _detail('Location', request.locationName ?? 'Not available'),
                  _detail(
                    'Department',
                    request.departmentName ?? 'Not available',
                  ),
                  _detail(
                    'Reported By',
                    request.reporterName ?? 'Not available',
                  ),
                  _detail(
                    'Registered Asset',
                    request.assetName ?? 'General facility complaint',
                  ),
                ]),

                const SizedBox(height: 20),

                const Text(
                  'Further workflow information and photographs will appear here as we connect the remaining maintenance API data.',
                  style: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _section(String title, List<Widget> children) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const Divider(height: 22),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _detail(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12),
          ),
          const SizedBox(height: 4),
          Text(
            value.isEmpty ? 'Not available' : value,
            style: const TextStyle(fontSize: 14, color: AppTheme.textPrimary),
          ),
        ],
      ),
    );
  }

  Widget _statusTag(String status) {
    final color = status == 'closed' || status == 'verified'
        ? Colors.green
        : status == 'rejected' || status == 'cancelled'
        ? Colors.red
        : AppTheme.primary;

    final label = status
        .split('_')
        .map(
          (word) => word.isEmpty
              ? word
              : '${word[0].toUpperCase()}${word.substring(1)}',
        )
        .join(' ');

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
      ),
    );
  }
}
