/// A savings goal. Progress comes from either:
///  - a linked account's balance ([accountId] set), or
///  - money you add by hand ([savedMinor]).
class Goal {
  const Goal({
    required this.id,
    required this.name,
    required this.targetMinor,
    required this.colorValue,
    required this.createdAt,
    this.savedMinor = 0,
    this.accountId,
    this.deadline,
  });

  final String id;
  final String name;
  final int targetMinor;
  final int savedMinor;
  final String? accountId;
  final DateTime? deadline;
  final int colorValue;
  final DateTime createdAt;

  bool get isLinked => accountId != null;

  Goal copyWith({
    String? name,
    int? targetMinor,
    int? savedMinor,
    String? accountId,
    bool clearAccount = false,
    DateTime? deadline,
    bool clearDeadline = false,
    int? colorValue,
  }) =>
      Goal(
        id: id,
        name: name ?? this.name,
        targetMinor: targetMinor ?? this.targetMinor,
        savedMinor: savedMinor ?? this.savedMinor,
        accountId: clearAccount ? null : (accountId ?? this.accountId),
        deadline: clearDeadline ? null : (deadline ?? this.deadline),
        colorValue: colorValue ?? this.colorValue,
        createdAt: createdAt,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'targetMinor': targetMinor,
        'savedMinor': savedMinor,
        'accountId': accountId,
        'deadline': deadline?.toIso8601String(),
        'colorValue': colorValue,
        'createdAt': createdAt.toIso8601String(),
      };

  factory Goal.fromMap(Map<String, dynamic> m) => Goal(
        id: m['id'] as String,
        name: (m['name'] as String?) ?? 'Goal',
        targetMinor: (m['targetMinor'] as int?) ?? 0,
        savedMinor: (m['savedMinor'] as int?) ?? 0,
        accountId: m['accountId'] as String?,
        deadline: m['deadline'] != null
            ? DateTime.tryParse(m['deadline'] as String)
            : null,
        colorValue: (m['colorValue'] as int?) ?? 0xFF2F6BEA,
        createdAt: DateTime.tryParse((m['createdAt'] as String?) ?? '') ??
            DateTime.now(),
      );
}
