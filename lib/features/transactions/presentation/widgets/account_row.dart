import 'package:expense_tracker/core/theme/app_category_icons.dart';
import 'package:expense_tracker/features/transactions/presentation/widgets/choice.dart';
import 'package:flutter/material.dart';

class AccountRow extends StatelessWidget {
  const AccountRow({super.key, 
    required this.accounts,
    required this.selectedId,
    required this.onSelect,
  });

  final List accounts;
  final String? selectedId;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (accounts.isEmpty) {
      return Text('No other accounts available',
          style: TextStyle(color: cs.onSurfaceVariant));
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final a in accounts)
          Choice(
            label: a.name as String,
            icon: AppCategoryIcons.getIcon(a.iconKey as String),
            color: Color(a.colorValue as int),
            selected: selectedId == a.id,
            onTap: () => onSelect(a.id as String),
          ),
      ],
    );
  }
}