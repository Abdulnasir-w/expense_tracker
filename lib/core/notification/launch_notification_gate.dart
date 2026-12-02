import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/recurring/presentation/controllers/recurring_controller.dart';
import '../di/providers.dart';
import '../router/app_routes.dart';

class LaunchNotificationGate extends ConsumerStatefulWidget {
  const LaunchNotificationGate({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<LaunchNotificationGate> createState() =>
      _LaunchNotificationGateState();
}

class _LaunchNotificationGateState
    extends ConsumerState<LaunchNotificationGate> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final payload =
          ref.read(notificationServiceProvider).consumeLaunchPayload();
      if (payload == null) return;
      await ref.read(recurringProvider.notifier).processDueRules();
      if (mounted) context.push(AppRoutes.recurring);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
