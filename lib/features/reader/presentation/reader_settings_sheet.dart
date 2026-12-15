import 'package:material_ui/material_ui.dart';

import '../domain/comic_document.dart';
import '../domain/reader_layout.dart';

enum ReaderBackground { black, darkGrey, white }

enum ReaderSettingsAction {
  singlePage,
  continuousVertical,
  doublePage,
  setLeftToRight,
  setRightToLeft,
  toggleCoverFirst,
  rotate0,
  rotate90,
  rotate180,
  rotate270,
  toggleCrop,
  blackBackground,
  darkGreyBackground,
  whiteBackground,
  fitScreen,
  fitWidth,
  fitHeight,
  originalSize,
}

/// A grouped, scrollable settings surface so compact phone toolbars stay clear.
class ReaderSettingsSheet extends StatelessWidget {
  const ReaderSettingsSheet({
    super.key,
    required this.presentationMode,
    required this.direction,
    required this.coverFirst,
    required this.rotationQuarterTurns,
    required this.cropMargins,
    required this.background,
    required this.fitMode,
  });

  final ReaderPresentationMode presentationMode;
  final PageDirection direction;
  final bool coverFirst;
  final int rotationQuarterTurns;
  final bool cropMargins;
  final ReaderBackground background;
  final PageFitMode fitMode;

  static Future<ReaderSettingsAction?> show(
    BuildContext context, {
    required ReaderPresentationMode presentationMode,
    required PageDirection direction,
    required bool coverFirst,
    required int rotationQuarterTurns,
    required bool cropMargins,
    required ReaderBackground background,
    required PageFitMode fitMode,
  }) {
    return showModalBottomSheet<ReaderSettingsAction>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => FractionallySizedBox(
        heightFactor: 0.88,
        child: ReaderSettingsSheet(
          presentationMode: presentationMode,
          direction: direction,
          coverFirst: coverFirst,
          rotationQuarterTurns: rotationQuarterTurns,
          cropMargins: cropMargins,
          background: background,
          fitMode: fitMode,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        Text('Reader settings', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 16),
        _section(context, 'Reading mode', [
          _option(
            context,
            'Single page',
            ReaderSettingsAction.singlePage,
            selected: presentationMode == ReaderPresentationMode.singlePage,
          ),
          _option(
            context,
            'Continuous vertical',
            ReaderSettingsAction.continuousVertical,
            selected:
                presentationMode == ReaderPresentationMode.continuousVertical,
          ),
          _option(
            context,
            'Double-page spread',
            ReaderSettingsAction.doublePage,
            selected: presentationMode == ReaderPresentationMode.doublePage,
          ),
        ]),
        _section(context, 'Reading direction', [
          _option(
            context,
            'Left to right',
            ReaderSettingsAction.setLeftToRight,
            selected: direction == PageDirection.leftToRight,
          ),
          _option(
            context,
            'Right to left',
            ReaderSettingsAction.setRightToLeft,
            selected: direction == PageDirection.rightToLeft,
          ),
        ]),
        if (presentationMode == ReaderPresentationMode.doublePage)
          _section(context, 'Spread layout', [
            _option(
              context,
              'Cover-first spread',
              ReaderSettingsAction.toggleCoverFirst,
              selected: coverFirst,
            ),
          ]),
        _section(context, 'Page appearance', [
          _option(
            context,
            'Rotation: 0°',
            ReaderSettingsAction.rotate0,
            selected: rotationQuarterTurns == 0,
          ),
          _option(
            context,
            'Rotation: 90°',
            ReaderSettingsAction.rotate90,
            selected: rotationQuarterTurns == 1,
          ),
          _option(
            context,
            'Rotation: 180°',
            ReaderSettingsAction.rotate180,
            selected: rotationQuarterTurns == 2,
          ),
          _option(
            context,
            'Rotation: 270°',
            ReaderSettingsAction.rotate270,
            selected: rotationQuarterTurns == 3,
          ),
          _option(
            context,
            cropMargins ? 'Disable crop' : 'Crop to fill',
            ReaderSettingsAction.toggleCrop,
            selected: cropMargins,
          ),
        ]),
        _section(context, 'Background', [
          _option(
            context,
            'Black',
            ReaderSettingsAction.blackBackground,
            selected: background == ReaderBackground.black,
          ),
          _option(
            context,
            'Dark grey',
            ReaderSettingsAction.darkGreyBackground,
            selected: background == ReaderBackground.darkGrey,
          ),
          _option(
            context,
            'White',
            ReaderSettingsAction.whiteBackground,
            selected: background == ReaderBackground.white,
          ),
        ]),
        _section(context, 'Image fit', [
          _option(
            context,
            'Fit screen',
            ReaderSettingsAction.fitScreen,
            selected: fitMode == PageFitMode.fitScreen,
          ),
          _option(
            context,
            'Fit width',
            ReaderSettingsAction.fitWidth,
            selected: fitMode == PageFitMode.fitWidth,
          ),
          _option(
            context,
            'Fit height',
            ReaderSettingsAction.fitHeight,
            selected: fitMode == PageFitMode.fitHeight,
          ),
          _option(
            context,
            'Original size',
            ReaderSettingsAction.originalSize,
            selected: fitMode == PageFitMode.originalSize,
          ),
        ]),
      ],
    );
  }

  Widget _section(BuildContext context, String title, List<Widget> options) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Text(
              title,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ...options,
        ],
      ),
    );
  }

  Widget _option(
    BuildContext context,
    String label,
    ReaderSettingsAction action, {
    required bool selected,
  }) {
    return ListTile(
      dense: true,
      title: Text(label),
      selected: selected,
      trailing: selected ? const Icon(Icons.check, size: 20) : null,
      onTap: () => Navigator.of(context).pop(action),
    );
  }
}
