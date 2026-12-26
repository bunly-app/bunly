// Print authored lessons for language review. No learner or database access.
import 'dart:convert';
import 'dart:io';

import 'package:bunly/features/practice/domain/tutor_units.dart';

void main() {
  final catalog =
      jsonDecode(File('assets/data/grammar.json').readAsStringSync()) as List;
  final lines = <String>[
    '# Phiếu rà soát ${tutorUnits.length} bài gia sư Bunly',
    '',
    'Bản thử trên Android. Chưa có xác nhận của người duyệt Nhật ngữ. Không dùng các câu dưới đây làm tập kiểm tra độc lập cho mô hình.',
    '',
    'Người duyệt kiểm tra dạng nối, nghĩa, độ tự nhiên, các cách trả lời tương đương và tranh. Với mỗi đề tự lập, bổ sung một câu hợp lệ khác đáp án và một câu sai ý nhưng đúng đuôi. Ghi kết quả ở tệp riêng kèm ID bài, số đề và ngày duyệt.',
    '',
    'Các dòng đầu của từng bài dùng để luyện. Ba dòng sau lần lượt dùng để thử ở tình huống mới. Xem gợi ý thì cần làm một đề khác để được ghi nhận.',
  ];
  for (final unit in tutorUnits) {
    final item = catalog.singleWhere((row) => row['id'] == unit.id);
    if (item['pattern'] != unit.pattern) throw StateError(unit.id);
    lines.addAll([
      '',
      '## ${unit.pattern} · ${unit.level} · ${unit.meaning}',
      '',
      '`${unit.id}`',
      '',
      '**${unit.stem}${unit.from} → ${unit.stem}${unit.to}** · ${unit.rule}',
      '',
      '${unit.sample} ${unit.translation}',
      '',
      'Cụm cần kiểm tra khi báo sai dạng nối · ${unit.errors.split('|').join(' / ')}',
      '',
      '| Đề | Cảnh | Yêu cầu | Một số cách trả lời được nhận |',
      '|---|---|---|---|',
      for (final (i, p) in unit.prompts.indexed)
        '| ${i + 1} | ${p.place} | ${p.question} | ${p.answers.join(' / ')} |',
    ]);
  }
  stdout.encoding = utf8;
  stdout.writeln(lines.join('\n'));
}
