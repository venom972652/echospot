import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../models/story.dart';
import '../utils/app_colors.dart';

/// Draws a story photo from whichever source the story carries: a base64 data
/// string embedded in the document (the free Spark plan path), a download URL
/// from Firebase Storage, or a local file path.
class StoryImage extends StatelessWidget {
  const StoryImage({super.key, required this.story});

  final Story story;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: _buildImage(),
      ),
    );
  }

  Widget _buildImage() {
    final Uint8List? embedded = decodeImageData(story.imageData);
    if (embedded != null) {
      return Image.memory(
        embedded,
        fit: BoxFit.cover,
        errorBuilder: _errorBuilder,
      );
    }

    if (story.imageUrl.startsWith('http')) {
      return Image.network(
        story.imageUrl,
        fit: BoxFit.cover,
        errorBuilder: _errorBuilder,
      );
    }

    if (story.imageUrl.isNotEmpty) {
      return Image.file(
        File(story.imageUrl),
        fit: BoxFit.cover,
        errorBuilder: _errorBuilder,
      );
    }

    return _brokenImage();
  }

  Widget _errorBuilder(
    BuildContext context,
    Object error,
    StackTrace? stackTrace,
  ) {
    return _brokenImage();
  }

  Widget _brokenImage() {
    return const ColoredBox(
      color: AppColors.charcoalLight,
      child: Center(
        child: Icon(
          Icons.image_not_supported_outlined,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }
}

/// Turns `data:image/jpeg;base64,...` (or a bare base64 string) into bytes,
/// or null when there is nothing usable.
Uint8List? decodeImageData(String data) {
  if (data.trim().isEmpty) {
    return null;
  }
  final String payload = data.contains(',') ? data.split(',').last : data;
  try {
    return base64Decode(payload);
  } on FormatException {
    return null;
  }
}
