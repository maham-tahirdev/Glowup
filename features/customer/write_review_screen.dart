import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/app_state.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/async_states.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/verify_email_prompt.dart';
import '../../data/models/appointment_model.dart';
import '../../data/repositories/appointment_repository.dart';
import '../../data/repositories/review_repository.dart';

class WriteReviewScreen extends ConsumerStatefulWidget {
  const WriteReviewScreen({super.key, required this.appointmentId});

  final String appointmentId;

  @override
  ConsumerState<WriteReviewScreen> createState() => _WriteReviewScreenState();
}

class _WriteReviewScreenState extends ConsumerState<WriteReviewScreen> {
  int _rating = 5;
  final _commentCtrl = TextEditingController();
  bool _submitting = false;
  String? _error;
  bool _isOffline = false;

  @override
  void dispose() {
    _commentCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit(AppointmentModel apt) async {
    final profile = ref.read(currentUserProfileProvider).valueOrNull;
    final uid = ref.read(authStateProvider).valueOrNull?.uid;
    if (uid == null) return;

    final ok = await requireVerifiedCustomerEmail(
      context,
      ref,
      actionLabel: 'submit a review',
    );
    if (!ok || !mounted) return;

    setState(() {
      _submitting = true;
      _error = null;
      _isOffline = false;
    });

    try {
      await ref.read(reviewRepositoryProvider).submitReview(
        appointment: apt,
        currentUid: uid,
        rating: _rating,
        comment: _commentCtrl.text,
        customerName: profile?.name ?? '',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Thank you for your review!')),
      );
      context.pop();
    } on ReviewException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isOffline = e.isOffline;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Could not submit review. Please try again.');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final aptAsync = ref.watch(appointmentDetailProvider(widget.appointmentId));

    return Scaffold(
      appBar: AppBar(title: const Text('Write Review')),
      body: aptAsync.when(
        loading: () => const LoadingStateView(itemCount: 2),
        error: (err, _) {
          final isOffline =
              err is FirebaseException && err.code == 'unavailable';
          return isOffline
              ? OfflineStateView(
                  onRetry: () => ref.invalidate(
                    appointmentDetailProvider(widget.appointmentId),
                  ),
                )
              : ErrorStateView(
                  message: 'Could not load booking.',
                  onRetry: () => ref.invalidate(
                    appointmentDetailProvider(widget.appointmentId),
                  ),
                );
        },
        data: (apt) {
          if (apt == null) {
            return const EmptyStateView(
              icon: Icons.event_busy_rounded,
              title: 'Booking not found',
              message: 'This appointment is unavailable.',
            );
          }

          if (apt.status != 'completed') {
            return const EmptyStateView(
              icon: Icons.lock_outline_rounded,
              title: 'Review unavailable',
              message: 'You can submit a review after your visit is completed.',
            );
          }

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      apt.bizName,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${apt.servicesSummary} · ${AppFormatters.shortDate(apt.start)}',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Your Rating',
                style: Theme.of(context).textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (i) {
                  final star = i + 1;
                  return IconButton(
                    iconSize: 40,
                    onPressed: _submitting
                        ? null
                        : () => setState(() => _rating = star),
                    icon: Icon(
                      star <= _rating
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      color: AppColors.gold,
                    ),
                  );
                }),
              ),
              const SizedBox(height: 16),
              if (_error != null) ...[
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
                          _error!,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.error,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],
              TextField(
                controller: _commentCtrl,
                enabled: !_submitting,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Comment (Optional)',
                  hintText: 'Share how your experience was...',
                ),
              ),
              const SizedBox(height: 24),
              PrimaryButton(
                label: 'Submit Review',
                isLoading: _submitting,
                onPressed: _submitting ? null : () => _submit(apt),
              ),
            ],
          );
        },
      ),
    );
  }
}
