import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/app_state.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/primary_button.dart';
import '../../data/repositories/auth_repository.dart';

class VerifyEmailScreen extends ConsumerStatefulWidget {
  const VerifyEmailScreen({super.key});

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen> {
  bool _checking = false;
  bool _resending = false;
  int _cooldownSec = 0;
  Timer? _timer;
  String? _errorMessage;
  bool _isOffline = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _cooldownSec = 60);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_cooldownSec <= 1) {
        t.cancel();
        setState(() => _cooldownSec = 0);
      } else {
        setState(() => _cooldownSec--);
      }
    });
  }

  Future<void> _resend() async {
    setState(() {
      _resending = true;
      _errorMessage = null;
      _isOffline = false;
    });
    try {
      await ref.read(authRepositoryProvider).resendVerificationEmail();
      if (!mounted) return;
      _startCooldown();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Verification email sent. Check your inbox.'),
        ),
      );
    } on AppAuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _isOffline = e.isOffline;
      });
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _errorMessage = 'Could not resend email. Please try again.',
      );
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  Future<void> _checkVerified() async {
    setState(() {
      _checking = true;
      _errorMessage = null;
      _isOffline = false;
    });
    try {
      final verified = await ref
          .read(authRepositoryProvider)
          .reloadAndRefreshToken();
      if (!mounted) return;
      if (verified) {
        ref.invalidate(authStateProvider);
        context.go('/customer/home');
      } else {
        setState(() {
          _errorMessage =
              'Email is not verified yet. Tap the link in your inbox, then try again.';
        });
      }
    } on AppAuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _isOffline = e.isOffline;
      });
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _errorMessage = 'Could not check status. Please try again.',
      );
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = ref.watch(authStateProvider).valueOrNull?.email ?? '';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Verify Your Email'),
        actions: [
          TextButton(
            onPressed: () => ref.read(authRepositoryProvider).signOut(),
            child: const Text('Logout'),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Center(
              child: Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: AppColors.pink.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: const Icon(
                  Icons.mark_email_unread_outlined,
                  size: 38,
                  color: AppColors.pink,
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Check your inbox',
              style: Theme.of(context).textTheme.displaySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              email.isNotEmpty
                  ? 'We sent a verification link to $email.'
                  : 'We sent a verification link to your email address.',
              style: Theme.of(context).textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            AppCard(
              color: AppColors.gold.withValues(alpha: 0.1),
              child: Row(
                children: [
                  const Icon(Icons.info_outline_rounded, color: AppColors.gold),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Did not see it? Check your spam or junk folder.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (_errorMessage != null) ...[
              AppCard(
                color: AppColors.error.withValues(alpha: 0.1),
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Icon(
                      _isOffline
                          ? Icons.wifi_off_rounded
                          : Icons.error_outline_rounded,
                      color: AppColors.error,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.error,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
            PrimaryButton(
              label: "I've verified",
              isLoading: _checking,
              onPressed: _checking ? null : _checkVerified,
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: (_resending || _cooldownSec > 0) ? null : _resend,
              child: Text(
                _cooldownSec > 0
                    ? 'Resend email (${_cooldownSec}s)'
                    : 'Resend email',
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => context.go('/customer/home'),
              child: const Text('Browse salons first'),
            ),
          ],
        ),
      ),
    );
  }
}
