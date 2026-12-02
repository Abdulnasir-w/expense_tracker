import 'package:shared_preferences/shared_preferences.dart';

class NotificationSettings {
  const NotificationSettings({
    this.enabled = true, // bill reminders
    this.hour = 9,
    this.minute = 0,
    this.reminderDaysBefore = 1, // 0 = only on the due day
    this.budgetAlerts = true,
    this.dailyReminder = false,
    this.dailyHour = 21,
    this.dailyMinute = 0,
    this.weeklyReview = false,
    this.backupReminder = true,
    this.lowBalanceAlerts = true,
    this.goalMilestones = true,
  });

  final bool enabled;
  final int hour;
  final int minute;
  final int reminderDaysBefore;
  final bool budgetAlerts;
  final bool dailyReminder;
  final int dailyHour;
  final int dailyMinute;
  final bool weeklyReview;
  final bool backupReminder;
  final bool lowBalanceAlerts;
  final bool goalMilestones;

  NotificationSettings copyWith({
    bool? enabled,
    int? hour,
    int? minute,
    int? reminderDaysBefore,
    bool? budgetAlerts,
    bool? dailyReminder,
    int? dailyHour,
    int? dailyMinute,
    bool? weeklyReview,
    bool? backupReminder,
    bool? lowBalanceAlerts,
    bool? goalMilestones,
  }) =>
      NotificationSettings(
        enabled: enabled ?? this.enabled,
        hour: hour ?? this.hour,
        minute: minute ?? this.minute,
        reminderDaysBefore: reminderDaysBefore ?? this.reminderDaysBefore,
        budgetAlerts: budgetAlerts ?? this.budgetAlerts,
        dailyReminder: dailyReminder ?? this.dailyReminder,
        dailyHour: dailyHour ?? this.dailyHour,
        dailyMinute: dailyMinute ?? this.dailyMinute,
        weeklyReview: weeklyReview ?? this.weeklyReview,
        backupReminder: backupReminder ?? this.backupReminder,
        lowBalanceAlerts: lowBalanceAlerts ?? this.lowBalanceAlerts,
        goalMilestones: goalMilestones ?? this.goalMilestones,
      );
}

class NotificationSettingsStore {
  NotificationSettingsStore(this._prefs);
  final SharedPreferences _prefs;

  static Future<NotificationSettingsStore> open() async =>
      NotificationSettingsStore(await SharedPreferences.getInstance());

  static const _kEnabled = 'notif_enabled';
  static const _kHour = 'notif_hour';
  static const _kMinute = 'notif_minute';
  static const _kBefore = 'notif_before_days';
  static const _kBudget = 'notif_budget_alerts';
  static const _kDaily = 'notif_daily';
  static const _kDailyHour = 'notif_daily_hour';
  static const _kDailyMinute = 'notif_daily_minute';
  static const _kWeekly = 'notif_weekly';
  static const _kBackup = 'notif_backup';
  static const _kLowBalance = 'notif_low_balance';
  static const _kGoals = 'notif_goals';

  NotificationSettings read() => NotificationSettings(
        enabled: _prefs.getBool(_kEnabled) ?? true,
        hour: _prefs.getInt(_kHour) ?? 9,
        minute: _prefs.getInt(_kMinute) ?? 0,
        reminderDaysBefore: _prefs.getInt(_kBefore) ?? 1,
        budgetAlerts: _prefs.getBool(_kBudget) ?? true,
        dailyReminder: _prefs.getBool(_kDaily) ?? false,
        dailyHour: _prefs.getInt(_kDailyHour) ?? 21,
        dailyMinute: _prefs.getInt(_kDailyMinute) ?? 0,
        weeklyReview: _prefs.getBool(_kWeekly) ?? false,
        backupReminder: _prefs.getBool(_kBackup) ?? true,
        lowBalanceAlerts: _prefs.getBool(_kLowBalance) ?? true,
        goalMilestones: _prefs.getBool(_kGoals) ?? true,
      );

  Future<void> write(NotificationSettings s) async {
    await _prefs.setBool(_kEnabled, s.enabled);
    await _prefs.setInt(_kHour, s.hour);
    await _prefs.setInt(_kMinute, s.minute);
    await _prefs.setInt(_kBefore, s.reminderDaysBefore);
    await _prefs.setBool(_kBudget, s.budgetAlerts);
    await _prefs.setBool(_kDaily, s.dailyReminder);
    await _prefs.setInt(_kDailyHour, s.dailyHour);
    await _prefs.setInt(_kDailyMinute, s.dailyMinute);
    await _prefs.setBool(_kWeekly, s.weeklyReview);
    await _prefs.setBool(_kBackup, s.backupReminder);
    await _prefs.setBool(_kLowBalance, s.lowBalanceAlerts);
    await _prefs.setBool(_kGoals, s.goalMilestones);
  }
}
