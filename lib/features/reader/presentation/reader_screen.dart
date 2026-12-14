import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../library/data/comic_shelf_database.dart';
import '../../library/presentation/library_providers.dart';
import '../domain/comic_document.dart';
import '../domain/reader_session_controller.dart';
import '../domain/reader_layout.dart';
import '../domain/reader_bookmark.dart';
import 'reader_providers.dart';

enum _ReaderBackground { black, darkGrey, white }

class ReaderScreen extends ConsumerStatefulWidget {
  const ReaderScreen({super.key, required this.comicId});
  final String comicId;
  @override
  ConsumerState<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends ConsumerState<ReaderScreen>
    with WidgetsBindingObserver {
  ComicDocument? _document;
  ReaderSessionController? _session;
  PageController? _pageController;
  final ScrollController _verticalController = ScrollController();
  ReaderPresentationMode _presentationMode = ReaderPresentationMode.singlePage;
  bool _coverFirst = true;
  List<ReaderBookmark> _bookmarks = const [];
  int _rotationQuarterTurns = 0;
  bool _cropMargins = false;
  _ReaderBackground _readerBackground = _ReaderBackground.black;

  Color get _backgroundColor => switch (_readerBackground) {
    _ReaderBackground.black => Colors.black,
    _ReaderBackground.darkGrey => const Color(0xFF242424),
    _ReaderBackground.white => Colors.white,
  };

  List<ReaderPageGroup> get _pageGroups {
    final document = _document;
    if (document == null) return const [];
    return buildReaderPageGroups(
      pageCount: document.pageCount,
      mode: _presentationMode,
      coverFirst: _coverFirst,
      doublePageIndices: {
        for (final page in document.pages)
          if (page.doublePage) page.pageIndex,
      },
    );
  }

  Future<ComicShelfDatabase>? _databaseFuture;
  Timer? _progressTimer;
  String? _readSessionId;
  DateTime? _readSessionStartedAt;
  int? _readSessionStartPage;
  bool _startingReadSession = false;
  bool _isAppPaused = false;
  Object? _openError;
  bool _opening = true;
  bool _relinking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _verticalController.addListener(_onVerticalScroll);
    _databaseFuture = ref.read(comicShelfDatabaseProvider.future);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _openDocument();
  }

