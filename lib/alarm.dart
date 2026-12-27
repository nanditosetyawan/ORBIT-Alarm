class AlarmItem {
  const AlarmItem({
    required this.id,
    required this.hour,
    required this.minute,
    required this.label,
    required this.days,
    required this.enabled,
    this.snoozeMinutes = 5,
    this.sound = 'Default',
    this.soundUri,
  });

  final int id;
  final int hour;
  final int minute;
  final String label;

  /// DateTime.weekday values: Monday is 1, Sunday is 7. Empty means once.
  final Set<int> days;
  final bool enabled;
  final int snoozeMinutes;
  final String sound;
  final String? soundUri;

  String get timeLabel =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  String get repeatLabel => repeatLabelFor(isId: true);

  String repeatLabelFor({required bool isId}) {
    if (days.isEmpty) return isId ? 'Sekali' : 'Once';
    if (days.length == 7) return isId ? 'Setiap hari' : 'Every day';
    if (days.length == 5 && days.containsAll([1, 2, 3, 4, 5])) {
      return isId ? 'Senin sampai Jumat' : 'Mon to Fri';
    }
    if (days.length == 2 && days.containsAll([6, 7])) {
      return isId ? 'Akhir pekan' : 'Weekends';
    }
    const namesId = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
    const namesEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final names = isId ? namesId : namesEn;
    final sorted = days.toList()..sort();
    return sorted.map((day) => names[day - 1]).join(', ');
  }

  DateTime nextOccurrence(DateTime from) {
    for (var offset = 0; offset <= 8; offset++) {
      final candidate = DateTime(
        from.year,
        from.month,
        from.day + offset,
        hour,
        minute,
      );
      if (!candidate.isAfter(from)) continue;
      if (days.isEmpty || days.contains(candidate.weekday)) return candidate;
    }
    throw StateError('Tidak ada jadwal berikutnya untuk alarm $id');
  }

  AlarmItem copyWith({
    int? hour,
    int? minute,
    String? label,
    Set<int>? days,
    bool? enabled,
    int? snoozeMinutes,
    String? sound,
    String? soundUri,
    bool clearSoundUri = false,
  }) {
    return AlarmItem(
      id: id,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
      label: label ?? this.label,
      days: days ?? this.days,
      enabled: enabled ?? this.enabled,
      snoozeMinutes: snoozeMinutes ?? this.snoozeMinutes,
      sound: sound ?? this.sound,
      soundUri: clearSoundUri ? null : (soundUri ?? this.soundUri),
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'hour': hour,
    'minute': minute,
    'label': label,
    'days': days.toList()..sort(),
    'enabled': enabled,
    'snoozeMinutes': snoozeMinutes,
    'sound': sound,
    if (soundUri != null) 'soundUri': soundUri,
  };

  factory AlarmItem.fromJson(Map<String, dynamic> json) {
    return AlarmItem(
      id: json['id'] as int,
      hour: json['hour'] as int,
      minute: json['minute'] as int,
      label: json['label'] as String? ?? 'Alarm',
      days: ((json['days'] as List?) ?? const []).map((e) => e as int).toSet(),
      enabled: json['enabled'] as bool? ?? true,
      snoozeMinutes: json['snoozeMinutes'] as int? ?? 5,
      sound: json['sound'] as String? ?? 'Default',
      soundUri: json['soundUri'] as String?,
    );
  }
}
