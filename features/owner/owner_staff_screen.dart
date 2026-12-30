import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../app/app_state.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/async_states.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/salon_avatar.dart';
import '../../core/widgets/status_chip.dart';
import '../../data/models/service_model.dart';
import '../../data/models/staff_model.dart';
import '../../data/repositories/media_repository.dart';
import '../../data/repositories/service_repository.dart';
import '../../data/repositories/staff_repository.dart';

class OwnerStaffScreen extends ConsumerWidget {
  const OwnerStaffScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final businessAsync = ref.watch(ownerBusinessProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Staff & Shifts')),
      floatingActionButton: businessAsync.valueOrNull == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _openEditor(
                context,
                bizId: businessAsync.valueOrNull!.id,
                bizName: businessAsync.valueOrNull!.name,
              ),
              icon: const Icon(Icons.person_add_alt_1_rounded),
              label: const Text('Add Staff'),
            ),
      body: businessAsync.when(
        loading: () => const LoadingStateView(itemCount: 3),
        error: (_, _) => ErrorStateView(
          message: 'Could not load business.',
          onRetry: () => ref.invalidate(ownerBusinessProvider),
        ),
        data: (business) {
          if (business == null) {
            return const EmptyStateView(
              icon: Icons.storefront_outlined,
              title: 'No salon found',
              message: 'Complete salon setup first.',
            );
          }

          final staffAsync = ref.watch(ownerStaffListProvider(business.id));
          return staffAsync.when(
            loading: () => const LoadingStateView(itemCount: 3),
            error: (err, _) {
              final isOffline =
                  err is FirebaseException && err.code == 'unavailable';
              return isOffline
                  ? OfflineStateView(
                      onRetry: () =>
                          ref.invalidate(ownerStaffListProvider(business.id)),
                    )
                  : ErrorStateView(
                      message: 'Could not load staff.',
                      onRetry: () =>
                          ref.invalidate(ownerStaffListProvider(business.id)),
                    );
            },
            data: (staff) {
              if (staff.isEmpty) {
                return EmptyStateView(
                  icon: Icons.badge_outlined,
                  title: 'No staff members yet',
                  message: 'Add specialists, skills, shifts, and invite codes.',
                  actionLabel: 'Add Staff',
                  onAction: () => _openEditor(
                    context,
                    bizId: business.id,
                    bizName: business.name,
                  ),
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                itemCount: staff.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final member = staff[index];
                  return AppCard(
                    onTap: () => _openEditor(
                      context,
                      bizId: business.id,
                      bizName: business.name,
                      existing: member,
                    ),
                    child: Row(
                      children: [
                        _StaffPhoto(
                          name: member.name,
                          photoUrl: member.photoUrl,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      member.name,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleMedium,
                                    ),
                                  ),
                                  StatusChip(
                                    label: member.isActive
                                        ? 'Active'
                                        : 'Inactive',
                                    tone: member.isActive
                                        ? StatusTone.success
                                        : StatusTone.neutral,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                member.role,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              if (member.skills.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  member.skills.join(', '),
                                  style: Theme.of(context).textTheme.labelSmall,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                              if (member.userId != null &&
                                  member.userId!.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                const StatusChip(
                                  label: 'Joined',
                                  tone: StatusTone.success,
                                ),
                              ] else if (member.inviteCode != null) ...[
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    const StatusChip(
                                      label: 'Pending',
                                      tone: StatusTone.warning,
                                    ),
                                    const SizedBox(width: 8),
                                    InkWell(
                                      onTap: () {
                                        Clipboard.setData(
                                          ClipboardData(
                                            text: member.inviteCode!,
                                          ),
                                        );
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              'Copied invite code ${member.inviteCode}',
                                            ),
                                          ),
                                        );
                                      },
                                      child: Text(
                                        'Code: ${member.inviteCode} (Copy)',
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall
                                            ?.copyWith(color: AppColors.purple),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                        Switch(
                          value: member.isActive,
                          onChanged: (v) => ref
                              .read(staffRepositoryProvider)
                              .toggleStaffActive(
                                bizId: business.id,
                                staffId: member.id,
                                isActive: v,
                              ),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  void _openEditor(
    BuildContext context, {
    required String bizId,
    required String bizName,
    StaffModel? existing,
  }) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _StaffEditorSheet(
        bizId: bizId,
        bizName: bizName,
        existing: existing,
      ),
    );
  }
}

class _StaffPhoto extends StatelessWidget {
  const _StaffPhoto({required this.name, this.photoUrl});

  final String name;
  final String? photoUrl;

  @override
  Widget build(BuildContext context) {
    if (photoUrl != null && photoUrl!.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: CachedNetworkImage(
          imageUrl: photoUrl!,
          width: 52,
          height: 52,
          fit: BoxFit.cover,
          placeholder: (_, _) => SalonAvatar(name: name, size: 52),
          errorWidget: (_, _, _) => SalonAvatar(name: name, size: 52),
          errorListener: (e) =>
              debugPrint('Owner staff photo load failed ($photoUrl): $e'),
        ),
      );
    }
    return SalonAvatar(name: name, size: 52);
  }
}

class _StaffEditorSheet extends ConsumerStatefulWidget {
  const _StaffEditorSheet({
    required this.bizId,
    required this.bizName,
    this.existing,
  });

  final String bizId;
  final String bizName;
  final StaffModel? existing;

  @override
  ConsumerState<_StaffEditorSheet> createState() => _StaffEditorSheetState();
}

class _StaffEditorSheetState extends ConsumerState<_StaffEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _roleCtrl;
  late final TextEditingController _inviteEmailCtrl;

  static const _weekdays = [
    ('mon', 'Mon'),
    ('tue', 'Tue'),
    ('wed', 'Wed'),
    ('thu', 'Thu'),
    ('fri', 'Fri'),
    ('sat', 'Sat'),
    ('sun', 'Sun'),
  ];

  late final Map<String, TextEditingController> _shiftCtrls;
  late List<String> _selectedSkills;
  late List<String> _leaveDates;
  String? _photoUrl;
  double? _uploadProgress;
  String? _error;
  bool _saving = false;
  String? _generatedInviteCode;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _phoneCtrl = TextEditingController(text: e?.phone ?? '');
    _roleCtrl = TextEditingController(text: e?.role ?? 'Senior Stylist');
    _inviteEmailCtrl = TextEditingController(text: e?.invitedEmail ?? '');
    _selectedSkills = List<String>.from(e?.skills ?? const []);
    _leaveDates = List<String>.from(e?.leaveDates ?? const []);
    _photoUrl = e?.photoUrl;
    _generatedInviteCode = e?.inviteCode;

    _shiftCtrls = {
      for (final (key, _) in _weekdays)
        key: TextEditingController(
          text: e?.shifts[key] ??
              ((key == 'sat' || key == 'sun')
                  ? (e?.shifts['satSun'] ?? '11:00-20:00')
                  : (e?.shifts['monFri'] ?? '10:00-19:00')),
        ),
    };
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _roleCtrl.dispose();
    _inviteEmailCtrl.dispose();
    for (final c in _shiftCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    setState(() {
      _uploadProgress = 0.05;
      _error = null;
    });
    try {
      final url = await ref.read(mediaRepositoryProvider).pickCompressAndUpload(
        source: source,
        folder: 'glowup/${widget.bizId}/staff',
        onProgress: (p) {
          if (mounted) setState(() => _uploadProgress = p);
        },
      );
      if (mounted && url != null) {
        setState(() => _photoUrl = url);
      }
    } on MediaUploadException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _uploadProgress = null);
    }
  }

  Future<void> _addLeaveDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 90)),
    );
    if (picked == null) return;
    final key =
        '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
    if (!_leaveDates.contains(key)) {
      setState(() => _leaveDates.add(key));
    }
  }

  Future<String?> _save({bool closeAfter = true}) async {
    if (!(_formKey.currentState?.validate() ?? false)) return null;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final shifts = {
        for (final e in _shiftCtrls.entries) e.key: e.value.text.trim(),
      };
      final result = await ref.read(staffRepositoryProvider).saveStaff(
        bizId: widget.bizId,
        bizName: widget.bizName,
        staffId: widget.existing?.id,
        name: _nameCtrl.text,
        phone: _phoneCtrl.text,
        role: _roleCtrl.text.trim().isEmpty ? 'Stylist' : _roleCtrl.text,
        skills: _selectedSkills,
        shifts: shifts,
        leaveDates: _leaveDates,
        invitedEmail: _inviteEmailCtrl.text,
        photoUrl: _photoUrl,
        isActive: widget.existing?.isActive ?? true,
      );
      if (closeAfter && mounted) {
        final code = result.inviteCode;
        Navigator.pop(context);
        if (code != null) {
          await showDialog<void>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Staff Invite Ready'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Share this 6-character code with ${_nameCtrl.text.trim()} '
                    '(${_inviteEmailCtrl.text.trim().toLowerCase()}):',
                  ),
                  const SizedBox(height: 12),
                  SelectableText(
                    code,
                    style: Theme.of(ctx).textTheme.headlineMedium?.copyWith(
                      color: AppColors.pink,
                      letterSpacing: 3,
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton.icon(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: code));
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      SnackBar(content: Text('Copied code $code')),
                    );
                  },
                  icon: const Icon(Icons.copy_rounded),
                  label: const Text('Copy Code'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Done'),
                ),
              ],
            ),
          );
        }
      }
      return result.staffId;
    } on FirebaseException catch (e) {
      if (mounted) setState(() => _error = e.message ?? 'Could not save staff.');
      return null;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _sendInvite() async {
    final emailErr = AppValidators.email(_inviteEmailCtrl.text);
    if (emailErr != null) {
      setState(() => _error = emailErr);
      return;
    }
    var staffId = widget.existing?.id;
    if (staffId == null) {
      if (!(_formKey.currentState?.validate() ?? false)) return;
      staffId = await _save(closeAfter: false);
      if (staffId == null) return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final code = await ref.read(staffRepositoryProvider).createStaffInvite(
        bizId: widget.bizId,
        bizName: widget.bizName,
        staffId: staffId,
        email: _inviteEmailCtrl.text,
      );
      if (mounted) setState(() => _generatedInviteCode = code);
    } on FirebaseException catch (e) {
      if (mounted) setState(() => _error = e.message ?? 'Could not create invite.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final services =
        ref.watch(ownerServicesProvider(widget.bizId)).valueOrNull ??
        const <ServiceModel>[];
    final skillOptions = {
      ...services.map((s) => s.category),
      ...services.map((s) => s.name),
      ..._selectedSkills,
    }.where((s) => s.isNotEmpty).toList();

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.88,
      maxChildSize: 0.95,
      builder: (context, scrollCtrl) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        child: Form(
          key: _formKey,
          child: ListView(
            controller: scrollCtrl,
            children: [
              Text(
                widget.existing == null ? 'Add Staff Member' : 'Edit Staff Member',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 14),
              if (_error != null) ...[
                Text(_error!, style: const TextStyle(color: AppColors.error)),
                const SizedBox(height: 10),
              ],
              Row(
                children: [
                  _StaffPhoto(name: _nameCtrl.text, photoUrl: _photoUrl),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _uploadProgress != null
                              ? null
                              : () => _pickPhoto(ImageSource.gallery),
                          icon: const Icon(Icons.photo_library_outlined),
                          label: const Text('Gallery'),
                        ),
                        OutlinedButton.icon(
                          onPressed: _uploadProgress != null
                              ? null
                              : () => _pickPhoto(ImageSource.camera),
                          icon: const Icon(Icons.camera_alt_outlined),
                          label: const Text('Camera'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (_uploadProgress != null) ...[
                const SizedBox(height: 8),
                LinearProgressIndicator(value: _uploadProgress),
              ],
              const SizedBox(height: 14),
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(labelText: 'Full Name'),
                validator: (v) =>
                    AppValidators.requiredField(v, label: 'Staff name'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Phone Number'),
                validator: AppValidators.pakistanPhone,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _inviteEmailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Staff Email',
                  hintText: 'stylist@example.com',
                ),
                validator: AppValidators.email,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _roleCtrl,
                decoration: const InputDecoration(
                  labelText: 'Role / Title (Optional)',
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Skills (linked to services)',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: skillOptions.map((skill) {
                  final selected = _selectedSkills.contains(skill);
                  return FilterChip(
                    label: Text(skill),
                    selected: selected,
                    onSelected: (v) => setState(() {
                      if (v) {
                        _selectedSkills.add(skill);
                      } else {
                        _selectedSkills.remove(skill);
                      }
                    }),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              Text(
                'Weekly Shifts (e.g. 10:00-19:00 or Off)',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              ..._weekdays.map((day) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      SizedBox(width: 48, child: Text(day.$2)),
                      Expanded(
                        child: TextFormField(
                          controller: _shiftCtrls[day.$1],
                          decoration: const InputDecoration(isDense: true),
                        ),
                      ),
                    ],
                  ),
                );
              }),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Leave / Days Off',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  TextButton.icon(
                    onPressed: _addLeaveDate,
                    icon: const Icon(Icons.event_busy_outlined),
                    label: const Text('Add Date'),
                  ),
                ],
              ),
              if (_leaveDates.isNotEmpty)
                Wrap(
                  spacing: 8,
                  children: _leaveDates
                      .map(
                        (d) => InputChip(
                          label: Text(d),
                          onDeleted: () =>
                              setState(() => _leaveDates.remove(d)),
                        ),
                      )
                      .toList(),
                ),
              if (widget.existing != null) ...[
                const Divider(height: 28),
                Text(
                  'Staff App Invitation',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _inviteEmailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'Staff Email',
                          hintText: 'stylist@example.com',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.tonal(
                      onPressed: _saving ? null : _sendInvite,
                      child: const Text('Invite'),
                    ),
                  ],
                ),
                if (_generatedInviteCode != null) ...[
                  const SizedBox(height: 8),
                  StatusChip(
                    label: 'Invite Code: $_generatedInviteCode',
                    tone: StatusTone.brand,
                  ),
                ],
              ],
              const SizedBox(height: 20),
              PrimaryButton(
                label: 'Save Staff',
                isLoading: _saving,
                onPressed: _saving ? null : () => _save(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
