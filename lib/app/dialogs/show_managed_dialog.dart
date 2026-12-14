import 'package:material_ui/material_ui.dart';

/// Shows a dialog and waits until its reverse transition has removed the
/// dialog's overlay entries before returning.
///
/// [showDialog] completes when the route is popped, which can be before the
/// reverse animation finishes. Callers that own TextEditingControllers used by
/// the dialog must not dispose them until this future completes.
Future<T?> showManagedDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) async {
  ModalRoute<dynamic>? dialogRoute;
  final result = await showDialog<T>(
    context: context,
    builder: (dialogContext) {
      dialogRoute = ModalRoute.of(dialogContext);
      return builder(dialogContext);
    },
  );
  await dialogRoute?.completed;
  return result;
}
