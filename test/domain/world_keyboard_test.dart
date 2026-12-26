import 'package:bunly/features/practice/domain/kana_input.dart';
import 'package:bunly/features/practice/domain/tutor.dart';
import 'package:bunly/features/world/domain/town_stop.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const samples = {
    TownStop.study: 'mainichi nihongo wo benkyou shimasu',
    TownStop.breakfast: 'asagohan wo tabemasu',
    TownStop.supper: 'yuushoku wo tabete kara nemasu',
    TownStop.sweets: 'yoru ha amai mono wo tabenai hou ga ii desu',
    TownStop.ramen: 'udon wo tabetai desu',
    TownStop.station: 'toukyou ni ikitai desu',
    TownStop.toma: 'shinkansen ni notta koto ga arimasu',
    TownStop.home: 'te wo aratte kara tabemasu',
    TownStop.shop: 'hon wo kaitai desu',
    TownStop.mio: 'kore ha ikura desu ka',
    TownStop.haru: 'udon wo tabete imasu',
    TownStop.ren: 'eiga wo miru tsumori desu',
    TownStop.library: 'pasokon wo tsukatte mo ii desu ka',
    TownStop.jun: 'kono hon wo yonde kudasai',
    TownStop.shrine: 'shashin wo totte ha ikemasen',
    TownStop.plaza: 'chotto yasumimashou',
    TownStop.festival: 'haru ni naru to sakura ga sakimasu',
  };
  for (final entry in samples.entries) {
    test('English keyboard supports ${entry.key.name}', () {
      final stop = entry.key;
      final kana = hiraganaCandidate(entry.value)!;
      expect(
        stop.unit.check(stop.stage, kana),
        TutorResult.correct,
        reason: kana,
      );
    });
  }
}
