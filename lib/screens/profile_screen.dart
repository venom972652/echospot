import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/app_user.dart';
import '../models/place.dart';
import '../models/story.dart';
import '../providers/auth_provider.dart';
import '../providers/favorites_provider.dart';
import '../providers/notification_provider.dart';
import '../providers/story_provider.dart';
import '../utils/app_colors.dart';
import '../widgets/inline_error.dart';
import '../widgets/place_card.dart';
import '../widgets/section_header.dart';
import '../widgets/state_views.dart';
import '../widgets/story_card.dart';
import 'place_details_screen.dart';

/// Screen 5: My Profile.
///
/// Shows the signed in user, their stories, their favourite places and the
/// logout button.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _watchUserData();
      }
    });
  }

  /// Both lists are Firestore snapshot streams, so they stay live on their
  /// own; this only starts the listeners.
  void _watchUserData() {
    final AppUser? user = context.read<AuthProvider>().currentUser;
    if (user == null) {
      return;
    }
    context.read<StoryProvider>().watchUser(user.uid);
    context.read<FavoritesProvider>().watch(user.uid);
    context.read<NotificationProvider>().syncForUser(user);
  }

  Future<void> _refresh() async {
    final StoryProvider stories = context.read<StoryProvider>();
    final FavoritesProvider favorites = context.read<FavoritesProvider>();
    await stories.retryUser();
    await favorites.retry();
  }

  Future<void> _signOut() async {
    await context.read<AuthProvider>().signOut();
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Signed out.')),
    );
  }

  Future<void> _openPlace(Place place) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => PlaceDetailsScreen(place: place),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppUser? user = context.watch<AuthProvider>().currentUser;
    final StoryProvider storyProvider = context.watch<StoryProvider>();
    final FavoritesProvider favoritesProvider =
        context.watch<FavoritesProvider>();

    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('My Profile')),
        body: EmptyStateView(
          icon: Icons.person_off_outlined,
          title: 'Not signed in',
          message:
              'Sign in to see your stories and your favourite places. '
              'Firebase Authentication arrives in the next phase.',

        ),
      );
    }

    final List<Story> stories = storyProvider.myStories;
    final List<Place> favorites = favoritesProvider.favorites;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Profile'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Refresh',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: RefreshIndicator(
            color: AppColors.amber,
            backgroundColor: AppColors.charcoal,
            onRefresh: _refresh,
            child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: <Widget>[
              _UserCard(user: user),
              const SizedBox(height: 14),
              Row(
                children: <Widget>[
                  Expanded(
                    child: _StatCard(
                      label: 'Stories',
                      value: '${stories.length}',
                      icon: Icons.auto_stories_outlined,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _StatCard(
                      label: 'Favourites',
                      value: '${favorites.length}',
                      icon: Icons.favorite_border,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              const SectionHeader(title: 'My stories'),
              if (storyProvider.isLoadingMyStories)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Center(
                    child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                )
              else if (storyProvider.myStoriesError != null)
                InlineError(
                  message: storyProvider.myStoriesError!,
                  onRetry: () => context.read<StoryProvider>().retryUser(),
                )
              else if (stories.isEmpty)
                const _EmptySection(
                  icon: Icons.edit_note,
                  title: 'No stories yet',
                  message:
                      'Open a place from Discover and tap Write an Echo to '
                      'publish your first one.',
                )
              else
                Column(
                  children: <Widget>[
                    for (final Story story in stories) ...<Widget>[
                      StoryCard(story: story, showPlaceName: true),
                      const SizedBox(height: 12),
                    ],
                  ],
                ),
              const SizedBox(height: 12),
              const SectionHeader(title: 'Favourite places'),
              if (favoritesProvider.errorMessage != null)
                InlineError(
                  message: favoritesProvider.errorMessage!,
                  onRetry: () => context.read<FavoritesProvider>().retry(),
                )
              else if (favorites.isEmpty)
                const _EmptySection(
                  icon: Icons.bookmark_border,
                  title: 'Nothing saved yet',
                  message:
                      'Tap the heart on a place details page to keep it here.',
                )
              else
                Column(
                  children: <Widget>[
                    for (final Place place in favorites) ...<Widget>[
                      PlaceCard(
                        place: place,
                        onTap: () => _openPlace(place),
                        trailing: IconButton(
                          tooltip: 'Remove from favourites',
                          onPressed: () => context
                              .read<FavoritesProvider>()
                              .toggle(userId: user.uid, place: place),
                          icon: const Icon(
                            Icons.favorite,
                            color: AppColors.amber,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                  ],
                ),
              const SizedBox(height: 12),
              const SectionHeader(title: 'Notifications'),
              const _NotificationsCard(),
              const SizedBox(height: 24),
              OutlinedButton.icon(
                onPressed: _signOut,
                icon: const Icon(Icons.logout, size: 20),
                label: const Text('Log out'),
              ),
            ],
            ),
          ),
        ),
      ),
    );
  }
}

class _UserCard extends StatelessWidget {
  const _UserCard({required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: <Widget>[
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: AppColors.amber,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Center(
                child: Text(
                  user.initial,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navyDeep,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    user.username,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    user.email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(icon, color: AppColors.amber, size: 20),
            const SizedBox(height: 10),
            Text(value, style: text.headlineSmall),
            const SizedBox(height: 2),
            Text(
              label,
              style: text.bodySmall?.copyWith(color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptySection extends StatelessWidget {
  const _EmptySection({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: <Widget>[
            Icon(icon, color: AppColors.textSecondary, size: 26),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(title, style: text.titleMedium),
                  const SizedBox(height: 4),
                  Text(message, style: text.bodyMedium),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Turns push notifications on or off and shows the device token, which is the
/// value to paste into the Firebase console for a test message.
class _NotificationsCard extends StatelessWidget {
  const _NotificationsCard();

  @override
  Widget build(BuildContext context) {
    final NotificationProvider notifications = context
        .watch<NotificationProvider>();
    final TextTheme text = Theme.of(context).textTheme;
    final String? token = notifications.token;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(
                  Icons.notifications_active_outlined,
                  size: 20,
                  color: AppColors.amber,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('Push notifications', style: text.titleMedium),
                ),
                Switch(
                  value: notifications.isEnabled,
                  onChanged: notifications.isBusy
                      ? null
                      : (bool value) {
                          if (value) {
                            notifications.enable();
                          } else {
                            notifications.disable();
                          }
                        },
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              notifications.isEnabled
                  ? 'This phone is registered to receive EchoSpot messages.'
                  : 'Turn this on to let EchoSpot send a message to this phone.',
              style: text.bodySmall?.copyWith(color: AppColors.textSecondary),
            ),
            if (notifications.errorMessage != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                notifications.errorMessage!,
                style: text.bodySmall?.copyWith(
                  color: const Color(0xFFFFB4B4),
                ),
              ),
            ],
            if (token != null) ...<Widget>[
              const SizedBox(height: 14),
              Text(
                'Device token',
                style: text.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.charcoalLight,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.divider),
                      ),
                      child: SelectableText(
                        token,
                        maxLines: 3,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Copy token',
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: token));
                      if (!context.mounted) {
                        return;
                      }
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Token copied.')),
                      );
                    },
                    icon: const Icon(
                      Icons.copy_all_outlined,
                      size: 18,
                      color: AppColors.amber,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Paste this into the Firebase console under Cloud Messaging '
                'and Send test message.',
                style: text.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                  height: 1.35,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
