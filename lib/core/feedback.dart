import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'network/api_exception.dart';
import 'theme.dart';
import 'ui.dart';

/// The one snackbar of the app: replaces the one showing, never stays for good.
void showToast(
  BuildContext context,
  String message, {
  bool error = false,
  Duration? duration,
  String? actionLabel,
  VoidCallback? onAction,
}) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: error ? Ptg.dangerDark : Ptg.navy,
        persist: false,
        duration: duration ?? const Duration(seconds: 4),
        content: Text(
          message,
          style: PtgText.body(14, color: Colors.white, weight: 700),
        ),
        action: actionLabel == null
            ? null
            : SnackBarAction(
                label: actionLabel,
                textColor: Ptg.orange,
                onPressed: onAction ?? () {},
              ),
      ),
    );
}

/// Anything a provider can fail with, as the one error type the UI shows.
ApiException asApiError(Object? error, String fallback) => error is ApiException
    ? error
    : ApiException(kind: ApiErrorKind.unknown, message: fallback);

/// Loading, error with "Try again", then the data: every screen that loads one
/// thing from the server uses this instead of its own copy.
///
/// While a refresh runs, the data already on screen stays (no flash to a
/// spinner); the spinner shows only when there is nothing to show yet.
class AsyncView<T> extends StatelessWidget {
  const AsyncView({
    super.key,
    required this.value,
    required this.data,
    required this.onRetry,
    this.errorText = 'Could not load this. Please try again.',
    this.loading,
    this.light = false,
  });

  final AsyncValue<T> value;
  final Widget Function(T data) data;
  final VoidCallback onRetry;

  /// Shown when the failure is not an [ApiException].
  final String errorText;

  /// Replaces the centred spinner (e.g. a skeleton).
  final Widget? loading;

  /// White spinner, for dark screens.
  final bool light;

  @override
  Widget build(BuildContext context) {
    final v = value.value;
    if (v != null) return data(v);
    if (value.hasError) {
      return StateMessage.error(
        asApiError(value.error, errorText),
        onRetry: onRetry,
      );
    }
    return loading ??
        Center(
          child: CircularProgressIndicator(
            color: light ? Colors.white : Ptg.teal,
          ),
        );
  }
}
