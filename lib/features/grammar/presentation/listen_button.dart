import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../domain/sample_audio.dart';

class ListenButton extends ConsumerStatefulWidget {
  const ListenButton(
    this.sentence, {
    super.key,
    this.expanded = false,
    this.foreground,
    this.autoPlay = false,
  });
  final String sentence;
  final bool expanded;
  final Color? foreground;
  final bool autoPlay;
  @override
  ConsumerState<ListenButton> createState() => _ListenButtonState();
}

class _ListenButtonState extends ConsumerState<ListenButton> {
  Object? active;
  late final player = ref.read(listenToSampleProvider);
  @override
  void initState() {
    super.initState();
    if (widget.autoPlay && ref.read(samplePackProvider)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            widget.autoPlay &&
            active == null &&
            ModalRoute.of(context)?.isCurrent == true &&
            WidgetsBinding.instance.lifecycleState ==
                AppLifecycleState.resumed) {
          unawaited(toggle());
        }
      });
    }
  }

  void stop() {
    final token = active;
    if (token != null) unawaited(player.stop(token));
    active = null;
  }

  @override
  void didUpdateWidget(ListenButton old) {
    super.didUpdateWidget(old);
    if (widget.sentence != old.sentence) stop();
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }

  Future<void> toggle() async {
    if (active != null) {
      setState(stop);
      return;
    }
    final token = Object();
    setState(() => active = token);
    final ok = await player.play(token, widget.sentence);
    if (!mounted || token != active) return;
    setState(() => active = null);
    if (ok == false && ModalRoute.of(context)?.isCurrent == true) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Chưa phát được câu mẫu.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(samplePackProvider) ||
        kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android ||
        !sampleAudio.containsKey(widget.sentence)) {
      return const SizedBox.shrink();
    }
    final label = active == null ? 'Nghe câu mẫu' : 'Dừng nghe';
    final icon = Icon(
      active == null ? Icons.volume_up_outlined : Icons.stop_circle_outlined,
    );
    return widget.expanded
        ? TextButton.icon(
            onPressed: toggle,
            style: widget.foreground == null
                ? null
                : TextButton.styleFrom(
                    foregroundColor: widget.foreground,
                    iconColor: widget.foreground,
                  ),
            icon: icon,
            label: Text(label),
          )
        : IconButton(tooltip: label, onPressed: toggle, icon: icon);
  }
}
