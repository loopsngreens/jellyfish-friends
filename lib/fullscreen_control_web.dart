import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

import 'button_feedback.dart';

class FullscreenControl extends StatefulWidget {
  const FullscreenControl({super.key});

  @override
  State<FullscreenControl> createState() => _FullscreenControlState();
}

class _FullscreenControlState extends State<FullscreenControl> {
  bool _failed = false;
  late final _onFullscreenChange = ((web.Event _) {
    setState(() => _failed = false);
  }).toJS;

  @override
  void initState() {
    super.initState();
    web.document.addEventListener('fullscreenchange', _onFullscreenChange);
  }

  @override
  void dispose() {
    web.document.removeEventListener('fullscreenchange', _onFullscreenChange);
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_failed) setState(() => _failed = false);
    try {
      if (web.document.fullscreenElement != null) {
        await web.document.exitFullscreen().toDart;
      } else {
        await web.document.documentElement!.requestFullscreen().toDart;
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!web.document.has('fullscreenEnabled') ||
        !web.document.fullscreenEnabled) {
      return const SizedBox.shrink();
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ButtonFeedback(
          builder: (states) => TextButton(
            statesController: states,
            onPressed: _toggle,
            child: Text(
              web.document.fullscreenElement == null
                  ? 'На весь экран'
                  : 'Выйти из полноэкранного режима',
              textAlign: TextAlign.center,
            ),
          ),
        ),
        if (_failed)
          Semantics(
            liveRegion: true,
            child: const Text(
              'Браузер не переключил полноэкранный режим',
              textAlign: TextAlign.center,
            ),
          ),
      ],
    );
  }
}
