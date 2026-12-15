import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/app_user.dart';
import '../models/place.dart';
import '../models/story.dart';
import '../providers/auth_provider.dart';
import '../providers/favorites_provider.dart';
import '../providers/story_provider.dart';
import '../utils/app_colors.dart';
import '../utils/category_style.dart';
import '../widgets/inline_error.dart';
import '../widgets/place_photo_view.dart';
import '../widgets/section_header.dart';
import '../widgets/story_card.dart';
import 'create_echo_screen.dart';

/// Screen 3: Place Details.
///
/// Shows the place, its coordinates, the official OpenStreetMap information,
/// the community stories and a way to write a new one.
class PlaceDetailsScreen extends StatefulWidget {
  const PlaceDetailsScreen({super.key, required this.place});

  final Place place;

  @override
  State<PlaceDetailsScreen> createState() => _PlaceDetailsScreenState();
}

class _PlaceDetailsScreenState extends State<PlaceDetailsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<StoryProvider>().watchPlace(widget.place.id);
      }
    });
  }

  Future<void> _toggleFavorite() async {
    final AppUser? user = context.read<AuthProvider>().currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in to save places.')),
      );
      return;
    }

    await context.read<FavoritesProvider>().toggle(
      userId: user.uid,
      place: widget.place,
    );

    if (!mounted) {
      return;
    }
    final bool saved = context.read<FavoritesProvider>().isFavorite(
      widget.place.id,
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(saved ? 'Saved to your favourites.' : 'Removed.'),
      ),
    );
  }

  Future<void> _writeEcho() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) =>
            CreateEchoScreen(initialPlace: widget.place),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final StoryProvider storyProvider = context.watch<StoryProvider>();
    final bool isFavorite = context
        .watch<FavoritesProvider>()
        .isFavorite(widget.place.id);
    final List<Story> stories = storyProvider.storiesFor(widget.place.id);
    final bool isLoadingStories = storyProvider.isLoadingPlace(
      widget.place.id,
    );
    final String? storiesError = storyProvider.errorForPlace(widget.place.id);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Place Details'),
        actions: <Widget>[
          IconButton(
            tooltip: isFavorite ? 'Remove from favourites' : 'Save place',
            onPressed: _toggleFavorite,
            icon: Icon(
              isFavorite ? Icons.favorite : Icons.favorite_border,
              color: isFavorite ? AppColors.amber : AppColors.textPrimary,
            ),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: <Widget>[
              PlaceHeroPhoto(place: widget.place),
              const SizedBox(height: 14),
              _PlaceHeader(place: widget.place),
              if (widget.place.summary != null) ...<Widget>[
                const SizedBox(height: 16),
                _WikipediaSummaryCard(place: widget.place),
              ],
              if (widget.place.source == PlaceSource.overpass) ...<Widget>[
                const SizedBox(height: 16),
                _OfficialInfoCard(place: widget.place),
              ],
              const SizedBox(height: 24),
              SectionHeader(
                title: 'Community stories',
                trailing: Text(
                  stories.isEmpty ? '' : '${stories.length}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              if (isLoadingStories)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                )
              else if (storiesError != null)
                InlineError(
                  message: storiesError,
                  onRetry: () => context.read<StoryProvider>().retryPlace(
                    widget.place.id,
                  ),
                )
              else if (stories.isEmpty)
                const _NoStoriesYet()
              else
                Column(
                  children: <Widget>[
                    for (final Story story in stories) ...<Widget>[
                      StoryCard(story: story),
                      const SizedBox(height: 12),
                    ],
                  ],
                ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Center(
          // heightFactor 1 keeps the bar as short as its button instead of
          // letting the Center grow and eat the whole screen.
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _writeEcho,
                icon: const Icon(Icons.edit_outlined, size: 20),
                label: const Text('Write an Echo'),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PlaceHeader extends StatelessWidget {
  const _PlaceHeader({required this.place});

  final Place place;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: AppColors.amber.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Icon(
                    iconForCategory(place.category),
                    color: AppColors.amber,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(place.name, style: text.titleLarge),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          _Pill(text: place.category.label),
                          _Pill(text: place.coordinates, isMuted: true),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text, this.isMuted = false});

  final String text;
  final bool isMuted;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: isMuted ? AppColors.charcoalLight : AppColors.amber,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: isMuted ? AppColors.textSecondary : AppColors.navyDeep,
        ),
      ),
    );
  }
}

class _OfficialInfoCard extends StatelessWidget {
  const _OfficialInfoCard({required this.place});

  final Place place;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final String? info = place.officialInfo;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(
                  Icons.info_outline,
                  size: 18,
                  color: AppColors.amber,
                ),
                const SizedBox(width: 8),
                Text('Official information', style: text.titleMedium),
              ],
            ),
            const SizedBox(height: 12),
            if (info == null)
              Text(
                'OpenStreetMap has no extra details for this place yet. '
                'The community stories below are the best source.',
                style: text.bodyMedium,
              )
            else
              Text(info, style: text.bodyLarge),
            const SizedBox(height: 12),
            Text(
              'Source: OpenStreetMap contributors, through the Overpass API.',
              style: text.bodySmall?.copyWith(color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

/// The opening lines of the Wikipedia article, with the credit Wikipedia asks
/// for underneath.
class _WikipediaSummaryCard extends StatelessWidget {
  const _WikipediaSummaryCard({required this.place});

  final Place place;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(Icons.menu_book, size: 18, color: AppColors.amber),
                const SizedBox(width: 8),
                Text('About this place', style: text.titleMedium),
              ],
            ),
            const SizedBox(height: 12),
            Text(place.summary!, style: text.bodyLarge),
            const SizedBox(height: 12),
            Text(
              'Source: the Wikipedia article "${place.articleTitle ?? place.name}" '
              '(CC BY-SA).',
              style: text.bodySmall?.copyWith(color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoStoriesYet extends StatelessWidget {
  const _NoStoriesYet();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: <Widget>[
            const Icon(
              Icons.auto_stories_outlined,
              size: 32,
              color: AppColors.textSecondary,
            ),
            const SizedBox(height: 12),
            Text(
              'No stories here yet',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              'Be the first to share a memory about this place.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}
