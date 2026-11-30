import 'package:flutter/material.dart';

import '../../services/notification_service.dart';

class NotificationScreen extends StatefulWidget {
  final ValueChanged<Map<String, dynamic>>? onOpenNotification;

  const NotificationScreen({super.key, this.onOpenNotification});

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  bool _loading = true;
  bool _markingAll = false;
  String? _error;

  List<Map<String, dynamic>> _notifications = [];
  int _unreadCount = 0;

  String _filter = 'All';

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final result = await NotificationService.getNotifications();

      if (!mounted) return;

      final items = List<Map<String, dynamic>>.from(
        result['notifications'] as List,
      );

      setState(() {
        _notifications = items;
        _unreadCount = result['unread_count'] as int? ?? 0;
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

  Future<void> _markAllAsRead() async {
    if (_unreadCount == 0 || _markingAll) return;

    setState(() => _markingAll = true);

    try {
      await NotificationService.markAllAsRead();

      if (!mounted) return;

      setState(() {
        final now = DateTime.now().toIso8601String();

        for (final notification in _notifications) {
          notification['read_at'] ??= now;
        }

        _unreadCount = 0;
      });
    } catch (e) {
      if (!mounted) return;
      _showMessage(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) {
        setState(() => _markingAll = false);
      }
    }
  }

  Future<void> _openNotification(Map<String, dynamic> notification) async {
    final id = notification['id']?.toString();
    final wasUnread = notification['read_at'] == null;

    if (wasUnread && id != null) {
      try {
        await NotificationService.markAsRead(id);

        if (!mounted) return;

        setState(() {
          notification['read_at'] = DateTime.now().toIso8601String();

          if (_unreadCount > 0) {
            _unreadCount--;
          }
        });
      } catch (e) {
        if (!mounted) return;
        _showMessage(e.toString().replaceFirst('Exception: ', ''));
        return;
      }
    }

    widget.onOpenNotification?.call(notification);
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString())?.toLocal();
  }

  String _formatTime(dynamic value) {
    final date = _parseDate(value);
    if (date == null) return '';

    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inMinutes < 1 && !difference.isNegative) {
      return 'Just now';
    }

    if (difference.inHours < 1 && !difference.isNegative) {
      return '${difference.inMinutes} min ago';
    }

    if (difference.inDays < 1 && !difference.isNegative) {
      return '${difference.inHours} hr ago';
    }

    return TimeOfDay.fromDateTime(date).format(context);
  }

  String _dateGroup(dynamic value) {
    final date = _parseDate(value);
    if (date == null) return 'Earlier';

    final now = DateTime.now();

    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final notificationDate = DateTime(date.year, date.month, date.day);

    if (notificationDate == today) return 'Today';
    if (notificationDate == yesterday) return 'Yesterday';

    return 'Earlier';
  }

  IconData _notificationIcon(Map<String, dynamic> data) {
    switch (data['event']?.toString()) {
      case 'complaint_submitted':
        return Icons.assignment_add;
      case 'assigned':
      case 'reassigned':
      case 'acknowledged':
        return Icons.assignment_ind_outlined;
      case 'work_started':
        return Icons.handyman_outlined;
      case 'progress_updated':
        return Icons.trending_up_rounded;
      case 'inspection_recorded':
        return Icons.fact_check_outlined;
      case 'completion_submitted':
        return Icons.task_alt_outlined;
      case 'verification_approved':
        return Icons.verified_outlined;
      case 'verification_rejected':
        return Icons.cancel_outlined;
      case 'request_closed':
        return Icons.check_circle_outline;
      case 'assignment_released':
        return Icons.person_remove_outlined;
      default:
        return Icons.notifications_active_outlined;
    }
  }

  Color _notificationColor(Map<String, dynamic> data) {
    switch (data['event']?.toString()) {
      case 'verification_approved':
      case 'request_closed':
        return Colors.green;
      case 'verification_rejected':
        return Colors.red;
      case 'assigned':
      case 'reassigned':
      case 'acknowledged':
        return Colors.blue;
      case 'work_started':
      case 'progress_updated':
      case 'inspection_recorded':
        return Colors.orange;
      default:
        return Theme.of(context).colorScheme.primary;
    }
  }

  List<Map<String, dynamic>> get _filteredNotifications {
    return _notifications.where((notification) {
      final data = notification['data'] is Map
          ? Map<String, dynamic>.from(notification['data'])
          : <String, dynamic>{};

      switch (_filter) {
        case 'Unread':
          return notification['read_at'] == null;
        case 'Maintenance':
          return data['type']?.toString() == 'maintenance' ||
              data['maintenance_request_id'] != null;
        default:
          return true;
      }
    }).toList();
  }

