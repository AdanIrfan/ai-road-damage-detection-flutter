import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/platform/location_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../data/models/report.dart';
import 'report_indicators.dart';
import 'ui.dart';

/// OpenStreetMap tiles, as recommended by the OSM tile usage policy (the a/b/c subdomains are
/// legacy). Native apps identify themselves with a User-Agent; the web build sends the page's
/// Referer (index.html keeps a `strict-origin-when-cross-origin` referrer policy).
const osmTileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
const osmMaxZoom = 19.0;
const _userAgentPackage = 'org.roadwatch.road_watch';
const _worldCenter = LatLng(20, 0);
const _pickedZoom = 17.0;

LatLng toLatLng(LatLngValue v) => LatLng(v.latitude, v.longitude);

TileLayer _tiles({ValueChanged<Object>? onError}) => TileLayer(
  urlTemplate: osmTileUrl,
  maxNativeZoom: 19,
  maxZoom: osmMaxZoom,
  userAgentPackageName: _userAgentPackage,
  errorTileCallback: onError == null ? null : (tile, error, stack) => onError(error),
);

/// "© OpenStreetMap contributors" (required attribution), linking to the copyright page.
class _Attribution extends StatelessWidget {
  const _Attribution();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.bottomRight,
      child: Material(
        color: Palette.white.withValues(alpha: 0.85),
        child: InkWell(
          onTap: () => launchUrl(Uri.parse('https://www.openstreetmap.org/copyright')),
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            child: Text('© OpenStreetMap contributors', style: TextStyle(fontSize: 11, color: Palette.ink600)),
          ),
        ),
      ),
    );
  }
}

/// A second point to compare with (admins: the photo's EXIF position).
class ComparisonPoint {
  const ComparisonPoint(this.point, this.label);
  final LatLngValue point;
  final String label;
}

/// OpenStreetMap map showing one location; optionally lets the user pick it by tapping.
class LocationMap extends StatefulWidget {
  const LocationMap({super.key, required this.value, this.onChanged, this.accuracyMeters, this.comparison, this.height = 288, this.rounded = true});

  final LatLngValue? value;

  /// When given, the map is editable: tapping places the marker.
  final ValueChanged<LatLngValue>? onChanged;

  /// Draws the GPS accuracy circle (live camera).
  final double? accuracyMeters;
  final ComparisonPoint? comparison;
  final double height;
  final bool rounded;

  @override
  State<LocationMap> createState() => _LocationMapState();
}

class _LocationMapState extends State<LocationMap> {
  final _controller = MapController();
  bool _tilesFailed = false;
  bool _locating = false;
  String? _locateError;

  bool get _editable => widget.onChanged != null;

  @override
  void didUpdateWidget(covariant LocationMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final v = widget.value;
    if (v != null && v != oldWidget.value && !_editable) {
      _controller.move(toLatLng(v), _pickedZoom);
    }
  }

  Future<void> _goToMyLocation() async {
    setState(() {
      _locating = true;
      _locateError = null;
    });
    try {
      final reading = await const LocationService().current();
      // Only moves the map; the citizen still taps the exact spot of the damage.
      _controller.move(LatLng(reading.latitude, reading.longitude), _pickedZoom);
    } catch (_) {
      _locateError = 'Could not get your location. Move the map and tap the place instead.';
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    final v = widget.value;
    final map = FlutterMap(
      mapController: _controller,
      options: MapOptions(
        initialCenter: v == null ? _worldCenter : toLatLng(v),
        initialZoom: v == null ? 2 : _pickedZoom,
        maxZoom: osmMaxZoom,
        interactionOptions: InteractionOptions(
          flags: _editable ? InteractiveFlag.all & ~InteractiveFlag.rotate : InteractiveFlag.all & ~InteractiveFlag.rotate & ~InteractiveFlag.scrollWheelZoom,
        ),
        onTap: _editable ? (_, point) => widget.onChanged!(LatLngValue(point.latitude, point.longitude.wrapLongitude())) : null,
      ),
      children: [
        _tiles(
          onError: (_) {
            if (!_tilesFailed && mounted) setState(() => _tilesFailed = true);
          },
        ),
        if (v != null && widget.accuracyMeters != null)
          CircleLayer(
            circles: [
              CircleMarker(
                point: toLatLng(v),
                radius: widget.accuracyMeters!,
                useRadiusInMeter: true,
                color: Palette.cobalt600.withValues(alpha: 0.1),
                borderColor: Palette.cobalt600,
                borderStrokeWidth: 1,
              ),
            ],
          ),
        if (widget.comparison != null)
          MarkerLayer(
            markers: [
              Marker(
                point: toLatLng(widget.comparison!.point),
                width: 20,
                height: 20,
                child: Tooltip(
                  message: widget.comparison!.label,
                  child: Semantics(
                    label: widget.comparison!.label,
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFFF87171).withValues(alpha: 0.85),
                        border: Border.all(color: const Color(0xFFDC2626), width: 2),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        if (v != null)
          MarkerLayer(
            markers: [
              Marker(
                point: toLatLng(v),
                width: 36,
                height: 36,
                alignment: Alignment.topCenter,
                child: Semantics(
                  label: 'Selected location',
                  child: const Icon(Icons.location_on, size: 36, color: Palette.cobalt600),
                ),
              ),
            ],
          ),
        const _Attribution(),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          height: widget.height,
          clipBehavior: Clip.antiAlias,
          decoration: widget.rounded
              ? BoxDecoration(
                  border: Border.all(color: c.border),
                  borderRadius: BorderRadius.circular(Radii.sm),
                )
              : const BoxDecoration(),
          child: map,
        ),
        if (_tilesFailed)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Some map tiles could not be loaded from OpenStreetMap (no internet connection, or the tile server is blocked). '
              'The location marker is still correct.',
              style: TextStyle(fontSize: 13, color: c.warning),
            ),
          ),
        if (_editable)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                Text(
                  v == null ? 'Tap the map where the damage is.' : 'Selected: ${v.latitude.toStringAsFixed(5)}, ${v.longitude.toStringAsFixed(5)}',
                  style: TextStyle(fontSize: 14, color: c.textMuted),
                ),
                AppButton(
                  label: 'Go to my location',
                  icon: LucideIcons.locateFixed,
                  variant: ButtonVariant.secondary,
                  size: ButtonSize.sm,
                  loading: _locating,
                  onPressed: _goToMyLocation,
                ),
              ],
            ),
          ),
        if (_locateError != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(_locateError!, style: TextStyle(fontSize: 13, color: c.warning)),
          ),
      ],
    );
  }
}

