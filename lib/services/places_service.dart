import '../models/place.dart';
import 'nominatim_places_service.dart';
import 'overpass_service.dart';
import 'wikipedia_places_service.dart';

/// A friendly error for anything that stops every data source, so the screens
/// can show [message] directly to the user.
class PlacesException implements Exception {
  const PlacesException(this.message, {this.isBusy = false});

  final String message;
  final bool isBusy;

  @override
  String toString() => message;
}

/// What one load of the Discover list produced, and which source produced it.
class PlacesResult {
  const PlacesResult({
    required this.places,
    required this.source,
    this.fallbackNote,
  });

  final List<Place> places;
  final PlaceSource source;

  /// A plain sentence for the screen when a later source answered because an
  /// earlier one could not. Null when the first source answered.
  final String? fallbackNote;

  bool get isFallback => fallbackNote != null;
}

/// The one service the screens talk to.
///
/// The order is deliberate, because the donated Overpass servers are not
/// reliable enough to be first:
///
/// 1. Wikipedia GeoSearch - the main feed. Notable places near the centre, each
///    with a real photo, a short description and coordinates.
/// 2. Nominatim - when the user is searching for a name. Wikipedia lists what
///    is notable nearby, Nominatim finds a specific place by name.
/// 3. Overpass mirrors - richer OpenStreetMap data, tried last, and skipped the
///    moment one of them answers.
///
/// Each [Place] carries the [PlaceSource] that found it, so the screens can
/// credit the right source, and nothing is ever invented: when every source
/// fails the caller gets an exception and the screen shows its error state.
class PlacesService {
  PlacesService({
    WikipediaPlacesService? wikipedia,
    NominatimPlacesService? nominatim,
    OverpassService? overpass,
  }) : _wikipedia = wikipedia ?? WikipediaPlacesService(),
       _nominatim = nominatim ?? NominatimPlacesService(),
       _overpass = overpass ?? OverpassService();

  final WikipediaPlacesService _wikipedia;
  final NominatimPlacesService _nominatim;
  final OverpassService _overpass;

  List<Place> _lastSuccessful = <Place>[];
  PlaceSource? _lastSource;

  /// The most recent list that any source returned, so Discover can show it
  /// when the network is down.
  List<Place> get lastSuccessfulPlaces =>
      List<Place>.unmodifiable(_lastSuccessful);

  PlaceSource? get lastSource => _lastSource;

  bool get hasSavedPlaces => _lastSuccessful.isNotEmpty;

  /// Every endpoint that may be tried, in order, for the README and the report.
  List<String> get endpoints => <String>[
    WikipediaPlacesService.endpoint,
    NominatimPlacesService.endpoint,
    ...OverpassService.endpoints,
  ];

  /// Loads places, trying each source in turn.
  ///
  /// Throws a [PlacesException] naming what each source did when all of them
  /// fail.
  Future<PlacesResult> fetchPlaces({
    PlaceCategory? category,
    String search = '',
    bool forceRefresh = false,
  }) async {
    final bool hasSearch = search.trim().isNotEmpty;
    String? wikipediaProblem;

    try {
      final List<Place> places = await _wikipedia.fetchPlaces(
        category: category,
        search: search,
        forceRefresh: forceRefresh,
      );
      if (places.isNotEmpty) {
        _remember(places, PlaceSource.wikipedia);
        return PlacesResult(places: places, source: PlaceSource.wikipedia);
      }
    } on WikipediaPlacesException catch (error) {
      wikipediaProblem = '${error.reason}.';
    }

    String? nominatimProblem;
    if (hasSearch) {
      try {
        final List<Place> found = await _nominatim.search(search);
        if (found.isNotEmpty) {
          _remember(found, PlaceSource.nominatim);
          return PlacesResult(
            places: found,
            source: PlaceSource.nominatim,
            fallbackNote: wikipediaProblem == null
                ? 'Wikipedia had nothing named "${search.trim()}", so these '
                      'places come from the OpenStreetMap search.'
                : null,
          );
        }
      } on NominatimPlacesException catch (error) {
        nominatimProblem = '${error.reason}.';
      }
    }

    // Wikipedia answered and the filter or the search simply matched nothing.
    // That is an honest empty list, not a failure, so no error state.
    if (wikipediaProblem == null && (category != null || hasSearch)) {
      return const PlacesResult(
        places: <Place>[],
        source: PlaceSource.wikipedia,
      );
    }

    String? overpassProblem;
    try {
      final List<Place> places = await _overpass.fetchPlaces(
        category: category,
        search: search,
        forceRefresh: forceRefresh,
      );
      if (places.isNotEmpty) {
        _remember(places, PlaceSource.overpass);
        return PlacesResult(
          places: places,
          source: PlaceSource.overpass,
          fallbackNote: 'Wikipedia is not answering, so these places come '
              'from OpenStreetMap.',
        );
      }
      overpassProblem = 'OpenStreetMap found no places nearby.';
    } on OverpassException catch (error) {
      overpassProblem = _reasonForOverpass(error);
    }

    // Wikipedia answered with an empty list and there was no filter to blame:
    // still an honest empty list rather than an error.
    if (wikipediaProblem == null) {
      return const PlacesResult(
        places: <Place>[],
        source: PlaceSource.wikipedia,
      );
    }

    final StringBuffer message = StringBuffer('Could not load places. ')
      ..write(wikipediaProblem)
      ..write(' ')
      ..write(overpassProblem);
    if (nominatimProblem != null) {
      message
        ..write(' ')
        ..write(nominatimProblem);
    }
    message.write(' Tap Retry in a moment.');
    throw PlacesException(message.toString(), isBusy: true);
  }

  void _remember(List<Place> places, PlaceSource source) {
    _lastSuccessful = places;
    _lastSource = source;
  }

  String _reasonForOverpass(OverpassException error) {
    if (error.message.startsWith('No internet')) {
      return 'OpenStreetMap could not be reached from this network.';
    }
    if (error.message.startsWith('The places service took too long')) {
      return 'OpenStreetMap took too long to answer.';
    }
    if (error.isBusy) {
      return 'The OpenStreetMap mirrors are busy right now.';
    }
    return 'OpenStreetMap did not answer.';
  }
}
