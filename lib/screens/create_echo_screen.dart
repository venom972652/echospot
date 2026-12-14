import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/app_user.dart';
import '../models/place.dart';
import '../providers/auth_provider.dart';
import '../providers/discover_provider.dart';
import '../providers/story_provider.dart';
import '../utils/app_colors.dart';
import '../utils/category_style.dart';
import '../widgets/place_card.dart';
import '../widgets/section_header.dart';

/// Screen 4: Create an Echo.
///
/// The whole form is real: title, description, gallery image, validation and
/// progress. Only the upload and the save are still in memory, behind
/// ImageStorage and StoryRepository, so the Firebase versions drop in without
/// touching this screen.
class CreateEchoScreen extends StatefulWidget {
  const CreateEchoScreen({super.key, this.initialPlace});

  /// Set when the screen is opened from a place details page.
  final Place? initialPlace;

  @override
  State<CreateEchoScreen> createState() => _CreateEchoScreenState();
}

class _CreateEchoScreenState extends State<CreateEchoScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();

  Place? _place;
  String? _imagePath;
  bool _isSubmitting = false;
  double _progress = 0;

  @override
  void initState() {
    super.initState();
    _place = widget.initialPlace;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      final XFile? file = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        imageQuality: 85,
      );
      if (file == null || !mounted) {
        return;
      }
      setState(() => _imagePath = file.path);
    } on Exception catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open the gallery: $error')),
      );
    }
  }

  Future<void> _pickPlace() async {
    final List<Place> places = context.read<DiscoverProvider>().places;

    if (places.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Open the Discover tab first so there are places to choose from.',
          ),
        ),
      );
      return;
    }

    final Place? chosen = await showModalBottomSheet<Place>(
      context: context,
      backgroundColor: AppColors.charcoal,
      isScrollControlled: true,
      builder: (BuildContext sheetContext) {
        return SafeArea(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 460),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          'Choose a place',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(sheetContext).pop(),
                        icon: const Icon(Icons.close, size: 20),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                    itemCount: places.length,
                    separatorBuilder: (BuildContext context, int index) =>
                        const SizedBox(height: 10),
                    itemBuilder: (BuildContext context, int index) {
                      final Place place = places[index];
                      return PlaceCard(
                        place: place,
                        onTap: () => Navigator.of(sheetContext).pop(place),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (chosen != null && mounted) {
      setState(() => _place = chosen);
    }
  }

  Future<void> _submit() async {
    final FormState? form = _formKey.currentState;
    if (form == null || !form.validate()) {
      return;
    }

    final Place? place = _place;
    if (place == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Choose the place your story is about.')),
      );
      return;
    }

    final AppUser? user = context.read<AuthProvider>().currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in to share a story.')),
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
      _progress = 0;
    });

    try {
      await context.read<StoryProvider>().publish(
        user: user,
        place: place,
        title: _titleController.text,
        description: _descriptionController.text,
        imagePath: _imagePath,
        onProgress: (double progress) {
          if (mounted) {
            setState(() => _progress = progress);
          }
        },
      );

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Echo published.')),
      );

      _titleController.clear();
      _descriptionController.clear();
      setState(() {
        _isSubmitting = false;
        _progress = 0;
        _imagePath = null;
      });

      if (widget.initialPlace != null && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
    } on Exception catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isSubmitting = false;
        _progress = 0;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not publish: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Create an Echo')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: <Widget>[
                const NeedsFirebaseNote(
                  message:
                      'Saved in this session only. Firebase Storage and '
                      'Cloud Firestore are wired in the next phase; the form '
                      'and the validation already work.',
                ),
                const SizedBox(height: 18),
                const SectionHeader(title: 'The place'),
                _PlacePickerCard(
                  place: _place,
                  onTap: _isSubmitting ? null : _pickPlace,
                ),
                const SizedBox(height: 20),
                const SectionHeader(title: 'A photo (optional)'),
                _ImagePickerCard(
                  imagePath: _imagePath,
                  onPick: _isSubmitting ? null : _pickImage,
                  onRemove: _isSubmitting
                      ? null
                      : () => setState(() => _imagePath = null),
                ),
                const SizedBox(height: 20),
                TextFormField(
                  controller: _titleController,
                  enabled: !_isSubmitting,
                  textInputAction: TextInputAction.next,
                  maxLength: 80,
                  style: const TextStyle(color: AppColors.textPrimary),
                  decoration: const InputDecoration(
                    labelText: 'Story title',
                    hintText: 'The night the lighthouse went dark',
                    counterStyle: TextStyle(color: AppColors.textSecondary),
                  ),
                  validator: (String? value) {
                    final String title = (value ?? '').trim();
                    if (title.isEmpty) {
                      return 'Give your story a title.';
                    }
                    if (title.length < 3) {
                      return 'The title is too short.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _descriptionController,
                  enabled: !_isSubmitting,
                  maxLines: 6,
                  maxLength: 600,
                  style: const TextStyle(color: AppColors.textPrimary),
                  decoration: const InputDecoration(
                    labelText: 'Your memory',
                    hintText: 'What happened here, and why does it matter?',
                    alignLabelWithHint: true,
                    counterStyle: TextStyle(color: AppColors.textSecondary),
                  ),
                  validator: (String? value) {
                    final String description = (value ?? '').trim();
                    if (description.isEmpty) {
                      return 'Write a few words about the place.';
                    }
                    if (description.length < 10) {
                      return 'Tell a little more, at least 10 characters.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                if (_isSubmitting) ...<Widget>[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: _progress > 0 ? _progress : null,
                      minHeight: 6,
                      backgroundColor: AppColors.charcoalLight,
                      color: AppColors.amber,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _progress > 0
                        ? 'Uploading image ${(_progress * 100).round()}%'
                        : 'Preparing your echo...',
                    style: text.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                FilledButton.icon(
                  onPressed: _isSubmitting ? null : _submit,
                  icon: const Icon(Icons.send_outlined, size: 20),
                  label: Text(
                    _isSubmitting ? 'Publishing...' : 'Publish Echo',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PlacePickerCard extends StatelessWidget {
  const _PlacePickerCard({required this.place, required this.onTap});

  final Place? place;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final Place? selected = place;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.amber.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  selected == null
                      ? Icons.add_location_alt_outlined
                      : iconForCategory(selected.category),
                  color: AppColors.amber,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      selected?.name ?? 'Choose a place',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      selected == null
                          ? 'Every echo belongs to one place.'
                          : '${selected.category.label}  ·  ${selected.coordinates}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}

class _ImagePickerCard extends StatelessWidget {
  const _ImagePickerCard({
    required this.imagePath,
    required this.onPick,
    required this.onRemove,
  });

  final String? imagePath;
  final VoidCallback? onPick;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final String? path = imagePath;

    if (path == null) {
      return Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPick,
          child: Container(
            height: 132,
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.divider),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                const Icon(
                  Icons.add_photo_alternate_outlined,
                  color: AppColors.amber,
                  size: 28,
                ),
                const SizedBox(height: 10),
                Text(
                  'Add a photo from your gallery',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: <Widget>[
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Image.file(
              File(path),
              fit: BoxFit.cover,
              errorBuilder:
                  (BuildContext context, Object error, StackTrace? stack) {
                    return const ColoredBox(
                      color: AppColors.charcoalLight,
                      child: Center(
                        child: Icon(
                          Icons.broken_image_outlined,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    );
                  },
            ),
          ),
          Positioned(
            top: 8,
            right: 8,
            child: Material(
              color: AppColors.navyDeep.withValues(alpha: 0.75),
              shape: const CircleBorder(),
              child: IconButton(
                onPressed: onRemove,
                icon: const Icon(Icons.close, size: 18),
                color: AppColors.textPrimary,
                tooltip: 'Remove photo',
              ),
            ),
          ),
          Positioned(
            left: 8,
            bottom: 8,
            child: TextButton.icon(
              onPressed: onPick,
              icon: const Icon(Icons.swap_horiz, size: 18),
              label: const Text('Change'),
              style: TextButton.styleFrom(
                backgroundColor: AppColors.navyDeep.withValues(alpha: 0.75),
                foregroundColor: AppColors.amber,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