  Widget _buildFilter() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _filterChip('All', _notifications.length),
          const SizedBox(width: 8),
          _filterChip('Unread', _unreadCount),
          const SizedBox(width: 8),
          _filterChip('Maintenance', null),
        ],
      ),
    );
  }

  Widget _filterChip(String value, int? count) {
    final selected = _filter == value;

    return ChoiceChip(
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(value),
          if (count != null) ...[
            const SizedBox(width: 6),
            Text(
              '$count',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: selected
                    ? Theme.of(context).colorScheme.onPrimary
                    : Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
      selected: selected,
      onSelected: (_) => setState(() => _filter = value),
      showCheckmark: false,
      selectedColor: Theme.of(context).colorScheme.primary,
      labelStyle: TextStyle(
        color: selected
            ? Theme.of(context).colorScheme.onPrimary
            : Theme.of(context).colorScheme.onSurface,
        fontWeight: FontWeight.w600,
        fontSize: 12,
      ),
      side: BorderSide(
        color: selected ? Colors.transparent : Theme.of(context).dividerColor,
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Your updates',
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _unreadCount == 0
                          ? 'You are all caught up.'
                          : '$_unreadCount unread notifications',
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (_unreadCount > 0)
                TextButton(
                  onPressed: _markingAll ? null : _markAllAsRead,
                  child: _markingAll
                      ? const SizedBox(
                          width: 17,
                          height: 17,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Mark all read'),
                ),
            ],
          ),
          const SizedBox(height: 18),
          _buildFilter(),
        ],
      ),
    );
  }

  Widget _buildNotificationCard(Map<String, dynamic> notification) {
    final data = notification['data'] is Map
        ? Map<String, dynamic>.from(notification['data'])
        : <String, dynamic>{};

    final unread = notification['read_at'] == null;

    final title = data['title']?.toString() ?? 'Hospital Operations';
    final body = data['body']?.toString() ?? 'You have a new notification.';

    final reference = data['maintenance_reference']?.toString();
    final color = _notificationColor(data);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      child: Material(
        color: unread
            ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.07)
            : Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(13),
        child: InkWell(
          borderRadius: BorderRadius.circular(13),
          onTap: () => _openNotification(notification),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: unread
                    ? Theme.of(context).colorScheme.primary
                          .withValues(alpha: 0.20)
                    : Theme.of(context).dividerColor,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 45,
                  height: 45,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(_notificationIcon(data), color: color, size: 23),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: unread
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                          if (unread) ...[
                            const SizedBox(width: 8),
                            Container(
                              width: 8,
                              height: 8,
                              margin: const EdgeInsets.only(top: 4),
                              decoration: BoxDecoration(
                                color: Theme.of(context).colorScheme.primary,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        body,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.45,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      if (reference != null) ...[
                        const SizedBox(height: 7),
                        Text(
                          reference,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Text(
                        _formatTime(notification['created_at']),
                        style: TextStyle(
                          fontSize: 10,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    final isUnreadFilter = _filter == 'Unread';

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary
                    .withValues(alpha: 0.09),
                shape: BoxShape.circle,
              ),
              child: Icon(
                isUnreadFilter
                    ? Icons.done_all_rounded
                    : Icons.notifications_none_rounded,
                size: 39,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              isUnreadFilter ? 'You are all caught up' : 'No notifications yet',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 7),
            Text(
              isUnreadFilter
                  ? 'There are no unread notifications.'
                  : 'Hospital updates and maintenance alerts will appear here.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                height: 1.5,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGroupedNotifications() {
    final filtered = _filteredNotifications;

    if (filtered.isEmpty) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: _buildEmptyState(),
      );
    }

    final groups = <String, List<Map<String, dynamic>>>{
      'Today': [],
      'Yesterday': [],
      'Earlier': [],
    };

    for (final notification in filtered) {
      groups[_dateGroup(notification['created_at'])]!.add(notification);
    }

    return SliverList(
      delegate: SliverChildListDelegate([
        for (final group in groups.entries)
          if (group.value.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(19, 17, 19, 7),
              child: Text(
                group.key.toUpperCase(),
                style: TextStyle(
                  fontSize: 10,
                  letterSpacing: 1.1,
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            for (final notification in group.value)
              _buildNotificationCard(notification),
          ],
        const SizedBox(height: 20),
      ]),
    );
  }

  Widget _buildBody() {
    if (_loading && _notifications.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null && _notifications.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(height: 130),
          const Icon(Icons.cloud_off_outlined, size: 48),
          const SizedBox(height: 14),
          Center(child: Text(_error!)),
          Center(
            child: TextButton(
              onPressed: _loadNotifications,
              child: const Text('Try again'),
            ),
          ),
        ],
      );
    }

    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(child: _buildHeader()),
        if (_error != null)
          SliverToBoxAdapter(
            child: ListTile(
              leading: const Icon(Icons.cloud_off_outlined),
              title: Text(_error!),
              trailing: IconButton(
                onPressed: _loadNotifications,
                icon: const Icon(Icons.refresh),
              ),
            ),
          ),
        if (_notifications.isEmpty)
          SliverFillRemaining(hasScrollBody: false, child: _buildEmptyState())
        else
          _buildGroupedNotifications(),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _loadNotifications,
        child: _buildBody(),
      ),
    );
  }
}
