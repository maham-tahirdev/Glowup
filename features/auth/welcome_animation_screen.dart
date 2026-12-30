import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';

/// 4.5-second skippable welcome animation introducing GlowUp.
class WelcomeAnimationScreen extends StatefulWidget {
  const WelcomeAnimationScreen({super.key});

  @override
  State<WelcomeAnimationScreen> createState() => _WelcomeAnimationScreenState();
}

class _WelcomeAnimationScreenState extends State<WelcomeAnimationScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _navTimer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4500),
    )..forward();

    _navTimer = Timer(const Duration(milliseconds: 4500), _goNext);
  }

  void _goNext() {
    _navTimer?.cancel();
    if (mounted) {
      context.go('/onboarding');
    }
  }

  @override
  void dispose() {
    _navTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.aubergineGradient),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Align(
                  alignment: Alignment.topRight,
                  child: TextButton(
                    onPressed: _goNext,
                    child: const Text(
                      'Skip',
                      style: TextStyle(color: AppColors.gold),
                    ),
                  ),
                ),
                const Spacer(),
                AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) {
                    final t = _controller.value;
                    final scale = 0.88 + (0.12 * Curves.easeOut.transform(t.clamp(0, 0.4) / 0.4));
                    return Transform.scale(
                      scale: scale,
                      child: Container(
                        width: 148,
                        height: 148,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: AppColors.brandGradient,
                          border: Border.all(
                            color: AppColors.gold.withValues(alpha: 0.7),
                            width: 2.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.pink.withValues(alpha: 0.35),
                              blurRadius: 32,
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.spa_rounded,
                          size: 64,
                          color: AppColors.white,
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 36),
                Text(
                  'Your Salon, Reimagined',
                  style: Theme.of(context).textTheme.displayMedium?.copyWith(
                    color: AppColors.cream,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Text(
                  'Verified salons across Pakistan, instant PKR pricing, and live queue tracking without the wait.',
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: AppColors.textSecondaryOnDark,
                  ),
                  textAlign: TextAlign.center,
                ),
                const Spacer(),
                AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) => ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: _controller.value,
                      minHeight: 5,
                      backgroundColor: AppColors.aubergineCard,
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        AppColors.gold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
