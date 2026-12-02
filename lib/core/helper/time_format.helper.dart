import 'package:material_ui/material_ui.dart';

/// Formats a two-digit zero-padded time string (`HH:mm`) from [hour] and [minute].
String formatHourMinute(int hour, int minute) {
  final hh = hour.toString().padLeft(2, '0');
  final mm = minute.toString().padLeft(2, '0');
  return '$hh:$mm';
}

/// Formats a [TimeOfDay] into `HH:mm`.
String formatTimeOfDay(TimeOfDay time) =>
    formatHourMinute(time.hour, time.minute);

/// Formats a [DateTime] into `HH:mm`.
String formatDateTime(DateTime dateTime) =>
    formatHourMinute(dateTime.hour, dateTime.minute);

/// Formats a countdown duration in [totalSeconds] into `mm:ss`.
String formatCountdownSeconds(int totalSeconds) {
  final m = (totalSeconds ~/ 60).toString().padLeft(2, '0');
  final s = (totalSeconds % 60).toString().padLeft(2, '0');
  return '$m:$s';
}
