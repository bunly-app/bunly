import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

enum SceneState { loading, ready, unavailable }

class WorldScene extends StatefulWidget {
  const WorldScene({
    super.key,
    required this.onState,
    required this.onTap,
    required this.guest,
    required this.festival,
    required this.onLocation,
    required this.startPlace,
    required this.onClock,
    required this.offset,
    required this.route,
    required this.talking,
    required this.served,
  });
  final ValueChanged<SceneState> onState;
  final ValueChanged<bool> onTap;
  final bool guest, festival;
  final String startPlace;
  final int offset;
  final (int, String)? route;
  final void Function(int, int) onClock;
  final ValueChanged<String> onLocation;
  final bool talking, served;

  @override
  State<WorldScene> createState() => _WorldSceneState();
}

class _WorldSceneState extends State<WorldScene> {
  late final initial = {'place': widget.startPlace, 'offset': widget.offset};
  MethodChannel? channel;
  bool ready = false, failed = false, reduced = false;
  Timer? timeout;

  @override
  void initState() {
    super.initState();
    timeout = Timer(const Duration(seconds: 10), fail);
  }

  void fail() {
    if (!mounted || failed) return;
    failed = true;
    timeout?.cancel();
    widget.onState(SceneState.unavailable);
  }

  Future<void> send(String name) async {
    if (!ready || failed) return;
    try {
      await channel?.invokeMethod<void>(name);
    } on PlatformException {
      fail();
    } on MissingPluginException {
      fail();
    }
  }

  Future<void> connect(int id) async {
    if (!mounted || failed) return;
    final pipe = MethodChannel('bunly/world/$id');
    channel = pipe;
    pipe.setMethodCallHandler((call) async {
      if (!mounted || failed) return;
      switch (call.method) {
        case 'ready':
          ready = true;
          timeout?.cancel();
          widget.onState(SceneState.ready);
          if (reduced) await send('reduce');
          if (widget.talking) {
            await send(widget.guest ? 'focusGuest' : 'focusNpc');
          }
          if (widget.festival) await send('festival');
          if (widget.served) await send('reaction');
        case 'clock':
          final pair = call.arguments;
          if (ready &&
              pair is List &&
              pair.length == 2 &&
              pair[0] is int &&
              pair[1] is int) {
            widget.onClock(pair[0] as int, pair[1] as int);
          }
        case 'location':
          if (ready && !widget.talking && call.arguments is String) {
            widget.onLocation(call.arguments as String);
          }
        case 'interactionRequested':
        case 'guestRequested':
          if (ready && !widget.talking) {
            widget.onTap(call.method == 'guestRequested');
          }
        case 'rendererLost':
          fail();
      }
    });
    try {
      if (await pipe.invokeMethod<bool>('start') != true) fail();
    } on PlatformException {
      fail();
    } on MissingPluginException {
      fail();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final value = MediaQuery.disableAnimationsOf(context);
    if (value != reduced) {
      reduced = value;
      unawaited(send(value ? 'reduce' : 'normal'));
    }
  }

  @override
  void didUpdateWidget(WorldScene old) {
    super.didUpdateWidget(old);
    if (old.talking != widget.talking) {
      unawaited(
        send(
          widget.talking
              ? (widget.guest ? 'focusGuest' : 'focusNpc')
              : 'resumeWalk',
        ),
      );
    }
    if (old.route != widget.route && widget.route != null) {
      unawaited(send('go:${widget.route!.$2}'));
    }
    if (!old.festival && widget.festival) unawaited(send('festival'));
    if (!old.served && widget.served) unawaited(send('reaction'));
  }

  @override
  void dispose() {
    timeout?.cancel();
    channel?.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AndroidView(
    viewType: 'bunly/world',
    creationParams: initial,
    creationParamsCodec: const StandardMessageCodec(),
    onPlatformViewCreated: connect,
    gestureRecognizers: {
      Factory<EagerGestureRecognizer>(EagerGestureRecognizer.new),
    },
  );
}
