import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../providers/auth_provider.dart';
import 'app_routes.dart';

Future<void> logoutAndNavigate(BuildContext context) async {
  final success = await context.read<AuthProvider>().logout();
  if (!context.mounted) return;
  if (!success) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).logoutFailed)),
    );
    return;
  }

  Navigator.of(context).pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
}

Future<void> finishPasswordChange(BuildContext context) async {
  final auth = context.read<AuthProvider>();
  final navigator = Navigator.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final l10n = AppLocalizations.of(context);
  try {
    await auth.clearAfterPasswordChange();
  } catch (error) {
    debugPrint('Failed to clear session after password change: $error');
    if (context.mounted) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.passwordChangeSessionError)),
      );
    }
    return;
  }
  if (!navigator.mounted || !messenger.mounted) return;
  navigator.pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
  messenger.showSnackBar(SnackBar(content: Text(l10n.passwordChangedSignIn)));
}
