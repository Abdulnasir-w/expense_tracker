import 'package:expense_tracker/features/profile/presentation/widgets/profile_form_widget.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

String _greeting() {
  final h = DateTime.now().hour;
  if (h < 5) return 'Good night';
  if (h < 12) return 'Good morning';
  if (h < 17) return 'Good afternoon';
  if (h < 21) return 'Good evening';
  return 'Good night';
}

class HomeHeader extends StatelessWidget {
  const HomeHeader({
    super.key,
    required this.fullName,
    required this.displayName,
    required this.avatarPath,
    required this.onProfile,
  });

  final String fullName;
  final String displayName;
  final String? avatarPath;
  final VoidCallback onProfile;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final top = MediaQuery.paddingOf(context).top;
    final dark = cs.brightness == Brightness.dark;
    final first = displayName.trim().split(' ').first;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, top + 14, 16, 0),
      child: Row(
        children: [
          GestureDetector(
            onTap: onProfile,
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                    color: cs.primary.withValues(alpha: 0.45), width: 2),
              ),
              child: ProfileAvatar(
                name: fullName,
                path: avatarPath,
                radius: 22,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _greeting(),
                  style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                ),
                Text(
                  first,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tt.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: dark ? cs.surfaceContainer : cs.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: cs.outlineVariant),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.calendar_month_rounded, size: 16, color: cs.primary),
                const SizedBox(width: 6),
                Text(
                  DateFormat('MMM yyyy').format(DateTime.now()),
                  style: tt.labelMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