extension on double {
  /// Keeps a tapped longitude in -180…180 when the map was panned around the world.
  double wrapLongitude() => ((this + 180) % 360 + 360) % 360 - 180;
}

/// A report on the overview map. The caller decides which reports the current user may see (the
/// backend enforces it); the map only draws what it is given.
class MapPoint {
  const MapPoint({required this.id, required this.location, required this.severity, required this.title, required this.subtitle, required this.onOpen});

  final String id;
  final LatLngValue location;
  final SeverityLevel? severity;
  final String title;
  final String subtitle;
  final VoidCallback onOpen;
}

/// Many reports on one map. Bigger markers for higher severity, so it never relies on colour
/// alone. Tapping a marker shows a card with "Open".
class ReportsOverviewMap extends StatefulWidget {
  const ReportsOverviewMap({super.key, required this.points, this.height = 448});

  final List<MapPoint> points;
  final double height;

  @override
  State<ReportsOverviewMap> createState() => _ReportsOverviewMapState();
}

class _ReportsOverviewMapState extends State<ReportsOverviewMap> {
  final _controller = MapController();
  MapPoint? _selected;
  bool _ready = false;

  @override
  void didUpdateWidget(covariant ReportsOverviewMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldKey = oldWidget.points.map((p) => p.id).join(',');
    final newKey = widget.points.map((p) => p.id).join(',');
    if (oldKey != newKey) {
      _selected = null;
      if (_ready) _fit();
    }
  }

  void _fit() {
    if (widget.points.isEmpty) return;
    if (widget.points.length == 1) {
      _controller.move(toLatLng(widget.points.first.location), 15);
      return;
    }
    _controller.fitCamera(
      CameraFit.coordinates(coordinates: [for (final p in widget.points) toLatLng(p.location)], padding: const EdgeInsets.all(40), maxZoom: 16),
    );
  }

  double _radius(SeverityLevel? s) => switch (s) {
    SeverityLevel.HIGH => 11,
    SeverityLevel.MEDIUM => 9,
    SeverityLevel.LOW => 7,
    null => 7,
  };

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    final first = widget.points.isEmpty ? null : widget.points.first;
    return SizedBox(
      height: widget.height,
      child: Stack(
        children: [
          FlutterMap(
            mapController: _controller,
            options: MapOptions(
              initialCenter: first == null ? _worldCenter : toLatLng(first.location),
              initialZoom: first == null ? 2 : 13,
              maxZoom: osmMaxZoom,
              interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
              onMapReady: () {
                _ready = true;
                _fit();
              },
              onTap: (_, _) => setState(() => _selected = null),
            ),
            children: [
              _tiles(),
              MarkerLayer(
                markers: [
                  for (final p in widget.points)
                    Marker(
                      point: toLatLng(p.location),
                      width: 36,
                      height: 36,
                      child: Semantics(
                        button: true,
                        label: '${p.title}. ${p.subtitle}',
                        child: GestureDetector(
                          onTap: () => setState(() => _selected = p),
                          child: Center(
                            child: Container(
                              width: _radius(p.severity) * 2,
                              height: _radius(p.severity) * 2,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: p.severity == null ? Palette.white : severityColor(p.severity!),
                                border: Border.all(color: p.severity == null ? Palette.ink500 : Palette.white, width: p.severity == null ? 3 : 2.5),
                                boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 3)],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const _Attribution(),
            ],
          ),
          if (_selected != null)
            Positioned(
              left: 12,
              right: 12,
              bottom: 28,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 360),
                  child: Material(
                    color: c.surface,
                    elevation: 4,
                    borderRadius: BorderRadius.circular(Radii.lg),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(_selected!.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                                Text(_selected!.subtitle, style: TextStyle(fontSize: 12, color: c.textMuted)),
                              ],
                            ),
                          ),
                          AppButton(label: 'Open', size: ButtonSize.sm, onPressed: _selected!.onOpen),
                          IconButton(
                            tooltip: 'Close',
                            onPressed: () => setState(() => _selected = null),
                            icon: Icon(LucideIcons.x, size: 18, color: c.textMuted),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
