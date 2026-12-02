import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../features/recurring/presentation/controllers/recurring_controller.dart';
import '../di/providers.dart';
import '../router/app_router.dart'; // adjust to the file that holds appRouterProvider
import '../router/app_routes.dart';

final notificationTapHandlerProvider = Provider<void>((ref) {
  final service = ref.read(notificationServiceProvider);
  final sub = service.onTap.listen((_) async {
    await ref.read(recurringProvider.notifier).processDueRules();
    ref.read(appRouterProvider).push(AppRoutes.recurring);
  });
  ref.onDispose(sub.cancel);
});
