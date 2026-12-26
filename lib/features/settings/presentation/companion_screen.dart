import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../domain/companion.dart';
import 'frog.dart';

void editCompanion(BuildContext context) {
  Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => const CompanionScreen()));
}

/// The name chip and the character open the same editor.
class FujiBanner extends ConsumerWidget {
  const FujiBanner({super.key, this.preview, this.height = 148});
  final Headwear? preview;
  final double height;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pet = ref.watch(companionProvider).asData?.value ?? const Companion();
    final editable =
        preview == null && ref.watch(customizeCompanionProvider) != null;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxChipWidth = math.max(
            48.0,
            (constraints.maxWidth - height * .91) / 2 - 14,
          );
          return Stack(
            alignment: Alignment.bottomCenter,
            children: [
              Positioned.fill(
                child: Image.asset(
                  'assets/images/fuji_trail.png',
                  fit: BoxFit.cover,
                  cacheWidth: 1280,
                  excludeFromSemantics: true,
                ),
              ),
              Positioned(
                bottom: height * .07,
                child: Container(
                  width: height * .47,
                  height: height * .06,
                  decoration: const BoxDecoration(
                    color: Color(0x403b321b),
                    shape: BoxShape.rectangle,
                    borderRadius: BorderRadius.all(Radius.elliptical(50, 8)),
                  ),
                ),
              ),
              Frog(preview ?? pet.hat, size: height * .91),
              if (editable) ...[
                Positioned(
                  right: 10,
                  bottom: 10,
                  child: Container(
                    constraints: BoxConstraints(maxWidth: maxChipWidth),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xfffffbee),
                      borderRadius: BorderRadius.circular(28),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            pet.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xff22412a),
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                        const Icon(
                          Icons.edit_rounded,
                          size: 15,
                          color: Color(0xff22412a),
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned.fill(
                  child: Semantics(
                    label: 'Tùy chỉnh bạn đồng hành ${pet.name}',
                    button: true,
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        key: const ValueKey('edit-companion'),
                        onTap: () => editCompanion(context),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class CompanionScreen extends ConsumerWidget {
  const CompanionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Bạn đồng hành')),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ref
              .watch(companionProvider)
              .when(
                data: (pet) => _Editor(pet),
                loading: () => const CircularProgressIndicator(),
                error: (_, _) => Center(
                  child: TextButton(
                    onPressed: () => ref.invalidate(companionProvider),
                    child: const Text('Chưa tải được bạn đồng hành. Thử lại'),
                  ),
                ),
              ),
        ),
      ),
    ),
  );
}

class _Editor extends ConsumerStatefulWidget {
  const _Editor(this.pet);
  final Companion pet;
  @override
  ConsumerState<_Editor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<_Editor> {
  late final name = TextEditingController(text: widget.pet.name);
  late Headwear selected = widget.pet.hat;
  bool saving = false;
  String? error;

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> save() async {
    final useCase = ref.read(customizeCompanionProvider);
    if (saving || useCase == null) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => saving = true);
    try {
      await useCase.save(name.text, selected);
      if (!mounted) return;
      ref.invalidate(companionProvider);
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        saving = false;
        error = e is FormatException
            ? e.message
            : 'Chưa lưu được. Hãy thử lại.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return PopScope(
      canPop: !saving,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 22),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: FujiBanner(preview: selected, height: 188),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: name,
            maxLength: Companion.maxNameLength,
            enabled: !saving,
            key: const ValueKey('companion-name'),
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              labelText: 'Tên của ếch',
              errorText: error,
              prefixIcon: const Icon(Icons.edit_rounded),
            ),
            onSubmitted: (_) => save(),
            onChanged: (_) {
              if (error != null) setState(() => error = null);
            },
          ),
          const SizedBox(height: 16),
          Text('Phụ kiện', style: theme.textTheme.titleLarge),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns =
                  constraints.maxWidth < 315 ||
                      MediaQuery.textScalerOf(context).scale(13) > 18
                  ? 2
                  : 3;
              final width =
                  ((constraints.maxWidth - (columns - 1) * 10) / columns)
                      .floorToDouble();
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final hat in Headwear.values)
                    Semantics(
                      selected: selected == hat,
                      button: true,
                      child: Material(
                        color: selected == hat
                            ? colors.secondaryContainer
                            : colors.surfaceContainerLowest,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                          side: BorderSide(
                            color: selected == hat
                                ? colors.primary
                                : colors.outlineVariant,
                            width: selected == hat ? 2 : 1,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: saving
                              ? null
                              : () => setState(() => selected = hat),
                          child: SizedBox(
                            width: width,
                            child: Stack(
                              children: [
                                Center(
                                  child: Column(
                                    children: [
                                      const SizedBox(height: 6),
                                      Frog(hat, size: 76),
                                      Padding(
                                        padding: const EdgeInsets.fromLTRB(
                                          4,
                                          0,
                                          4,
                                          10,
                                        ),
                                        child: Text(
                                          hat.label,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          textAlign: TextAlign.center,
                                          style: theme.textTheme.labelMedium
                                              ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (selected == hat)
                                  Positioned(
                                    top: 7,
                                    right: 7,
                                    child: Icon(
                                      Icons.check_circle,
                                      color: colors.primary,
                                      size: 18,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: saving ? null : save,
            child: Text(saving ? 'Đang lưu…' : 'Lưu thay đổi'),
          ),
        ],
      ),
    );
  }
}
