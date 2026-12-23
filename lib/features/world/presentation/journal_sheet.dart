import 'package:flutter/material.dart';
import '../domain/town_journal.dart';

class JournalSheet extends StatelessWidget {
  const JournalSheet({super.key, required this.journal});
  final TownJournal journal;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: FractionallySizedBox(
        heightFactor: .78,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
          children: [
            Text('Sổ phố Harumachi', style: theme.textTheme.headlineSmall),
            const SizedBox(height: 6),
            Text(
              'Đã trò chuyện với ${journal.contacts}/12 cư dân. Trả lời đúng vào những ngày khác nhau để trở nên thân thiết.',
            ),
            for (final trail in TownTrail.values) ...[
              const SizedBox(height: 20),
              Text(
                '${trail.title}   ${journal.count(trail)}/${trail.steps.length}',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: journal.count(trail) / trail.steps.length,
                borderRadius: BorderRadius.circular(6),
              ),
              if (journal.next(trail) case final next?)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Gặp ${next.host} · ${next.title}'),
                  subtitle: Text('${next.action} với ${next.unit.pattern}'),
                  trailing: const Icon(Icons.near_me_outlined),
                  onTap: () => Navigator.pop(context, next),
                )
              else
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(switch (trail) {
                    TownTrail.outing => Icons.train_outlined,
                    TownTrail.picnic => Icons.bento_outlined,
                    TownTrail.walk => Icons.local_library_outlined,
                  }),
                  title: Text('Kỷ niệm · ${trail.souvenir}'),
                ),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text('Xem các cuộc gặp'),
                children: [
                  for (final stop in trail.steps)
                    ListTile(
                      leading: Icon(
                        journal.met(stop)
                            ? Icons.check_circle
                            : Icons.circle_outlined,
                      ),
                      title: Text('${stop.host} · ${journal.bond(stop)}'),
                      subtitle: Text('${stop.title} · ${stop.action}'),
                      onTap: () => Navigator.pop(context, stop),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