  Future<void> _openDocument() async {
    setState(() {
      _opening = true;
      _openError = null;
    });
    try {
      final document = await ref
          .read(comicDocumentRepositoryProvider)
          .open(widget.comicId);
      final database = await _databaseFuture!;
      final progress = await database.getReaderProgress(widget.comicId);
      final bookmarks = await database.getReaderBookmarks(widget.comicId);
      final modeValue = await database.getLibraryPreference('reader.mode');
      final directionValue = await database.getLibraryPreference(
        'reader.direction',
      );
      final fitValue = await database.getLibraryPreference('reader.fit');
      final coverValue = await database.getLibraryPreference(
        'reader.coverFirst',
      );
      final cropValue = await database.getLibraryPreference('reader.crop');
      final rotationValue = await database.getLibraryPreference(
        'reader.rotation',
      );
      final backgroundValue = await database.getLibraryPreference(
        'reader.background',
      );
      if (!mounted) {
        await document.close();
        return;
      }
      final mode = ReaderPresentationMode.values.firstWhere(
        (value) => value.name == modeValue,
        orElse: () => ReaderPresentationMode.singlePage,
      );
      final direction = PageDirection.values.firstWhere(
        (value) => value.name == directionValue,
        orElse: () => PageDirection.leftToRight,
      );
      final fitMode = PageFitMode.values.firstWhere(
        (value) => value.name == fitValue,
        orElse: () => PageFitMode.fitScreen,
      );
      final session = ReaderSessionController(
        pageCount: document.pageCount,
        initialPageIndex: progress.currentPageIndex,
        direction: direction,
        fitMode: fitMode,
      );
      _presentationMode = mode;
      _coverFirst = coverValue != 'false';
      _cropMargins = cropValue == 'true';
      _rotationQuarterTurns =
          int.tryParse(rotationValue ?? '')?.clamp(0, 3) ?? 0;
      _readerBackground = _ReaderBackground.values.firstWhere(
        (value) => value.name == backgroundValue,
        orElse: () => _ReaderBackground.black,
      );
      final groups = buildReaderPageGroups(
        pageCount: document.pageCount,
        mode: mode,
        coverFirst: _coverFirst,
        doublePageIndices: {
          for (final page in document.pages)
            if (page.doublePage) page.pageIndex,
        },
      );
      final groupIndex = readerPageGroupIndexForPage(
        groups,
        session.currentPageIndex,
      );
      _pageController?.dispose();
      setState(() {
        _document = document;
        _session = session;
        _bookmarks = bookmarks;
        _pageController = mode == ReaderPresentationMode.continuousVertical
            ? null
            : PageController(
                initialPage: groupIndex < 0 ? 0 : groupIndex,
                keepPage: false,
              );
        _opening = false;
      });
      unawaited(_saveReaderPreferences());
      unawaited(_startReadSession(database, session.currentPageIndex));
      if (mode == ReaderPresentationMode.continuousVertical) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _verticalController.hasClients) {
            _verticalController.jumpTo(
              session.currentPageIndex *
                  _verticalController.position.viewportDimension,
            );
          }
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _openError = error;
          _opening = false;
        });
      }
    }
  }

  Future<void> _relinkDocument() async {
    if (_relinking) return;
    setState(() => _relinking = true);
    try {
      await ref.read(comicDocumentRepositoryProvider).relink(widget.comicId);
      if (mounted) await _openDocument();
    } catch (error) {
      if (mounted) {
        setState(() {
          _openError = error;
          _opening = false;
        });
      }
    } finally {
      if (mounted) setState(() => _relinking = false);
    }
  }

  Future<void> _saveReaderPreferences() async {
    final database = await _databaseFuture!;
    await database.saveLibraryPreference('reader.mode', _presentationMode.name);
    await database.saveLibraryPreference(
      'reader.direction',
      _session!.direction.name,
    );
    await database.saveLibraryPreference('reader.fit', _session!.fitMode.name);
    await database.saveLibraryPreference('reader.coverFirst', '$_coverFirst');
    await database.saveLibraryPreference('reader.crop', '$_cropMargins');
    await database.saveLibraryPreference(
      'reader.rotation',
      '$_rotationQuarterTurns',
    );
    await database.saveLibraryPreference(
      'reader.background',
      _readerBackground.name,
    );
  }

  void _setFitMode(PageFitMode mode) {
    final session = _session;
    if (session == null) return;
    setState(() => session.fitMode = mode);
    unawaited(_saveReaderPreferences());
  }

  Future<void> _addBookmark() async {
    final session = _session;
    if (session == null) return;
    final pageIndex = session.currentPageIndex;
    final database = await _databaseFuture!;
    final id = '${widget.comicId}-$pageIndex';
    await database.addReaderBookmark(
      id: id,
      comicId: widget.comicId,
      pageIndex: pageIndex,
      label: 'Page ${pageIndex + 1}',
    );
    final bookmarks = await database.getReaderBookmarks(widget.comicId);
    if (mounted) setState(() => _bookmarks = bookmarks);
  }

  Future<void> _removeBookmark(ReaderBookmark bookmark) async {
    final database = await _databaseFuture!;
    await database.deleteReaderBookmark(bookmark.id);
    final bookmarks = await database.getReaderBookmarks(widget.comicId);
    if (mounted) setState(() => _bookmarks = bookmarks);
  }

  Future<void> _showBookmarks() async {
    final selected = await showDialog<ReaderBookmark>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Bookmarks'),
        content: SizedBox(
          width: 360,
          child: _bookmarks.isEmpty
              ? const Text('No bookmarks yet.')
              : ListView(
                  shrinkWrap: true,
                  children: [
                    for (final bookmark in _bookmarks)
                      ListTile(
                        title: Text(bookmark.label),
                        subtitle: Text('Page ${bookmark.pageIndex + 1}'),
                        onTap: () => Navigator.pop(dialogContext, bookmark),
                        trailing: IconButton(
                          tooltip: 'Remove bookmark',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () async {
                            await _removeBookmark(bookmark);
                            if (dialogContext.mounted) {
                              Navigator.pop(dialogContext);
                            }
                          },
                        ),
                      ),
                  ],
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
    if (selected != null && mounted) _goToPage(selected.pageIndex);
  }

  void _scheduleProgressSave() {
    _progressTimer?.cancel();
    _progressTimer = Timer(const Duration(milliseconds: 500), _saveProgress);
  }

  Future<void> _saveProgress() async {
    final session = _session;
    if (session == null) return;
    try {
      final database = await _databaseFuture!;
      await database.saveReaderProgress(
        comicId: widget.comicId,
        currentPageIndex: session.currentPageIndex,
        pageCount: session.pageCount,
      );
    } catch (_) {
      // A transient write failure must not interrupt page navigation.
    }
  }

  Future<void> _startReadSession(
    ComicShelfDatabase database,
    int startPage,
  ) async {
    if (_readSessionId != null ||
        _startingReadSession ||
        _isAppPaused ||
        _session == null) {
      return;
    }
    _startingReadSession = true;
    try {
      final issueId = await database.getUniqueIssueIdForLocalComic(
        widget.comicId,
      );
      if (issueId == null || _isAppPaused) return;
      final startedAt = DateTime.now();
      final id = '${widget.comicId}-${startedAt.microsecondsSinceEpoch}';
      await database.startReadSession(
        id: id,
        issueId: issueId,
        startedAt: startedAt,
        startPage: startPage,
      );
      if (!mounted || _isAppPaused) {
        await database.finishReadSession(
          id: id,
          endedAt: DateTime.now(),
          endPage: startPage,
          durationSeconds: 0,
        );
        return;
      }
      _readSessionId = id;
      _readSessionStartedAt = startedAt;
      _readSessionStartPage = startPage;
    } catch (_) {
      // Session history is optional and must never interrupt reading.
    } finally {
      _startingReadSession = false;
    }
  }

  Future<void> _finishReadSession() async {
    final id = _readSessionId;
    final startedAt = _readSessionStartedAt;
    if (id == null || startedAt == null) return;
    final endPage = _session?.currentPageIndex ?? _readSessionStartPage ?? 0;
    _readSessionId = null;
    _readSessionStartedAt = null;
    _readSessionStartPage = null;
    try {
      final database = await _databaseFuture!;
      final endedAt = DateTime.now();
      await database.finishReadSession(
        id: id,
        endedAt: endedAt,
        endPage: endPage,
        durationSeconds: endedAt.difference(startedAt).inSeconds,
      );
    } catch (_) {
      // A failed history write must not interrupt closing or backgrounding.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _progressTimer?.cancel();
      unawaited(_saveProgress());
    }
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _isAppPaused = true;
      unawaited(_finishReadSession());
    } else if (state == AppLifecycleState.resumed && _session != null) {
      _isAppPaused = false;
      unawaited(
        _databaseFuture!.then(
          (database) => _startReadSession(
            database,
            _session!.currentPageIndex,
          ),
        ),
      );
    }
  }

  void _goToPage(int index) {
    final session = _session;
    if (session == null) return;
    session.goTo(index);
    if (_presentationMode == ReaderPresentationMode.continuousVertical) {
      if (_verticalController.hasClients) {
        final height = _verticalController.position.viewportDimension;
        _verticalController.jumpTo(index * height);
      }
    } else {
      final groupIndex = readerPageGroupIndexForPage(
        _pageGroups,
        session.currentPageIndex,
      );
      if (groupIndex >= 0) _pageController?.jumpToPage(groupIndex);
    }
    _scheduleProgressSave();
    setState(() {});
  }

  void _nextPage() {
    final session = _session;
    if (session == null || !session.canGoNext) return;
    if (_presentationMode == ReaderPresentationMode.doublePage) {
      final groupIndex = readerPageGroupIndexForPage(
        _pageGroups,
        session.currentPageIndex,
      );
      if (groupIndex >= 0 && groupIndex + 1 < _pageGroups.length) {
        _goToPage(_pageGroups[groupIndex + 1].pageIndices.first);
        return;
      }
    }
    _goToPage(session.currentPageIndex + 1);
  }

  void _previousPage() {
    final session = _session;
    if (session == null || !session.canGoPrevious) return;
    if (_presentationMode == ReaderPresentationMode.doublePage) {
      final groupIndex = readerPageGroupIndexForPage(
        _pageGroups,
        session.currentPageIndex,
      );
      if (groupIndex > 0) {
        _goToPage(_pageGroups[groupIndex - 1].pageIndices.first);
        return;
      }
    }
    _goToPage(session.currentPageIndex - 1);
  }

  void _onVerticalScroll() {
    if (_presentationMode != ReaderPresentationMode.continuousVertical ||
        !_verticalController.hasClients) {
      return;
    }
    final session = _session;
    if (session == null) return;
    final position = _verticalController.position;
    if (position.viewportDimension <= 0) return;
    final page = (position.pixels / position.viewportDimension).round();
    if (page != session.currentPageIndex) {
      session.goTo(page);
      _scheduleProgressSave();
      if (mounted) setState(() {});
    }
  }

  void _setPresentationMode(ReaderPresentationMode mode) {
    if (_presentationMode == mode) return;
    final session = _session;
    final document = _document;
    if (session == null || document == null) return;
    final currentPage = session.currentPageIndex;
    setState(() {
      _presentationMode = mode;
      _pageController?.dispose();
      _pageController = null;
      if (mode != ReaderPresentationMode.continuousVertical) {
        final groups = buildReaderPageGroups(
          pageCount: session.pageCount,
          mode: mode,
          coverFirst: _coverFirst,
          doublePageIndices: {
            for (final page in document.pages)
              if (page.doublePage) page.pageIndex,
          },
        );
        final groupIndex = readerPageGroupIndexForPage(groups, currentPage);
        _pageController = PageController(
          initialPage: groupIndex < 0 ? 0 : groupIndex,
          keepPage: false,
        );
      }
    });
    if (mode == ReaderPresentationMode.continuousVertical) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_verticalController.hasClients) {
          _verticalController.jumpTo(
            currentPage * _verticalController.position.viewportDimension,
          );
        }
      });
    }
  }

  void _toggleDirection() {
    final session = _session;
    if (session == null) return;
    session.toggleDirection();
    unawaited(_saveReaderPreferences());
    if (_presentationMode != ReaderPresentationMode.continuousVertical) {
      final groupIndex = readerPageGroupIndexForPage(
        _pageGroups,
        session.currentPageIndex,
      );
      _pageController?.dispose();
      _pageController = PageController(
        initialPage: groupIndex < 0 ? 0 : groupIndex,
        keepPage: false,
      );
    }
    setState(() {});
  }

  void _handlePageTap(TapUpDetails details, double width) {
    final session = _session;
    if (session == null) return;
    final action = readerTapActionForPosition(
      x: details.localPosition.dx,
      width: width,
      direction: session.direction,
    );
    switch (action) {
      case ReaderTapAction.previousPage:
        _previousPage();
        break;
      case ReaderTapAction.nextPage:
        _nextPage();
        break;
      case ReaderTapAction.toggleControls:
        setState(session.toggleControls);
        break;
    }
  }

  BoxFit _boxFit(PageFitMode mode) => switch (mode) {
    PageFitMode.fitScreen => BoxFit.contain,
    PageFitMode.fitWidth => BoxFit.fitWidth,
    PageFitMode.fitHeight => BoxFit.fitHeight,
    PageFitMode.originalSize => BoxFit.none,
  };

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _progressTimer?.cancel();
    unawaited(_saveProgress());
    unawaited(_finishReadSession());
    unawaited(_document?.close() ?? Future<void>.value());
    _pageController?.dispose();
    _verticalController.removeListener(_onVerticalScroll);
    _verticalController.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final document = _document;
    final session = _session;
    if (_opening) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(child: CircularProgressIndicator(color: Colors.white)),
      );
    }
    if (_openError != null || document == null || session == null) {
      final message = _openError is FormatException
          ? (_openError as FormatException).message
          : 'The original comic file is unavailable. Its permission may have been revoked or the file may have moved.';
      return Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          title: const Text('Unable to open comic'),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.broken_image_outlined,
                    color: Colors.white70,
                    size: 48,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white),
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: _relinking ? null : _relinkDocument,
                    icon: _relinking
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.folder_open),
                    label: const Text('Locate original comic'),
                  ),
                  TextButton(
                    onPressed: () => context.pop(),
                    child: const Text('Back to library'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final media = MediaQuery.of(context);
          final targetWidth = (constraints.maxWidth * media.devicePixelRatio)
              .round();
          final targetHeight = (constraints.maxHeight * media.devicePixelRatio)
              .round();
          return Stack(
            fit: StackFit.expand,
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (details) =>
                    _handlePageTap(details, constraints.maxWidth),
                child:
                    _presentationMode ==
                        ReaderPresentationMode.continuousVertical
                    ? ListView.builder(
                        controller: _verticalController,
                        itemCount: document.pageCount,
                        itemExtent: constraints.maxHeight,
                        scrollCacheExtent: const ScrollCacheExtent.viewport(2),
                        itemBuilder: (context, index) => _ReaderPage(
                          key: ValueKey(document.pages[index].stableId),
                          document: document,
                          pageIndex: index,
                          targetWidth: targetWidth,
                          targetHeight: targetHeight,
                          fit: _cropMargins
                              ? BoxFit.cover
                              : _boxFit(session.fitMode),
                          quarterTurns: _rotationQuarterTurns,
                          backgroundColor: _backgroundColor,
                        ),
                      )
                    : PageView.builder(
                        key: ValueKey(
                          '${session.direction}-$_presentationMode-$_coverFirst',
                        ),
                        controller: _pageController,
                        reverse: session.direction == PageDirection.rightToLeft,
                        itemCount: _pageGroups.length,
                        onPageChanged: (groupIndex) {
                          session.goTo(
                            _pageGroups[groupIndex].pageIndices.first,
                          );
                          _scheduleProgressSave();
                          setState(() {});
                        },
                        itemBuilder: (context, groupIndex) {
                          final group = _pageGroups[groupIndex];
                          if (!group.isSpread) {
                            final index = group.pageIndices.first;
                            return _ReaderPage(
                              key: ValueKey(document.pages[index].stableId),
                              document: document,
                              pageIndex: index,
                              targetWidth: targetWidth,
                              targetHeight: targetHeight,
                              fit: _cropMargins
                                  ? BoxFit.cover
                                  : _boxFit(session.fitMode),
                              quarterTurns: _rotationQuarterTurns,
                              backgroundColor: _backgroundColor,
                            );
                          }
                          final indices =
                              session.direction == PageDirection.leftToRight
                              ? group.pageIndices
                              : group.pageIndices.reversed.toList();
                          return Row(
                            children: [
                              for (final index in indices)
                                Expanded(
                                  child: _ReaderPage(
                                    key: ValueKey(
                                      document.pages[index].stableId,
                                    ),
                                    document: document,
                                    pageIndex: index,
                                    targetWidth: (targetWidth / 2).round(),
                                    targetHeight: targetHeight,
                                    fit: _cropMargins
                                        ? BoxFit.cover
                                        : _boxFit(session.fitMode),
                                    quarterTurns: _rotationQuarterTurns,
                                    backgroundColor: _backgroundColor,
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
              ),
              if (session.controlsVisible) ...[
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: SafeArea(
                    bottom: false,
                    child: Container(
                      color: Colors.black54,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            tooltip: 'Back',
                            onPressed: () => context.pop(),
                            color: Colors.white,
                            icon: const Icon(Icons.arrow_back),
                          ),
                          Expanded(
                            child: Text(
                              document.displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Add bookmark',
                            onPressed: _addBookmark,
                            color: Colors.white,
                            icon: const Icon(Icons.bookmark_add_outlined),
                          ),
                          IconButton(
                            tooltip: 'Bookmarks',
                            onPressed: _showBookmarks,
                            color: Colors.white,
                            icon: const Icon(Icons.bookmarks_outlined),
                          ),
                          IconButton(
                            tooltip:
                                session.direction == PageDirection.leftToRight
                                ? 'Switch to right-to-left'
                                : 'Switch to left-to-right',
                            onPressed: _toggleDirection,
                            color: Colors.white,
                            icon: const Icon(Icons.swap_horiz),
                          ),
                          PopupMenuButton<ReaderPresentationMode>(
                            tooltip: 'Reading mode',
                            iconColor: Colors.white,
                            onSelected: _setPresentationMode,
                            itemBuilder: (context) => const [
                              PopupMenuItem(
                                value: ReaderPresentationMode.singlePage,
                                child: Text('Single page'),
                              ),
                              PopupMenuItem(
                                value:
                                    ReaderPresentationMode.continuousVertical,
                                child: Text('Continuous vertical'),
                              ),
                              PopupMenuItem(
                                value: ReaderPresentationMode.doublePage,
                                child: Text('Double page'),
                              ),
                            ],
                          ),
                          if (_presentationMode ==
                              ReaderPresentationMode.doublePage)
                            IconButton(
                              tooltip: _coverFirst
                                  ? 'Disable cover-first'
                                  : 'Enable cover-first',
                              onPressed: () {
                                final page = session.currentPageIndex;
                                setState(() => _coverFirst = !_coverFirst);
                                unawaited(_saveReaderPreferences());
                                final groupIndex = readerPageGroupIndexForPage(
                                  _pageGroups,
                                  page,
                                );
                                _pageController?.dispose();
                                _pageController = PageController(
                                  initialPage: groupIndex < 0 ? 0 : groupIndex,
                                  keepPage: false,
                                );
                              },
                              color: Colors.white,
                              icon: const Icon(Icons.book),
                            ),
                          PopupMenuButton<int>(
                            tooltip: 'Rotate page',
                            iconColor: Colors.white,
                            onSelected: (turns) =>
                                setState(() => _rotationQuarterTurns = turns),
                            itemBuilder: (context) => const [
                              PopupMenuItem(
                                value: 0,
                                child: Text('Rotation: 0°'),
                              ),
                              PopupMenuItem(
                                value: 1,
                                child: Text('Rotation: 90°'),
                              ),
                              PopupMenuItem(
                                value: 2,
                                child: Text('Rotation: 180°'),
                              ),
                              PopupMenuItem(
                                value: 3,
                                child: Text('Rotation: 270°'),
                              ),
                            ],
                            icon: const Icon(Icons.rotate_90_degrees_cw),
                          ),
                          IconButton(
                            tooltip: _cropMargins
                                ? 'Disable crop'
                                : 'Crop to fill',
                            onPressed: () =>
                                setState(() => _cropMargins = !_cropMargins),
                            color: Colors.white,
                            icon: Icon(
                              _cropMargins ? Icons.crop_free : Icons.crop,
                            ),
                          ),
                          PopupMenuButton<_ReaderBackground>(
                            tooltip: 'Reader background',
                            iconColor: Colors.white,
                            onSelected: (value) =>
                                setState(() => _readerBackground = value),
                            itemBuilder: (context) => const [
                              PopupMenuItem(
                                value: _ReaderBackground.black,
                                child: Text('Black background'),
                              ),
                              PopupMenuItem(
                                value: _ReaderBackground.darkGrey,
                                child: Text('Dark grey background'),
                              ),
                              PopupMenuItem(
                                value: _ReaderBackground.white,
                                child: Text('White background'),
                              ),
                            ],
                            icon: const Icon(Icons.format_color_fill),
                          ),
                          PopupMenuButton<PageFitMode>(
                            tooltip: 'Page fit',
                            initialValue: session.fitMode,
                            iconColor: Colors.white,
                            onSelected: _setFitMode,
                            itemBuilder: (context) => const [
                              PopupMenuItem(
                                value: PageFitMode.fitScreen,
                                child: Text('Fit screen'),
                              ),
                              PopupMenuItem(
                                value: PageFitMode.fitWidth,
                                child: Text('Fit width'),
                              ),
                              PopupMenuItem(
                                value: PageFitMode.fitHeight,
                                child: Text('Fit height'),
                              ),
                              PopupMenuItem(
                                value: PageFitMode.originalSize,
                                child: Text('Original size'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: SafeArea(
                    top: false,
                    child: Container(
                      color: Colors.black54,
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              IconButton(
                                tooltip: 'Previous page',
                                onPressed: session.canGoPrevious
                                    ? _previousPage
                                    : null,
                                color: Colors.white,
                                disabledColor: Colors.white24,
                                icon: const Icon(Icons.chevron_left),
                              ),
                              Expanded(
                                child: Slider(
                                  value: session.currentPageIndex.toDouble(),
                                  min: 0,
                                  max: document.pageCount <= 1
                                      ? 1
                                      : (document.pageCount - 1).toDouble(),
                                  onChanged: document.pageCount <= 1
                                      ? null
                                      : (value) => _goToPage(value.round()),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Next page',
                                onPressed: session.canGoNext ? _nextPage : null,
                                color: Colors.white,
                                disabledColor: Colors.white24,
                                icon: const Icon(Icons.chevron_right),
                              ),
                            ],
                          ),
                          Text(
                            'Page ${session.currentPageIndex + 1} of ${document.pageCount}',
                            style: const TextStyle(color: Colors.white70),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _ReaderPage extends StatefulWidget {
  const _ReaderPage({
    super.key,
    required this.document,
    required this.pageIndex,
    required this.targetWidth,
    required this.targetHeight,
    required this.fit,
    required this.quarterTurns,
    required this.backgroundColor,
  });
  final ComicDocument document;
  final int pageIndex;
  final int targetWidth;
  final int targetHeight;
  final BoxFit fit;
  final int quarterTurns;
  final Color backgroundColor;
  @override
  State<_ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends State<_ReaderPage> {
  late Future<Uint8List> _page;
  Future<Uint8List> _load() => widget.document.loadPageImage(
    widget.pageIndex,
    targetWidth: widget.targetWidth,
    targetHeight: widget.targetHeight,
  );
  @override
  void initState() {
    super.initState();
    _page = _load();
  }

  @override
  void didUpdateWidget(covariant _ReaderPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.document != widget.document ||
        oldWidget.pageIndex != widget.pageIndex ||
        oldWidget.targetWidth != widget.targetWidth ||
        oldWidget.targetHeight != widget.targetHeight) {
      _page = _load();
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List>(
    future: _page,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.broken_image_outlined,
                color: Colors.white70,
                size: 44,
              ),
              const SizedBox(height: 12),
              const Text(
                'This page could not be decoded.',
                style: TextStyle(color: Colors.white),
              ),
              TextButton.icon(
                onPressed: () => setState(() => _page = _load()),
                icon: const Icon(Icons.refresh),
                label: const Text('Retry page'),
              ),
            ],
          ),
        );
      }
      if (!snapshot.hasData) {
        return const Center(
          child: CircularProgressIndicator(color: Colors.white),
        );
      }
      return ColoredBox(
        color: widget.backgroundColor,
        child: Center(
          child: InteractiveViewer(
            minScale: 1,
            maxScale: 4,
            boundaryMargin: const EdgeInsets.all(48),
            child: RotatedBox(
              quarterTurns: widget.quarterTurns,
              child: SizedBox.expand(
                child: Image.memory(
                  snapshot.data!,
                  fit: widget.fit,
                  filterQuality: FilterQuality.medium,
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
