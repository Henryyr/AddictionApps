import 'package:addictionapps/core/model/alert.enum.dart';
import 'package:addictionapps/core/model/alert.model.dart';
import 'package:addictionapps/core/service/bridge.service.dart';
import 'package:material_ui/material_ui.dart';

/// Business logic for the daily Phone Lock schedule module.
class PhoneLockFeature extends ChangeNotifier {
  TimeOfDay _selectedTime = const TimeOfDay(hour: 8, minute: 0);

  TimeOfDay get selectedTime => _selectedTime;

  /// Updates the currently selected daily lock start time.
  void setSelectedTime(TimeOfDay time) {
    _selectedTime = time;
    notifyListeners();
  }

  /// Parses [rawDuration] and returns a positive minute count, or `null`.
  int? parseValidDuration(String rawDuration) {
    final duration = int.tryParse(rawDuration) ?? 0;
    return duration > 0 ? duration : null;
  }

  /// Triggers an immediate lock for debug testing and returns its [AlertModel].
  Future<AlertModel> triggerDebugLock(String rawDuration) async {
    final mins = int.tryParse(rawDuration) ?? 10;
    await Bridge.lockPhoneNow(mins);
    return AlertModel.byType(AlertType.phoneLock)
        .copyWith(lockDurationMinutes: mins);
  }
}
