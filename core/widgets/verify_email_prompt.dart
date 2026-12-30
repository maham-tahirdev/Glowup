import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/app_state.dart';

/// Returns `true` if the customer's email is verified.
/// Otherwise shows a friendly dialog prompting them to verify and returns `false`.
Future<bool> requireVerifiedCustomerEmail(
  BuildContext context,
  WidgetRef ref, {
  String actionLabel = 'continue',
}) async {
  final user = ref.read(authStateProvider).valueOrNull;
  if (user == null || user.emailVerified) return true;

  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Verify your email'),
      content: Text(
        'Please verify your email address before you $actionLabel. '
        'You can still browse salons while unverified.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Later'),
        ),
        FilledButton(
          onPressed: () {
            Navigator.pop(ctx);
            context.push('/verify-email');
          },
          child: const Text('Verify Email'),
        ),
      ],
    ),
  );
  return false;
}
