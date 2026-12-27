import 'package:flutter_test/flutter_test.dart';
import 'package:orbit_alarm/alarm.dart';

void main() {
  group('AlarmItem', () {
    test('one-time alarm rolls to tomorrow after its time', () {
      const alarm = AlarmItem(
        id: 7,
        hour: 6,
        minute: 30,
        label: 'Bangun',
        days: {},
        enabled: true,
      );
      expect(
        alarm.nextOccurrence(DateTime(2026, 12, 27, 7)),
        DateTime(2026, 12, 28, 6, 30),
      );
    });

    test('weekday alarm skips the weekend', () {
      const alarm = AlarmItem(
        id: 8,
        hour: 6,
        minute: 30,
        label: 'Kuliah',
        days: {1, 2, 3, 4, 5},
        enabled: true,
      );
      // 2026-12-25 is a Friday, after the alarm time.
      expect(
        alarm.nextOccurrence(DateTime(2026, 12, 25, 7)),
        DateTime(2026, 12, 28, 6, 30),
      );
      expect(alarm.repeatLabel, 'Senin sampai Jumat');
    });

    test('mon-tue alarm only schedules Monday and Tuesday, never Wed-Sun', () {
      const alarm = AlarmItem(
        id: 11,
        hour: 7,
        minute: 0,
        label: 'Sen Sel',
        days: {1, 2},
        enabled: true,
        snoozeMinutes: 10,
      );
      // 2026-12-29 is Tuesday 07:05 -> next must be Monday 2027-01-04, not Wed.
      expect(
        alarm.nextOccurrence(DateTime(2026, 12, 29, 7, 5)),
        DateTime(2027, 1, 4, 7, 0),
      );
      // 2026-12-28 is Monday 06:00 -> next is Monday 2026-12-28 07:00.
      expect(
        alarm.nextOccurrence(DateTime(2026, 12, 28, 6, 0)),
        DateTime(2026, 12, 28, 7, 0),
      );
    });

    test('json round trip keeps every field including soundUri', () {
      const alarm = AlarmItem(
        id: 9,
        hour: 21,
        minute: 15,
        label: 'Baca',
        days: {2, 4},
        enabled: false,
        snoozeMinutes: 10,
        sound: 'Custom Chime',
        soundUri: 'content://media/external/audio/media/42',
      );
      final restored = AlarmItem.fromJson(alarm.toJson());
      expect(restored.id, alarm.id);
      expect(restored.timeLabel, '21:15');
      expect(restored.days, {2, 4});
      expect(restored.enabled, isFalse);
      expect(restored.snoozeMinutes, 10);
      expect(restored.sound, 'Custom Chime');
      expect(restored.soundUri, 'content://media/external/audio/media/42');
      expect(restored.repeatLabelFor(isId: false), 'Tue, Thu');
    });
  });
}
