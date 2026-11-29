import 'package:flutter/material.dart';

enum AppToastType { info, success, warning, error }

void showAppToast(
  BuildContext context,
  String message, {
  AppToastType type = AppToastType.info,
}) {
  final overlay = Navigator.of(context, rootNavigator: true).overlay;
  if (overlay == null) return;

  final Color backgroundColor = switch (type) {
    AppToastType.success => Colors.green.shade700,
    AppToastType.error => Colors.red.shade700,
    AppToastType.warning => Colors.orange.shade800,
    AppToastType.info => Colors.blueGrey.shade700,
  };

  final IconData icon = switch (type) {
    AppToastType.success => Icons.check_circle,
    AppToastType.error => Icons.error,
    AppToastType.warning => Icons.warning_amber_rounded,
    AppToastType.info => Icons.info,
  };

  late OverlayEntry entry;
  var removed = false;

  void removeSafely() {
    if (removed) return;
    removed = true;
    entry.remove();
  }

  entry = OverlayEntry(
    builder: (ctx) => _ToastOverlay(
      message: message,
      backgroundColor: backgroundColor,
      icon: icon,
      onDismissed: removeSafely,
    ),
  );

  overlay.insert(entry);
}

class _ToastOverlay extends StatefulWidget {
  final String message;
  final Color backgroundColor;
  final IconData icon;
  final VoidCallback onDismissed;

  const _ToastOverlay({
    required this.message,
    required this.backgroundColor,
    required this.icon,
    required this.onDismissed,
  });

  @override
  State<_ToastOverlay> createState() => _ToastOverlayState();
}

class _ToastOverlayState extends State<_ToastOverlay> {
  double _opacity = 0.0;
  bool _dismissing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _opacity = 1.0);
    });
    Future.delayed(const Duration(seconds: 3), _dismiss);
  }

  void _dismiss() {
    if (_dismissing || !mounted) return;
    _dismissing = true;
    setState(() => _opacity = 0.0);
    Future.delayed(const Duration(milliseconds: 350), widget.onDismissed);
  }

  @override
  Widget build(BuildContext context) {
    final safeTop = MediaQuery.of(context).padding.top;
    return Positioned(
      top: safeTop + 12,
      left: 16,
      right: 16,
      child: Material(
        color: Colors.transparent,
        child: AnimatedOpacity(
          opacity: _opacity,
          duration: const Duration(milliseconds: 350),
          child: GestureDetector(
            onTap: _dismiss,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: widget.backgroundColor,
                borderRadius: BorderRadius.circular(12),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black26,
                    blurRadius: 10,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Icon(widget.icon, color: Colors.white, size: 22),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      widget.message,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const Icon(Icons.close, color: Colors.white70, size: 18),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
