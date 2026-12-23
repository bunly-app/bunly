import 'town_stop.dart';

abstract interface class JournalStore {
  Future<TownJournal> read();
  Future<T> record<T>(TownStop stop, Future<T> Function() applyLesson);
}

enum TownTrail {
  outing('Chuyến tàu đầu tiên', 'Vé tàu mùa xuân', [
    TownStop.ramen,
    TownStop.station,
    TownStop.toma,
  ]),
  picnic('Bữa trưa cùng bạn', 'Khăn gói cơm', [
    TownStop.home,
    TownStop.shop,
    TownStop.mio,
    TownStop.haru,
  ]),
  walk('Dạo phố cuối tuần', 'Thẻ thư viện', [
    TownStop.ren,
    TownStop.library,
    TownStop.jun,
    TownStop.shrine,
    TownStop.plaza,
  ]);

  const TownTrail(this.title, this.souvenir, this.steps);
  final String title, souvenir;
  final List<TownStop> steps;
}

class TownJournal {
  const TownJournal([this.days = const {}]);
  final Map<TownStop, Set<String>> days;

  bool met(TownStop stop) => days.keys.any((s) => s.host == stop.host);
  int count(TownTrail trail) => trail.steps.where(met).length;
  TownStop? next(TownTrail trail) =>
      trail.steps.where((s) => !met(s)).firstOrNull;
  int get contacts => days.keys.map((s) => s.host).toSet().length;
  String bond(TownStop stop) {
    final dates = {
      for (final entry in days.entries)
        if (entry.key.host == stop.host) ...entry.value,
    };
    return switch (dates.length) {
      0 => 'Chưa gặp',
      1 => 'Đã gặp',
      2 => 'Quen mặt',
      _ => 'Bạn thân',
    };
  }
}
