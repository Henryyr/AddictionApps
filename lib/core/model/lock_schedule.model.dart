import 'package:addictionapps/core/helper/time_format.helper.dart';

class LockSchedule {
  final int id;
  final int hour;
  final int minute;
  final int durationMinutes;

  const LockSchedule({
    required this.id,
    required this.hour,
    required this.minute,
    required this.durationMinutes,
  });

  String get formattedTime => formatHourMinute(hour, minute);

  DateTime nextTriggerTime([DateTime? now]) {
    final current = now ?? DateTime.now();
    var target = DateTime(current.year, current.month, current.day, hour, minute);
    if (!target.isAfter(current)) {
      target = target.add(const Duration(days: 1));
    }
    return target;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'hour': hour,
        'minute': minute,
        'durationMinutes': durationMinutes,
      };

  factory LockSchedule.fromJson(Map<String, dynamic> json) => LockSchedule(
        id: json['id'] as int,
        hour: json['hour'] as int,
        minute: json['minute'] as int,
        durationMinutes: json['durationMinutes'] as int,
      );
}
