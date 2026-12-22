import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../domain/sign_reading.dart';

Future<int?> pickSign(BuildContext context) => showModalBottomSheet<int>(
  context: context,
  useSafeArea: true,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (context) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Đọc biển ngoài phố',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 6),
          const Text('Chọn ảnh để thử nhận chữ ngay trên máy.'),
          OutlinedButton.icon(
            onPressed: () => Navigator.pop(context, -2),
            icon: const Icon(Icons.speed_outlined),
            label: const Text('Đo OCR trên 4 ảnh'),
          ),
          for (final (i, item) in streetSigns.indexed)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.asset(
                  item.asset,
                  width: 64,
                  height: 54,
                  cacheWidth: 180,
                  fit: BoxFit.cover,
                ),
              ),
              title: Text(item.title),
              subtitle: Text(item.goal),
              onTap: () => Navigator.pop(context, i),
            ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.museum_outlined),
            title: const Text('Biển mẫu ở bảo tàng'),
            onTap: () => Navigator.pop(context, -1),
          ),
          TextButton(
            onPressed: () async {
              final credits = await rootBundle.loadString(
                'assets/ocr/CREDITS.md',
              );
              if (!context.mounted) return;
              showDialog<void>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Nguồn ảnh'),
                  content: SingleChildScrollView(
                    child: SelectableText(credits),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Đóng'),
                    ),
                  ],
                ),
              );
            },
            child: const Text('Ảnh từ Wikimedia Commons · Giấy phép'),
          ),
        ],
      ),
    ),
  ),
);

class SignComparison extends StatelessWidget {
  const SignComparison(this.sign, this.draft, {super.key});
  final SignReading sign;
  final String draft;
  @override
  Widget build(BuildContext context) {
    final gap = signDistance(sign.reference, draft);
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      key: PageStorageKey('sign-${sign.title}-$gap'),
      title: Text(
        gap == 0 ? 'Khớp chữ trên biển' : 'So với biển · $gap lần sửa ký tự',
      ),
      childrenPadding: const EdgeInsets.only(bottom: 12),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          sign.reference,
          locale: const Locale('ja'),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        Text(sign.translation),
        const SizedBox(height: 6),
        Text(
          'Đối chiếu bản quét với toàn bộ câu mẫu, bỏ qua khoảng trắng.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}
