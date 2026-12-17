import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Opens settings detail as a centered dialog on web/desktop,
/// and as a modal bottom sheet on narrow phones.
Future<T?> showSettingsSheet<T>(BuildContext context, {required Widget child}) {
  final size = MediaQuery.sizeOf(context);
  final useDialog = kIsWeb || size.width >= 720;

  if (useDialog) {
    return showDialog<T>(
      context: context,
      barrierDismissible: true,
      builder: (context) {
        return Dialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 28),
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 560,
              maxHeight: size.height * 0.88,
            ),
            child: Material(
              color: Theme.of(context).scaffoldBackgroundColor,
              child: child,
            ),
          ),
        );
      },
    );
  }

  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).scaffoldBackgroundColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) {
      final height = MediaQuery.sizeOf(context).height * 0.92;
      return SizedBox(height: height, child: child);
    },
  );
}
