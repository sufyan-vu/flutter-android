import 'package:flutter/material.dart';

import '../../services/maintenance_service.dart';

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  bool _loading = true;
  String? _error;

  DateTimeRange? _period;

  Map<String, dynamic> _summary = {};
  Map<String, dynamic> _breakdowns = {};
  Map<String, dynamic> _departments = {};
  Map<String, dynamic> _performance = {};

  @override
  void initState() {
    super.initState();
    _loadAnalytics();
  }

  Future<void> _loadAnalytics() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final results = await Future.wait([
        MaintenanceService.getAnalyticsSummary(period: _period),
        MaintenanceService.getAnalyticsBreakdowns(period: _period),
        MaintenanceService.getAnalyticsDepartments(period: _period),
        MaintenanceService.getAnalyticsPerformance(period: _period),
      ]);

      if (!mounted) return;

      setState(() {
        _summary = results[0];
        _breakdowns = results[1];
        _departments = results[2];
        _performance = results[3];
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

  Future<void> _selectPeriod() async {
    final now = DateTime.now();

    final selected = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 1),
      initialDateRange:
          _period ??
          DateTimeRange(start: DateTime(now.year, now.month - 11, 1), end: now),
      helpText: 'Select reporting period',
    );

    if (!mounted || selected == null) return;

    setState(() => _period = selected);
    await _loadAnalytics();
  }

  void _clearPeriod() {
    setState(() => _period = null);
    _loadAnalytics();
  }

  Map<String, dynamic> _map(dynamic value) {
    if (value is Map) {
      return Map<String, dynamic>.from(value);
    }
    return {};
  }

  List<Map<String, dynamic>> _list(dynamic value) {
    if (value is! List) return [];

    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  num _number(dynamic value) {
    if (value is num) return value;
    return num.tryParse(value?.toString() ?? '') ?? 0;
  }

  String _value(dynamic value) {
    if (value == null || value.toString().isEmpty) return '—';
    return value.toString();
  }

  String _firstValue(Map<String, dynamic> item, List<String> keys) {
    for (final key in keys) {
      final value = item[key];
      if (value != null && value.toString().isNotEmpty) {
        return value.toString();
      }
    }
    return 'Unknown';
  }

  String _dateText(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final summary = _map(_summary['summary']);

    return Scaffold(
      backgroundColor: Colors.white,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? _buildError()
          : RefreshIndicator(
              onRefresh: _loadAnalytics,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _buildPeriodFilter(),
                  const SizedBox(height: 22),

                  _sectionTitle('Maintenance Overview'),
                  const SizedBox(height: 10),
                  _buildSummaryCards(summary),

                  const SizedBox(height: 26),
                  _sectionTitle('Monthly Complaints'),
                  const SizedBox(height: 10),
                  _buildMonthlyTrends(),

                  const SizedBox(height: 26),
                  _sectionTitle('Asset and Category Report'),
                  const SizedBox(height: 10),
                  _buildCategoryAnalysis(),

                  const SizedBox(height: 12),
                  _buildRepeatedAssets(),

                  const SizedBox(height: 26),
                  _sectionTitle('Reporting Departments'),
                  const SizedBox(height: 10),
                  _buildDepartments(),

                  const SizedBox(height: 26),
                  _sectionTitle('Maintenance Team Performance'),
                  const SizedBox(height: 10),
                  _buildTeams(),

                  const SizedBox(height: 26),
                  _sectionTitle('Technician Performance'),
                  const SizedBox(height: 10),
                  _buildTechnicians(),

                  const SizedBox(height: 30),
                ],
              ),
            ),
    );
  }

  Widget _buildError() {
    return RefreshIndicator(
      onRefresh: _loadAnalytics,
      child: ListView(
        padding: const EdgeInsets.all(30),
        children: [
          const SizedBox(height: 100),
          const Icon(Icons.cloud_off_outlined, size: 45, color: Colors.grey),
          const SizedBox(height: 16),
          const Text(
            'Unable to load reports',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Text(_error!, textAlign: TextAlign.center),
          const SizedBox(height: 20),
          Center(
            child: OutlinedButton.icon(
              onPressed: _loadAnalytics,
              icon: const Icon(Icons.refresh),
              label: const Text('Try Again'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPeriodFilter() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        children: [
          const Icon(Icons.calendar_month_outlined, size: 21),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Reporting Period',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  _period == null
                      ? 'Last 12 months'
                      : '${_dateText(_period!.start)} - '
                            '${_dateText(_period!.end)}',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                ),
              ],
            ),
          ),
          TextButton(onPressed: _selectPeriod, child: const Text('Change')),
          if (_period != null)
            IconButton(
              tooltip: 'Reset period',
              onPressed: _clearPeriod,
              icon: const Icon(Icons.close, size: 19),
            ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: Colors.black87,
      ),
    );
  }

  Widget _buildSummaryCards(Map<String, dynamic> data) {
    final cards = [
      ('Total Complaints', _number(data['total_complaints']).toInt()),
      ('Open Complaints', _number(data['open_complaints']).toInt()),
      ('Completed', _number(data['completed_complaints']).toInt()),
      ('Awaiting Verification', _number(data['pending_verification']).toInt()),
    ];

    // Overdue count comes from the department report, not summary API.
    final departments = _list(_departments['departments']);
    final overdue = departments.fold<num>(
      0,
      (total, item) => total + _number(item['overdue_complaints']),
    );

    return Column(
      children: [
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: cards.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 1.8,
          ),
          itemBuilder: (context, index) {
            final item = cards[index];

            return Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: Colors.grey.shade300),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    item.$1,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    item.$2.toString(),
                    style: const TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.w700,
                      color: Colors.black87,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _smallMetric('Overdue Complaints', overdue.toInt()),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _smallMetric(
                'Average Repair Time',
                '${_value(data['average_repair_hours'])} hours',
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _smallMetric(String title, dynamic value) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
          ),
          const SizedBox(height: 5),
          Text(
            value.toString(),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthlyTrends() {
    final trends = _list(_breakdowns['monthly_trends']);

    if (trends.isEmpty) {
      return _emptyMessage('No monthly data available.');
    }

    final maxValue = trends.fold<num>(1, (maximum, item) {
      final complaints = _number(item['complaint_count']);
      final repaired = _number(item['repaired_count']);
      final current = complaints > repaired ? complaints : repaired;
      return current > maximum ? current : maximum;
    });

    return _simpleContainer(
      Column(
        children: trends.map((item) {
          final month = _firstValue(item, ['month', 'period']);
          final complaints = _number(item['complaint_count']);
          final repaired = _number(item['repaired_count']);

          return Padding(
            padding: const EdgeInsets.only(bottom: 17),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  month,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                _trendBar('Complaints', complaints, maxValue, Colors.blueGrey),
                const SizedBox(height: 6),
                _trendBar('Repaired', repaired, maxValue, Colors.green),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _trendBar(String label, num value, num maxValue, Color color) {
    return Row(
      children: [
        SizedBox(
          width: 85,
          child: Text(
            label,
            style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
          ),
        ),
        Expanded(
          child: LinearProgressIndicator(
            value: (value / maxValue).clamp(0.0, 1.0).toDouble(),
            minHeight: 8,
            color: color,
            backgroundColor: Colors.grey.shade200,
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 25,
          child: Text(
            value.toInt().toString(),
            textAlign: TextAlign.end,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }

  Widget _buildCategoryAnalysis() {
    final faulty = _list(_breakdowns['faulty_categories']);
    final repaired = _list(_breakdowns['repaired_categories']);

    return Column(
      children: [
        _dataList(
          title: 'Most Faulty Categories',
          items: faulty,
          nameKeys: ['category_name', 'name'],
          valueKey: 'complaint_count',
          valueLabel: 'complaints',
        ),
        const SizedBox(height: 10),
        _dataList(
          title: 'Repaired Categories',
          items: repaired,
          nameKeys: ['category_name', 'name'],
          valueKey: 'repaired_count',
          valueLabel: 'repaired',
        ),
      ],
    );
  }

  Widget _buildRepeatedAssets() {
    final repeated = _map(_breakdowns['repeated_assets']);
    final assets = _list(repeated['items']);

    return _simpleContainer(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Repeatedly Faulty Assets',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 5),
          Text(
            'Total affected assets: ${_value(repeated['total'])}',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
          ),
          const Divider(height: 20),
          if (assets.isEmpty)
            const Text('No repeatedly faulty assets found.')
          else
            ...assets.map((asset) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 9),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _firstValue(asset, ['item_name', 'name']),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Barcode: ${_value(asset['barcode'])}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade700,
                      ),
                    ),
                    Text(
                      'Serial: ${_value(asset['serial_number'])}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade700,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Reported ${_value(asset['complaint_count'])} times'
                      '  |  Repaired ${_value(asset['repaired_count'])} times',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (asset != assets.last) const Divider(height: 20),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildDepartments() {
    final items = _list(_departments['departments']);

    return _performanceList(
      items: items,
      nameKeys: ['name'],
      countKeys: const [
        ('Total', 'total_complaints'),
        ('Completed', 'completed_complaints'),
        ('Open', 'open_complaints'),
        ('Overdue', 'overdue_complaints'),
      ],
      averageKey: 'average_repair_hours',
    );
  }

  Widget _buildTeams() {
    final items = _list(_performance['teams']);

    return _performanceList(
      items: items,
      nameKeys: ['team_name'],
      countKeys: const [
        ('Assigned', 'assigned_tasks'),
        ('Completed', 'completed_tasks'),
        ('Active', 'active_tasks'),
        ('Overdue', 'overdue_tasks'),
      ],
      averageKey: 'average_repair_hours',
    );
  }

  Widget _buildTechnicians() {
    final items = _list(_performance['technicians']);

    return _performanceList(
      items: items,
      nameKeys: ['technician_name'],
      countKeys: const [
        ('Assigned', 'assigned_tasks'),
        ('Completed', 'completed_tasks'),
        ('Active', 'active_tasks'),
        ('Overdue', 'overdue_tasks'),
      ],
      averageKey: 'average_repair_hours',
    );
  }

  Widget _performanceList({
    required List<Map<String, dynamic>> items,
    required List<String> nameKeys,
    required List<(String, String)> countKeys,
    required String averageKey,
  }) {
    if (items.isEmpty) {
      return _emptyMessage('No records available for this period.');
    }

    return _simpleContainer(
      Column(
        children: items.map((item) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _firstValue(item, nameKeys),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 22,
                  runSpacing: 12,
                  children: countKeys.map((entry) {
                    return _inlineMetric(entry.$1, item[entry.$2] ?? 0);
                  }).toList(),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text(
                      'Average repair time',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade700,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${_value(item[averageKey])} hours',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
                if (item != items.last) const Divider(height: 25),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _inlineMetric(String label, dynamic value) {
    return SizedBox(
      width: 65,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
          ),
          const SizedBox(height: 4),
          Text(
            value.toString(),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }

  Widget _dataList({
    required String title,
    required List<Map<String, dynamic>> items,
    required List<String> nameKeys,
    required String valueKey,
    required String valueLabel,
  }) {
    return _simpleContainer(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          const Divider(height: 20),
          if (items.isEmpty)
            const Text('No records available.')
          else
            ...items.map((item) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Expanded(child: Text(_firstValue(item, nameKeys))),
                    const SizedBox(width: 8),
                    Text(
                      '${_value(item[valueKey])} $valueLabel',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _simpleContainer(Widget child) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(6),
      ),
      child: child,
    );
  }

  Widget _emptyMessage(String message) {
    return _simpleContainer(
      Text(
        message,
        style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
      ),
    );
  }
}
