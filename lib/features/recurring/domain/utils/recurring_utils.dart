import '../entities/recurring_rule_entity.dart';

DateTime advanceDueDate(
    DateTime date, RecurringFrequency frequency, int interval) {
  switch (frequency) {
    case RecurringFrequency.daily:
      return date.add(Duration(days: interval));
    case RecurringFrequency.weekly:
      return date.add(Duration(days: 7 * interval));
    case RecurringFrequency.monthly:
      return _addMonths(date, interval);
    case RecurringFrequency.yearly:
      return _addMonths(date, 12 * interval);
  }
}

DateTime _addMonths(DateTime d, int months) {
  final total = d.month - 1 + months;
  final year = d.year + total ~/ 12;
  final month = total % 12 + 1;
  final lastDay = DateTime(year, month + 1, 0).day;
  return DateTime(
      year, month, d.day > lastDay ? lastDay : d.day, d.hour, d.minute);
}
