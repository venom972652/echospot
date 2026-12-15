import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/place.dart';
import '../providers/place_search_provider.dart';
import '../utils/app_colors.dart';
import 'place_card.dart';
import 'state_views.dart';

/// The place picker used by Create an Echo: search Overpass, pick a place.
///
/// Closes with the chosen [Place] as the result of the sheet.
class PlacePickerSheet extends StatefulWidget {
  const PlacePickerSheet({super.key});

  @override
  State<PlacePickerSheet> createState() => _PlacePickerSheetState();
}

class _PlacePickerSheetState extends State<PlacePickerSheet> {
  final TextEditingController _controller = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<PlaceSearchProvider>().loadInitial();
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final PlaceSearchProvider search = context.watch<PlaceSearchProvider>();

    return FractionallySizedBox(
      heightFactor: 0.9,
      child: Container(
        decoration: const BoxDecoration(
          color: AppColors.charcoal,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 8, 8),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'Choose a place',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close, size: 20),
                      tooltip: 'Close',
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: TextField(
                  controller: _controller,
                  onChanged: search.searchChanged,
                  style: const TextStyle(color: AppColors.textPrimary),
                  decoration: InputDecoration(
                    hintText: 'Search places in Alexandria',
                    hintStyle: const TextStyle(color: AppColors.textSecondary),
                    prefixIcon: const Icon(
                      Icons.search,
                      color: AppColors.textSecondary,
                      size: 22,
                    ),
                    suffixIcon: _controller.text.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close, size: 18),
                            color: AppColors.textSecondary,
                            onPressed: () {
                              _controller.clear();
                              search.searchChanged('');
                            },
                          ),
                    filled: true,
                    fillColor: AppColors.navy,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: AppColors.divider),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: AppColors.divider),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: AppColors.amber),
                    ),
                  ),
                ),
              ),
              Expanded(child: _buildBody(search)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(PlaceSearchProvider search) {
    if (search.isLoading && search.results.isEmpty) {
      return const Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }

    if (search.errorMessage != null && search.results.isEmpty) {
      return ErrorStateView(
        message: search.errorMessage!,
        onRetry: search.retry,
      );
    }

    if (search.results.isEmpty) {
      return EmptyStateView(
        icon: Icons.travel_explore,
        title: 'No places found',
        message: search.query.isEmpty
            ? 'Nothing came back from OpenStreetMap. Try Retry.'
            : 'Nothing matches "${search.query}". Try a shorter word.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: search.results.length,
      separatorBuilder: (BuildContext context, int index) =>
          const SizedBox(height: 10),
      itemBuilder: (BuildContext context, int index) {
        final Place place = search.results[index];
        return PlaceCard(
          place: place,
          onTap: () => Navigator.of(context).pop(place),
        );
      },
    );
  }
}
