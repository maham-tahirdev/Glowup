import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../app/app_state.dart';
import '../../core/config/cloudinary_config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/location_service.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/async_states.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/salon_avatar.dart';
import '../../data/models/business_model.dart';
import '../../data/repositories/business_repository.dart';
import '../../data/repositories/media_repository.dart';

class OwnerBusinessEditScreen extends ConsumerStatefulWidget {
  const OwnerBusinessEditScreen({super.key});

  @override
  ConsumerState<OwnerBusinessEditScreen> createState() =>
      _OwnerBusinessEditScreenState();
}

class _OwnerBusinessEditScreenState
    extends ConsumerState<OwnerBusinessEditScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _areaCtrl = TextEditingController();
  final _latCtrl = TextEditingController();
  final _lngCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _weekdayHoursCtrl = TextEditingController();
  final _weekendHoursCtrl = TextEditingController();
  final _policiesCtrl = TextEditingController();

  BusinessCategory _category = BusinessCategory.men;
  String _subtype = "Men's Salon";
  String? _coverUrl;
  List<String> _gallery = [];
  bool _prefilled = false;
  bool _saving = false;
  double? _uploadProgress;
  String? _error;

  static const _subtypesByCategory = {
    BusinessCategory.men: ["Men's Salon", 'Barber Shop'],
    BusinessCategory.women: ["Women's Salon", 'Bridal & Beauty Studio'],
    BusinessCategory.unisex: ['Unisex Salon', 'Hair & Skin Lounge'],
  };

  @override
  void dispose() {
    _nameCtrl.dispose();
    _addressCtrl.dispose();
    _areaCtrl.dispose();
    _latCtrl.dispose();
    _lngCtrl.dispose();
    _phoneCtrl.dispose();
    _weekdayHoursCtrl.dispose();
    _weekendHoursCtrl.dispose();
    _policiesCtrl.dispose();
    super.dispose();
  }

  void _prefill(BusinessModel b) {
    if (_prefilled) return;
    _prefilled = true;
    _nameCtrl.text = b.name;
    _addressCtrl.text = b.address;
    _areaCtrl.text = b.area;
    _latCtrl.text = b.lat?.toStringAsFixed(6) ?? '';
    _lngCtrl.text = b.lng?.toStringAsFixed(6) ?? '';
    _phoneCtrl.text = b.phone;
    _weekdayHoursCtrl.text = b.hours['monFri'] ?? '10:00 AM – 10:00 PM';
    _weekendHoursCtrl.text = b.hours['satSun'] ?? '11:00 AM – 10:00 PM';
    _policiesCtrl.text = b.policies;
    _category = b.category;
    final options = _subtypesByCategory[_category]!;
    _subtype = options.contains(b.subtype) ? b.subtype : options.first;
    _coverUrl = b.coverUrl;
    _gallery = List<String>.from(b.gallery);
  }

  Future<void> _uploadCover(String bizId, ImageSource source) async {
    setState(() {
      _uploadProgress = 0.05;
      _error = null;
    });
    try {
      final url = await ref.read(mediaRepositoryProvider).pickCompressAndUpload(
        source: source,
        folder: 'glowup/$bizId/cover',
        onProgress: (p) {
          if (mounted) setState(() => _uploadProgress = p);
        },
      );
      if (mounted && url != null) {
        setState(() => _coverUrl = url);
      }
    } on MediaUploadException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _uploadProgress = null);
    }
  }

  Future<void> _addGalleryPhoto(String bizId, ImageSource source) async {
    setState(() {
      _uploadProgress = 0.05;
      _error = null;
    });
    try {
      final url = await ref.read(mediaRepositoryProvider).pickCompressAndUpload(
        source: source,
        folder: 'glowup/$bizId/gallery',
        onProgress: (p) {
          if (mounted) setState(() => _uploadProgress = p);
        },
      );
      if (mounted && url != null) {
        setState(() => _gallery.add(url));
      }
    } on MediaUploadException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _uploadProgress = null);
    }
  }

  Future<void> _useCurrentLocation() async {
    await ref.read(locationProvider.notifier).requestLocation();
    final loc = ref.read(locationProvider);
    if (loc.hasLocation && mounted) {
      setState(() {
        _latCtrl.text = loc.lat!.toStringAsFixed(6);
        _lngCtrl.text = loc.lng!.toStringAsFixed(6);
      });
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Location unavailable. Enter coordinates manually.'),
        ),
      );
    }
  }

  Future<void> _save(BusinessModel b) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });

    final lat = double.tryParse(_latCtrl.text.trim());
    final lng = double.tryParse(_lngCtrl.text.trim());

    try {
      await ref.read(businessRepositoryProvider).updateBusinessSetup(
        bizId: b.id,
        name: _nameCtrl.text,
        category: _category,
        subtype: _subtype,
        address: _addressCtrl.text,
        area: _areaCtrl.text,
        lat: lat,
        lng: lng,
        phone: _phoneCtrl.text,
        hours: {
          'monFri': _weekdayHoursCtrl.text.trim(),
          'satSun': _weekendHoursCtrl.text.trim(),
        },
        policies: _policiesCtrl.text,
        coverUrl: _coverUrl ?? '',
        gallery: _gallery,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Business profile saved.')),
        );
        Navigator.pop(context);
      }
    } on FirebaseException catch (e) {
      if (mounted) {
        setState(() => _error = e.message ?? 'Could not save business profile.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final businessAsync = ref.watch(ownerBusinessProvider);
    final subtypes = _subtypesByCategory[_category]!;

    return Scaffold(
      appBar: AppBar(title: const Text('Edit Business Profile')),
      body: businessAsync.when(
        loading: () => const LoadingStateView(itemCount: 3),
        error: (_, _) => ErrorStateView(
          message: 'Could not load business profile.',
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

          _prefill(business);

          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_error != null) ...[
                  AppCard(
                    color: AppColors.error.withValues(alpha: 0.1),
                    child: Text(
                      _error!,
                      style: const TextStyle(color: AppColors.error),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                if (_uploadProgress != null) ...[
                  LinearProgressIndicator(value: _uploadProgress),
                  const SizedBox(height: 12),
                ],
                Text(
                  'Cover Photo',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: SizedBox(
                    height: 150,
                    child: _coverUrl != null && _coverUrl!.isNotEmpty
                        ? CachedNetworkImage(
                            imageUrl: CloudinaryConfig.optimizedUrl(
                              _coverUrl!,
                              width: 800,
                            ),
                            fit: BoxFit.cover,
                            placeholder: (_, _) => Container(
                              decoration: const BoxDecoration(
                                gradient: AppColors.brandGradient,
                              ),
                              alignment: Alignment.center,
                              child: SalonAvatar(
                                name: _nameCtrl.text,
                                size: 64,
                              ),
                            ),
                            errorWidget: (_, _, _) => Container(
                              decoration: const BoxDecoration(
                                gradient: AppColors.brandGradient,
                              ),
                              alignment: Alignment.center,
                              child: SalonAvatar(
                                name: _nameCtrl.text,
                                size: 64,
                              ),
                            ),
                            errorListener: (e) => debugPrint(
                              'Business edit cover load failed ($_coverUrl): $e',
                            ),
                          )
                        : Container(
                            decoration: const BoxDecoration(
                              gradient: AppColors.brandGradient,
                            ),
                            alignment: Alignment.center,
                            child: SalonAvatar(name: _nameCtrl.text, size: 64),
                          ),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _uploadProgress != null
                          ? null
                          : () => _uploadCover(
                              business.id,
                              ImageSource.gallery,
                            ),
                      icon: const Icon(Icons.photo_library_outlined),
                      label: const Text('Upload Cover'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _uploadProgress != null
                          ? null
                          : () => _uploadCover(
                              business.id,
                              ImageSource.camera,
                            ),
                      icon: const Icon(Icons.camera_alt_outlined),
                      label: const Text('Camera'),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Gallery Photos',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    TextButton.icon(
                      onPressed: _uploadProgress != null
                          ? null
                          : () => _addGalleryPhoto(
                              business.id,
                              ImageSource.gallery,
                            ),
                      icon: const Icon(Icons.add_photo_alternate_outlined),
                      label: const Text('Add Photo'),
                    ),
                  ],
                ),
                if (_gallery.isNotEmpty)
                  SizedBox(
                    height: 96,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _gallery.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (_, i) => Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: CachedNetworkImage(
                              imageUrl: CloudinaryConfig.optimizedUrl(
                                _gallery[i],
                                width: 400,
                              ),
                              width: 96,
                              height: 96,
                              fit: BoxFit.cover,
                              placeholder: (_, _) => SalonAvatar(
                                name: _nameCtrl.text,
                                size: 96,
                              ),
                              errorWidget: (_, _, _) => SalonAvatar(
                                name: _nameCtrl.text,
                                size: 96,
                              ),
                              errorListener: (e) => debugPrint(
                                'Business edit gallery load failed (${_gallery[i]}): $e',
                              ),
                            ),
                          ),
                          Positioned(
                            top: 2,
                            right: 2,
                            child: CircleAvatar(
                              radius: 13,
                              backgroundColor: Colors.black54,
                              child: IconButton(
                                padding: EdgeInsets.zero,
                                iconSize: 15,
                                color: AppColors.white,
                                icon: const Icon(Icons.close_rounded),
                                onPressed: () =>
                                    setState(() => _gallery.removeAt(i)),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 18),
                TextFormField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(labelText: 'Salon Name'),
                  validator: (v) =>
                      AppValidators.requiredField(v, label: 'Salon name'),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  children: BusinessCategory.values.map((cat) {
                    return ChoiceChip(
                      label: Text(cat.label),
                      selected: _category == cat,
                      onSelected: (_) => setState(() {
                        _category = cat;
                        _subtype = _subtypesByCategory[cat]!.first;
                      }),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: subtypes.contains(_subtype)
                      ? _subtype
                      : subtypes.first,
                  decoration: const InputDecoration(labelText: 'Salon Type'),
                  items: subtypes
                      .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _subtype = v);
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _areaCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Area (e.g. Gulberg III)',
                  ),
                  validator: (v) =>
                      AppValidators.requiredField(v, label: 'Area'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _addressCtrl,
                  decoration: const InputDecoration(labelText: 'Full Address'),
                  validator: (v) =>
                      AppValidators.requiredField(v, label: 'Address'),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _latCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        ),
                        decoration: const InputDecoration(labelText: 'Latitude'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: _lngCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Longitude',
                        ),
                      ),
                    ),
                  ],
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _useCurrentLocation,
                    icon: const Icon(Icons.my_location_rounded),
                    label: const Text('Use Current Location'),
                  ),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Salon Phone'),
                  validator: AppValidators.pakistanPhone,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _weekdayHoursCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Mon – Fri Hours',
                  ),
                  validator: (v) =>
                      AppValidators.requiredField(v, label: 'Weekday hours'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _weekendHoursCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Sat – Sun Hours',
                  ),
                  validator: (v) =>
                      AppValidators.requiredField(v, label: 'Weekend hours'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _policiesCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Policies & Cancellation Rule',
                    hintText:
                        'e.g. Free cancellation up to 2 hours before appointment.',
                  ),
                ),
                const SizedBox(height: 22),
                PrimaryButton(
                  label: 'Save Business Profile',
                  isLoading: _saving,
                  onPressed: _saving ? null : () => _save(business),
                ),
                const SizedBox(height: 24),
              ],
            ),
          );
        },
      ),
    );
  }
}
