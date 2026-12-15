import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/place.dart';
import '../models/place_photo.dart';
import '../providers/place_photo_provider.dart';
import '../utils/app_colors.dart';
import '../utils/category_style.dart';

/// The small square photo used on the Discover cards.
///
/// When Wikipedia has no photo, or the phone is offline, it falls back to a
/// category coloured tile with the category icon, so the list never looks
/// broken.
class PlaceThumbnail extends StatefulWidget {
  const PlaceThumbnail({super.key, required this.place, this.size = 56});

  final Place place;
  final double size;

  @override
  State<PlaceThumbnail> createState() => _PlaceThumbnailState();
}

class _PlaceThumbnailState extends State<PlaceThumbnail> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<PlacePhotoProvider>().request(widget.place);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final PlacePhoto? photo = context.watch<PlacePhotoProvider>().photoFor(
      widget.place.id,
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: photo == null
            ? _Placeholder(place: widget.place, iconSize: widget.size * 0.42)
            : Image.network(
                photo.url,
                fit: BoxFit.cover,
                errorBuilder:
                    (
                      BuildContext context,
                      Object error,
                      StackTrace? stackTrace,
                    ) => _Placeholder(
                      place: widget.place,
                      iconSize: widget.size * 0.42,
                    ),
              ),
      ),
    );
  }
}

/// The wide photo at the top of the place details page, with the credit line
/// Wikipedia asks for underneath.
class PlaceHeroPhoto extends StatefulWidget {
  const PlaceHeroPhoto({super.key, required this.place});

  final Place place;

  @override
  State<PlaceHeroPhoto> createState() => _PlaceHeroPhotoState();
}

class _PlaceHeroPhotoState extends State<PlaceHeroPhoto> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<PlacePhotoProvider>().request(widget.place);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final PlacePhoto? photo = context.watch<PlacePhotoProvider>().photoFor(
      widget.place.id,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: photo == null
                ? _Placeholder(place: widget.place, iconSize: 46)
                : Image.network(
                    photo.url,
                    fit: BoxFit.cover,
                    errorBuilder:
                        (
                          BuildContext context,
                          Object error,
                          StackTrace? stackTrace,
                        ) => _Placeholder(place: widget.place, iconSize: 46),
                  ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          photo?.attribution ?? 'No photo found for this place yet.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: AppColors.textSecondary,
            fontSize: 11,
          ),
        ),
      ],
    );
  }
}

/// The fallback tile: the category colour with the category icon.
class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.place, required this.iconSize});

  final Place place;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            AppColors.amber.withValues(alpha: 0.18),
            AppColors.charcoalLight,
          ],
        ),
      ),
      child: Center(
        child: Icon(
          iconForCategory(place.category),
          color: AppColors.amber,
          size: iconSize,
        ),
      ),
    );
  }
}
