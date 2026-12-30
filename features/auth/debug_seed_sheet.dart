import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/primary_button.dart';
import '../../data/seed/seed_service.dart';

/// Opens the hidden debug-only developer tools sheet.
/// Never callable in release builds (`kDebugMode` guard).
void showDebugSeedSheet(BuildContext context) {
  if (!kDebugMode) return;
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => const _DebugSeedSheet(),
  );
}

class _DebugSeedSheet extends ConsumerStatefulWidget {
  const _DebugSeedSheet();

  @override
  ConsumerState<_DebugSeedSheet> createState() => _DebugSeedSheetState();
}

class _DebugSeedSheetState extends ConsumerState<_DebugSeedSheet> {
  bool _busy = false;
  String? _statusMessage;
  bool _isError = false;

  Future<void> _runSeed() async {
    setState(() {
      _busy = true;
      _statusMessage = null;
      _isError = false;
    });
    try {
      final result = await ref.read(seedServiceProvider).seedAll();
      if (!mounted) return;
      setState(() {
        _statusMessage =
            'Seeded ${result.businesses} salons, ${result.customers} customers, '
            '${result.appointments} appointments, ${result.reviews} reviews, '
            'and ${result.visits} live visits.';
      });
    } on FirebaseException catch (e) {
      if (!mounted) return;
      setState(() {
        _isError = true;
        _statusMessage = e.code == 'permission-denied'
            ? 'Permission denied. Sign in with an admin account (users/{uid}.role == "admin") to run seed operations.'
            : (e.message ?? 'Firestore error during seeding.');
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isError = true;
        _statusMessage = 'Could not complete seeding: $e';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _runCleanup() async {
    setState(() {
      _busy = true;
      _statusMessage = null;
      _isError = false;
    });
    try {
      final deleted = await ref.read(seedServiceProvider).removeSeedData();
      if (!mounted) return;
      setState(() {
        _statusMessage = 'Removed $deleted documents with seedBatch v1.';
      });
    } on FirebaseException catch (e) {
      if (!mounted) return;
      setState(() {
        _isError = true;
        _statusMessage = e.code == 'permission-denied'
            ? 'Permission denied. Sign in with an admin account to remove seed data.'
            : (e.message ?? 'Firestore error during cleanup.');
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isError = true;
        _statusMessage = 'Could not remove seed data: $e';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _runBackfill() async {
    setState(() {
      _busy = true;
      _statusMessage = null;
      _isError = false;
    });
    try {
      final res = await ref.read(seedServiceProvider).backfillSlotsAndQueue();
      if (!mounted) return;
      setState(() {
        _statusMessage =
            'Backfilled ${res.bookedSlots} bookedSlots and ${res.queueEntries} queueEntries.';
      });
    } on FirebaseException catch (e) {
      if (!mounted) return;
      setState(() {
        _isError = true;
        _statusMessage = e.code == 'permission-denied'
            ? 'Permission denied. Sign in with an admin account to backfill.'
            : (e.message ?? 'Firestore error during backfill.');
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isError = true;
        _statusMessage = 'Could not backfill booked slots: $e';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Developer Data Tools',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 6),
          Text(
            'Debug-only Firestore dataset manager (seedBatch: v1).',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          if (_statusMessage != null) ...[
            AppCard(
              color: (_isError ? AppColors.error : AppColors.green).withValues(
                alpha: 0.11,
              ),
              padding: const EdgeInsets.all(12),
              child: Text(
                _statusMessage!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: _isError ? AppColors.error : AppColors.green,
                ),
              ),
            ),
            const SizedBox(height: 14),
          ],
          PrimaryButton(
            label: 'Seed v1 Data',
            icon: Icons.cloud_upload_outlined,
            isLoading: _busy,
            onPressed: _busy ? null : _runSeed,
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _busy ? null : _runBackfill,
            icon: const Icon(Icons.sync_outlined),
            label: const Text('Backfill Slots & Queue'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _busy ? null : _runCleanup,
            icon: const Icon(Icons.delete_outline_rounded),
            label: const Text('Remove Seed Data'),
          ),
        ],
      ),
    );
  }
}
