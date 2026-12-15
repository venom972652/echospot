import 'package:material_ui/material_ui.dart';

import '../models/story.dart';
import '../utils/app_colors.dart';
import '../utils/date_format.dart';
import 'story_image.dart';

/// One community story, shown on the place details screen and in the profile.
class StoryCard extends StatelessWidget {
  const StoryCard({super.key, required this.story, this.showPlaceName = false});

  final Story story;
  final bool showPlaceName;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (story.hasImage) ...<Widget>[
              StoryImage(story: story),
              const SizedBox(height: 14),
            ],
            Text(story.title, style: text.titleMedium),
            const SizedBox(height: 6),
            Text(
              showPlaceName
                  ? '${story.placeName}  ·  ${story.username}  ·  ${timeAgo(story.createdAt)}'
                  : '${story.username}  ·  ${timeAgo(story.createdAt)}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: text.bodySmall?.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 10),
            Text(story.description, style: text.bodyMedium),
          ],
        ),
      ),
    );
  }
}
