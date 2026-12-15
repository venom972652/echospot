import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/place.dart';
import '../providers/discover_provider.dart';
import '../utils/app_colors.dart';
import '../widgets/category_filter_bar.dart';
import '../widgets/mystery_spot_dialog.dart';
import '../widgets/place_card.dart';
import '../widgets/search_field.dart';
import '../widgets/skeleton_list.dart';
import '../widgets/state_views.dart';
import 'place_details_screen.dart';

/// Screen 2: Discover.
///
/// Shows real places from the Overpass API with a category filter, a search
/// box, loading skeletons, an empty state, an error state with Retry, and the
/// Mystery Spot button.
class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({super.key});

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<DiscoverProvider>().load();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openDetails(Place place) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => PlaceDetailsScreen(place: place),
      ),
    );
  }

  Future<void> _openMysterySpot() async {
    final DiscoverProvider provider = context.read<DiscoverProvider>();
    final List<Place> places = provider.places;

    if (places.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Load some places first, then try Mystery Spot.'),
        ),
      );
      return;
    }

    final Place? chosen = await showDialog<Place>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) => MysterySpotDialog(places: places),
    );

    if (!mounted || chosen == null) {
      return;
    }
    await _openDetails(chosen);
  }

  @override
  Widget build(BuildContext context) {
    final DiscoverProvider provider = context.watch<DiscoverProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Discover'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Reload places',
            onPressed: provider.isLoading
                ? null
                : () => provider.load(forceRefresh: true),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openMysterySpot,
        backgroundColor: AppColors.amber,
        foregroundColor: AppColors.navyDeep,
        icon: const Icon(Icons.shuffle),
        label: const Text(
          'Mystery Spot',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: SearchField(
              controller: _searchController,
              onChanged: provider.searchChanged,
              onClear: () {
                _searchController.clear();
                provider.clearSearch();
              },
            ),
          ),
          CategoryFilterBar(
            selected: provider.category,
            onSelected: provider.selectCategory,
          ),
          if (provider.showingSavedResults)
            _SavedResultsBanner(onDismiss: provider.dismissError),
          if (provider.isFromFallback &&
              provider.hasPlaces &&
              provider.fallbackNote != null)
            _SourceBanner(note: provider.fallbackNote!),
          const SizedBox(height: 8),
          Expanded(child: _buildBody(provider)),
          _AttributionFooter(source: provider.source),
        ],
      ),
    );
  }

  Widget _buildBody(DiscoverProvider provider) {
    if (provider.isLoading && !provider.hasPlaces) {
      return const SkeletonList();
    }

    if (provider.errorMessage != null &&
        !provider.hasPlaces &&
        !provider.showingSavedResults) {
      return ErrorStateView(
        message: provider.errorMessage!,
        onRetry: () => provider.load(forceRefresh: true),
      );
    }

    if (provider.places.isEmpty) {
      return EmptyStateView(
        icon: Icons.travel_explore,
        title: 'No places found',
        message: provider.search.isEmpty
            ? 'Nothing came back for this category. Try another one, or reload.'
            : 'Nothing matches "${provider.search}". Try a shorter word.',
        action: FilledButton.icon(
          onPressed: () => provider.load(forceRefresh: true),
          icon: const Icon(Icons.refresh, size: 20),
          label: const Text('Reload'),
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.amber,
      backgroundColor: AppColors.charcoal,
      onRefresh: () => provider.load(forceRefresh: true),
      // The grid decides the column count from the width, so a phone shows one
      // column and a tablet or a landscape phone shows two, without a fixed
      // number of columns anywhere in the code.
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double horizontalPadding = constraints.maxWidth > 900
              ? 32
              : 16;
          // A grid tile needs a height, and the text inside it grows with the
          // system font size, so the height follows the text scale instead of
          // being a number that only fits the default one.
          final double textScale = MediaQuery.textScalerOf(context).scale(1.0);
          final double tileHeight = 96 + 40 * textScale;
          return GridView.builder(
            padding: EdgeInsets.fromLTRB(horizontalPadding, 8, horizontalPadding, 120),
            physics: const AlwaysScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 480,
              mainAxisExtent: tileHeight,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
            ),
            itemCount: provider.places.length,
            itemBuilder: (BuildContext context, int index) {
              final Place place = provider.places[index];
              return PlaceCard(place: place, onTap: () => _openDetails(place));
            },
          );
        },
      ),
    );
  }
}

/// Each source must be credited wherever its data is shown.
class _AttributionFooter extends StatelessWidget {
  const _AttributionFooter({this.source});

  final PlaceSource? source;

  @override
  Widget build(BuildContext context) {
    final String text = source == PlaceSource.wikipedia
        ? 'Places from Wikipedia articles near Alexandria (CC BY-SA). '
              'Photos from Wikipedia.'
        : 'Places from OpenStreetMap contributors, through the Overpass API. '
              'Photos from Wikipedia.';
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 4),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: AppColors.textSecondary,
            fontSize: 11,
          ),
        ),
      ),
    );
  }
}

/// Says plainly that the list came from the second source, and why.
class _SourceBanner extends StatelessWidget {
  const _SourceBanner({required this.note});

  final String note;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: AppColors.amber.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.amber.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Icon(Icons.public, color: AppColors.amber, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              note,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppColors.amber,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SavedResultsBanner extends StatelessWidget {
  const _SavedResultsBanner({required this.onDismiss});

  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
      decoration: BoxDecoration(
        color: AppColors.amber.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.amber.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Icon(Icons.wifi_off, color: AppColors.amber, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Offline: showing the places saved from your last visit.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppColors.amber,
                height: 1.35,
              ),
            ),
          ),
          IconButton(
            onPressed: onDismiss,
            icon: const Icon(Icons.close, size: 18),
            color: AppColors.amber,
            tooltip: 'Dismiss',
          ),
        ],
      ),
    );
  }
}
