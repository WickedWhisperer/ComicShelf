import 'dart:io';

import 'package:flutter/foundation.dart';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:comic_shelf/app/dialogs/show_managed_dialog.dart';

import '../data/android_saf_storage.dart';
import '../domain/comic_import_candidate.dart';
import '../domain/local_comic.dart';
import '../domain/library_query.dart';
import '../domain/library_category.dart';
import 'library_providers.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  bool _isImporting = false;
  bool _cancelRequested = false;
  String? _progressText;
  String _search = '';
  String? _categoryId;
  String? _publisher;
  String? _year;
  bool? _hasMetadata;
  LibrarySort _sort = LibrarySort.dateAdded;
  bool _descending = true;
  bool _selectionMode = false;
  bool _searchExpanded = false;
  String _displayMode = 'comfortableGrid';
  final Set<String> _selectedIds = {};

  LibraryQuery get _query => LibraryQuery(
    categoryId: _categoryId,
    search: _search,
    publisher: _publisher,
    year: _year,
    hasMetadata: _hasMetadata,
    sort: _sort,
    descending: _descending,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        final db = await ref.read(comicShelfDatabaseProvider.future);
        final saved = await db.getLibraryPreference('displayMode');
        final savedSort = await db.getLibraryPreference('sort');
        final savedDescending = await db.getLibraryPreference('sortDescending');
        final savedCategory = await db.getLibraryPreference(
          'selectedCategoryId',
        );
        final categories = await db.getCategories();
        final selected = categories.where(
          (item) => item.id == savedCategory && !item.hidden,
        );
        if (mounted) {
          setState(() {
            if (saved != null &&
                [
                  'compactGrid',
                  'comfortableGrid',
                  'coverOnly',
                  'list',
                ].contains(saved)) {
              _displayMode = saved;
            }
            final sorts = LibrarySort.values.where(
              (item) => item.name == savedSort,
            );
            if (sorts.isNotEmpty) _sort = sorts.first;
            _descending = savedDescending != 'false';
            _categoryId = selected.isEmpty ? null : selected.first.id;
          });
        }
      } catch (_) {
        // The default display mode remains usable if a platform preference read fails.
      }
    });
  }

  Future<void> _setDisplayMode(String mode) async {
    setState(() => _displayMode = mode);
    final db = await ref.read(comicShelfDatabaseProvider.future);
    await db.saveLibraryPreference('displayMode', mode);
  }

  Future<void> _manageCategories(List<LibraryCategory> categories) async {
    final addCategory = await showManagedDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Manage categories'),
        content: SizedBox(
          width: 420,
          child: categories.isEmpty
              ? const Text('No custom categories have been created.')
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final category in categories)
                      ListTile(
                        title: Text(category.name),
                        subtitle: Text('${category.itemCount} comics'),
                        leading: Icon(
                          category.hidden
                              ? Icons.visibility_off
                              : Icons.folder_outlined,
                        ),
                        trailing: PopupMenuButton<String>(
                          onSelected: (action) async {
                            final db = await ref.read(
                              comicShelfDatabaseProvider.future,
                            );
                            if (!mounted) return;
                            if (action == 'visibility') {
                              await db.setCategoryHidden(
                                category.id,
                                !category.hidden,
                              );
                              if (_categoryId == category.id &&
                                  !category.hidden) {
                                setState(() => _categoryId = null);
                              }
                            } else if (action == 'rename') {
                              final controller = TextEditingController(
                                text: category.name,
                              );
                              final name = await showManagedDialog<String>(
                                context: context,
                                builder: (dialogContext) => AlertDialog(
                                  title: const Text('Rename category'),
                                  content: TextField(
                                    controller: controller,
                                    autofocus: true,
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.pop(dialogContext),
                                      child: const Text('Cancel'),
                                    ),
                                    FilledButton(
                                      onPressed: () => Navigator.pop(
                                        dialogContext,
                                        controller.text,
                                      ),
                                      child: const Text('Save'),
                                    ),
                                  ],
                                ),
                              );
                              controller.dispose();
                              if (name != null && name.trim().isNotEmpty) {
                                try {
                                  await db.renameCategory(category.id, name);
                                } catch (error, stackTrace) {
                                  if (mounted) {
                                    _reportCategoryError(
                                      'rename',
                                      error,
                                      stackTrace,
                                    );
                                  }
                                }
                              }
                            } else if (action == 'delete') {
                              await db.deleteCategory(category.id);
                              if (_categoryId == category.id) {
                                setState(() => _categoryId = null);
                              }
                            }
                            ref.invalidate(libraryCategoriesProvider);
                            ref.invalidate(libraryQueryProvider);
                          },
                          itemBuilder: (context) => [
                            PopupMenuItem(
                              value: 'visibility',
                              child: Text(
                                category.hidden
                                    ? 'Show category'
                                    : 'Hide category',
                              ),
                            ),
                            const PopupMenuItem(
                              value: 'rename',
                              child: Text('Rename'),
                            ),
                            const PopupMenuItem(
                              value: 'delete',
                              child: Text('Delete category'),
                            ),
                          ],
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
          FilledButton.icon(
            onPressed: () => Navigator.pop(dialogContext, true),
            icon: const Icon(Icons.add),
            label: const Text('Add category'),
          ),
        ],
      ),
    );
    if (addCategory == true && mounted) {
      await _createCategory();
    }
  }

  Future<void> _selectCategory(String? categoryId) async {
    setState(() => _categoryId = categoryId);
    final db = await ref.read(comicShelfDatabaseProvider.future);
    await db.saveLibraryPreference('selectedCategoryId', categoryId ?? '');
  }

  Future<void> _bulkRemoveFromCategory() async {
    if (_categoryId == null || _selectedIds.isEmpty) {
      return;
    }
    final db = await ref.read(comicShelfDatabaseProvider.future);
    await db.removeCategoryFromComics(_selectedIds.toList(), _categoryId!);
    setState(() {
      _selectedIds.clear();
      _selectionMode = false;
    });
    _refreshLibrary();
  }

  Future<void> _showImportOptions() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.file_open_outlined),
              title: const Text('Choose comic files'),
              subtitle: const Text('Select one or more CBZ or ZIP archives'),
              onTap: () => Navigator.pop(context, 'files'),
            ),
            ListTile(
              leading: const Icon(Icons.folder_open_outlined),
              title: const Text('Choose a comic folder'),
              subtitle: const Text('Scan subfolders for CBZ and ZIP archives'),
              onTap: () => Navigator.pop(context, 'folder'),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );

    if (choice != null) {
      await _startImport(choice == 'folder');
    }
  }

  Future<void> _startImport(bool chooseFolder) async {
    if (_isImporting) {
      return;
    }
    setState(() {
      _isImporting = true;
      _cancelRequested = false;
      _progressText = 'Preparing import…';
    });

    try {
      final storage = AndroidSafStorage();
      final documents = chooseFolder
          ? await storage.pickComicFolder()
          : await storage.pickComicFiles();
      if (!mounted || documents.isEmpty) {
        return;
      }

      final service = await ref.read(comicImportServiceProvider.future);
      final scan = await service.scanDocuments(
        documents,
        onProgress: (completed, total) {
          if (mounted) {
            setState(() => _progressText = 'Scanning $completed of $total');
          }
        },
        shouldCancel: () => _cancelRequested,
      );
      if (!mounted) {
        await service.discardCandidates(scan.candidates);
        return;
      }

      final shouldImport = await _showImportReview(scan);
      if (!mounted) {
        await service.discardCandidates(scan.candidates);
        return;
      }

      if (shouldImport == true) {
        final imported = await service.importCandidates(scan.candidates);
        ref.invalidate(localLibraryProvider);
        ref.invalidate(libraryQueryProvider);
        ref.invalidate(libraryCategoriesProvider);
        if (mounted) {
          final skipped = scan.candidates
              .where((item) => item.duplicate)
              .length;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Imported $imported comic${imported == 1 ? '' : 's'}'
                '${skipped == 0 ? '' : ' · $skipped duplicate${skipped == 1 ? '' : 's'} skipped'}'
                '${scan.failures.isEmpty ? '' : ' · ${scan.failures.length} failed'}',
              ),
            ),
          );
          if (scan.failures.isNotEmpty) {
            await _showFailures(scan.failures);
          }
        }
      } else {
        await service.discardCandidates(scan.candidates);
      }
    } on PlatformException catch (error) {
      ref.invalidate(localLibraryProvider);
      if (mounted) {
        _showMessage(
          error.message ?? 'Android could not open the selected documents.',
        );
      }
    } catch (_) {
      ref.invalidate(localLibraryProvider);
      if (mounted) {
        _showMessage(
          'The import could not be completed. Please try the files again.',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isImporting = false;
          _progressText = null;
          _cancelRequested = false;
        });
      }
    }
  }

  Future<bool?> _showImportReview(ComicImportScanResult scan) {
    final importable = scan.candidates.where((item) => !item.duplicate).length;
    return showManagedDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Review import'),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (scan.cancelled)
                  const Text(
                    'Scan stopped after the current file. Review the files found so far.',
                  ),
                Text(
                  '$importable ready to import · '
                  '${scan.candidates.length - importable} duplicates',
                ),
                const SizedBox(height: 12),
                for (final candidate in scan.candidates)
                  _ImportCandidateTile(candidate: candidate),
                if (scan.failures.isNotEmpty) ...[
                  const Divider(height: 24),
                  Text(
                    '${scan.failures.length} file(s) could not be scanned',
                    style: Theme.of(dialogContext).textTheme.titleSmall,
                  ),
                  for (final failure in scan.failures)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        '${failure.fileName}: ${failure.message}',
                        style: Theme.of(dialogContext).textTheme.bodySmall,
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: importable == 0
                ? null
                : () => Navigator.pop(dialogContext, true),
            child: Text('Import $importable'),
          ),
        ],
      ),
    );
  }

  Future<void> _showFailures(List<ComicImportFailure> failures) async {
    await showManagedDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Some files were skipped'),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final failure in failures)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text('${failure.fileName}\n${failure.message}'),
                  ),
              ],
            ),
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
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void _reportCategoryError(
    String action,
    Object error,
    StackTrace stackTrace,
  ) {
    if (error is CategoryNameAlreadyExistsException) {
      _showMessage(error.toString());
      return;
    }
    debugPrint('Failed to $action category: $error\n$stackTrace');
    _showMessage('Could not $action category. Please try again.');
  }

  void _refreshLibrary() {
    ref.invalidate(localLibraryProvider);
    ref.invalidate(libraryQueryProvider);
    ref.invalidate(libraryCategoriesProvider);
  }

  Future<void> _createCategory() async {
    final controller = TextEditingController();
    final name = await showManagedDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('New category'),
        content: TextField(controller: controller, autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.trim().isEmpty) {
      return;
    }
    try {
      final db = await ref.read(comicShelfDatabaseProvider.future);
      await db.createCategory(name);
      if (mounted) {
        ref.invalidate(libraryCategoriesProvider);
      }
    } catch (error, stackTrace) {
      if (mounted) {
        _reportCategoryError('create', error, stackTrace);
      }
    }
  }

  void _toggleSelected(LocalComic comic) {
    setState(() {
      if (!_selectedIds.add(comic.id)) _selectedIds.remove(comic.id);
      _selectionMode = _selectedIds.isNotEmpty;
    });
  }

  Future<void> _removeSelected() async {
    if (_selectedIds.isEmpty) {
      return;
    }
    final ok = await showManagedDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove from library?'),
        content: const Text(
          'ComicShelf records and generated covers will be removed. Original comic archives will not be deleted or changed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (ok != true) {
      return;
    }
    final db = await ref.read(comicShelfDatabaseProvider.future);
    final covers = await db.removeComicsFromLibrary(_selectedIds.toList());
    for (final path in covers) {
      try {
        final file = File(path);
        if (file.existsSync()) {
          file.deleteSync();
        }
      } catch (_) {}
    }
    setState(() {
      _selectedIds.clear();
      _selectionMode = false;
    });
    _refreshLibrary();
  }

  Future<void> _addSelectedToCategory(List<LibraryCategory> categories) async {
    if (_selectedIds.isEmpty || categories.isEmpty) {
      return;
    }
    final id = await showManagedDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Add to category'),
        children: [
          for (final category in categories.where((item) => !item.hidden))
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, category.id),
              child: Text(category.name),
            ),
        ],
      ),
    );
    if (id == null) {
      return;
    }
    final db = await ref.read(comicShelfDatabaseProvider.future);
    await db.addCategoryToComics(_selectedIds.toList(), id);
    setState(() {
      _selectedIds.clear();
      _selectionMode = false;
    });
    _refreshLibrary();
  }

  Future<void> _sortLibrary() async {
    final result = await showManagedDialog<(LibrarySort, bool)>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sort library'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<LibrarySort>(
              initialValue: _sort,
              decoration: const InputDecoration(labelText: 'Sort by'),
              items: [
                for (final sort in LibrarySort.values)
                  DropdownMenuItem(value: sort, child: Text(sort.name)),
              ],
              onChanged: (value) =>
                  Navigator.pop(context, (value!, _descending)),
            ),
            SwitchListTile(
              value: _descending,
              title: const Text('Descending'),
              onChanged: (value) => Navigator.pop(context, (_sort, value)),
            ),
          ],
        ),
      ),
    );
    if (result != null) {
      setState(() {
        _sort = result.$1;
        _descending = result.$2;
      });
      final db = await ref.read(comicShelfDatabaseProvider.future);
      await db.saveLibraryPreference('sort', _sort.name);
      await db.saveLibraryPreference('sortDescending', _descending.toString());
    }
  }

  Future<void> _filterLibrary() async {
    final publisher = TextEditingController(text: _publisher ?? '');
    final year = TextEditingController(text: _year ?? '');
    final result = await showManagedDialog<(String?, String?)>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Filter library'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: publisher,
              decoration: const InputDecoration(labelText: 'Publisher'),
            ),
            TextField(
              controller: year,
              decoration: const InputDecoration(labelText: 'Year'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, (null, null)),
            child: const Text('Clear'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, (
              publisher.text.trim().isEmpty ? null : publisher.text.trim(),
              year.text.trim().isEmpty ? null : year.text.trim(),
            )),
            child: const Text('Apply'),
          ),
        ],
      ),
    );
    publisher.dispose();
    year.dispose();
    if (result != null) {
      setState(() {
        _publisher = result.$1;
        _year = result.$2;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final library = ref.watch(libraryQueryProvider(_query));
    final categoriesAsync = ref.watch(libraryCategoriesProvider);
    final categories =
        categoriesAsync.asData?.value ?? const <LibraryCategory>[];
    final visibleCategories = categories.where((item) => !item.hidden).toList();
    final selectedCategory = visibleCategories.where(
      (item) => item.id == _categoryId,
    );
    final pageTitle = selectedCategory.isEmpty
        ? 'Library'
        : selectedCategory.first.name;
    return Scaffold(
      appBar: AppBar(
        title: _selectionMode
            ? Text('${_selectedIds.length} selected')
            : _searchExpanded
            ? TextField(
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Search library',
                  border: InputBorder.none,
                ),
                onChanged: (value) => setState(() => _search = value),
              )
            : Text(pageTitle),
        leading: _selectionMode
            ? IconButton(
                onPressed: () => setState(() {
                  _selectionMode = false;
                  _selectedIds.clear();
                }),
                icon: const Icon(Icons.close),
              )
            : null,
        actions: _selectionMode
            ? [
                IconButton(
                  onPressed: () => _addSelectedToCategory(categories),
                  tooltip: 'Add to category',
                  icon: const Icon(Icons.create_new_folder_outlined),
                ),
                IconButton(
                  onPressed: _categoryId == null
                      ? null
                      : _bulkRemoveFromCategory,
                  tooltip: 'Remove from category',
                  icon: const Icon(Icons.folder_off_outlined),
                ),
                IconButton(
                  onPressed: _removeSelected,
                  tooltip: 'Remove from library',
                  icon: const Icon(Icons.delete_outline),
                ),
              ]
            : [
                IconButton(
                  onPressed: () => setState(() {
                    _searchExpanded = !_searchExpanded;
                    if (!_searchExpanded) _search = '';
                  }),
                  tooltip: 'Search',
                  icon: Icon(_searchExpanded ? Icons.close : Icons.search),
                ),
                IconButton(
                  onPressed: _filterLibrary,
                  tooltip: 'Filter',
                  icon: const Icon(Icons.filter_list),
                ),
                IconButton(
                  onPressed: _sortLibrary,
                  tooltip: 'Sort',
                  icon: const Icon(Icons.sort),
                ),
                PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'select') {
                      setState(() => _selectionMode = true);
                    }
                    if (value == 'category') {
                      _createCategory();
                    }
                    if (value == 'manage') {
                      _manageCategories(categories);
                    }
                    if (value == 'display') {
                      const modes = [
                        'compactGrid',
                        'comfortableGrid',
                        'coverOnly',
                        'list',
                      ];
                      _setDisplayMode(
                        modes[(modes.indexOf(_displayMode) + 1) % modes.length],
                      );
                    }
                    if (value == 'clear') {
                      setState(() {
                        _search = '';
                        _publisher = null;
                        _year = null;
                        _hasMetadata = null;
                        _categoryId = null;
                      });
                    }
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(
                      value: 'select',
                      child: Text('Select comics'),
                    ),
                    PopupMenuItem(
                      value: 'category',
                      child: Text('Create category'),
                    ),
                    PopupMenuItem(
                      value: 'manage',
                      child: Text('Manage categories'),
                    ),
                    PopupMenuItem(
                      value: 'display',
                      child: Text('Change display mode'),
                    ),
                    PopupMenuItem(value: 'clear', child: Text('Clear filters')),
                  ],
                ),
              ],
        bottom: _isImporting
            ? const PreferredSize(
                preferredSize: Size.fromHeight(3),
                child: LinearProgressIndicator(),
              )
            : null,
      ),
      body: Column(
        children: [
          if (visibleCategories.isNotEmpty)
            SizedBox(
              height: 52,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                children: [
                  ChoiceChip(
                    label: const Text('All'),
                    selected: _categoryId == null,
                    onSelected: (_) => _selectCategory(null),
                  ),
                  for (final category in visibleCategories)
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: ChoiceChip(
                        label: Text('${category.name} · ${category.itemCount}'),
                        selected: _categoryId == category.id,
                        onSelected: (_) => _selectCategory(category.id),
                      ),
                    ),
                  IconButton(
                    onPressed: _createCategory,
                    icon: const Icon(Icons.add),
                    tooltip: 'Add category',
                  ),
                ],
              ),
            )
          else
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _createCategory,
                icon: const Icon(Icons.add),
                label: const Text('Create category'),
              ),
            ),
          Expanded(
            child: library.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => _LibraryError(onRetry: _refreshLibrary),
              data: (comics) {
                if (comics.isEmpty) {
                  final noFilter =
                      _search.isEmpty &&
                      _publisher == null &&
                      _year == null &&
                      _hasMetadata == null &&
                      _categoryId == null;
                  if (noFilter) {
                    return _EmptyLibrary(
                      isImporting: _isImporting,
                      onImport: _showImportOptions,
                    );
                  }
                  if (_categoryId != null &&
                      _search.isEmpty &&
                      _publisher == null &&
                      _year == null &&
                      _hasMetadata == null) {
                    return Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('This category is empty'),
                          TextButton(
                            onPressed: () => _selectCategory(null),
                            child: const Text('Show all comics'),
                          ),
                        ],
                      ),
                    );
                  }
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('No matching comics'),
                        TextButton(
                          onPressed: () => setState(() {
                            _search = '';
                            _publisher = null;
                            _year = null;
                            _hasMetadata = null;
                            _categoryId = null;
                          }),
                          child: const Text('Clear filters'),
                        ),
                      ],
                    ),
                  );
                }
                if (_displayMode == 'list') {
                  return RefreshIndicator(
                    onRefresh: () async => _refreshLibrary(),
                    child: ListView.builder(
                      itemCount: comics.length,
                      itemBuilder: (context, index) {
                        final comic = comics[index];
                        final selected = _selectedIds.contains(comic.id);
                        return ListTile(
                          selected: selected,
                          onLongPress: () => _toggleSelected(comic),
                          onTap: () => _selectionMode
                              ? _toggleSelected(comic)
                              : context.push('/library/comic/${comic.id}'),
                          leading: SizedBox(
                            width: 58,
                            height: 78,
                            child: Image.file(
                              File(comic.coverPath),
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) =>
                                  const Icon(Icons.menu_book),
                            ),
                          ),
                          title: Text(comic.displayTitle),
                          subtitle: Text(
                            '${comic.effectivePublisher ?? 'Local comic'} · ${comic.pageCount} pages',
                          ),
                          trailing: selected
                              ? const Icon(Icons.check_circle)
                              : const Icon(Icons.chevron_right),
                        );
                      },
                    ),
                  );
                }
                final width = MediaQuery.sizeOf(context).width;
                final columns =
                    (width / (_displayMode == 'compactGrid' ? 132 : 154))
                        .floor()
                        .clamp(2, 8);
                return RefreshIndicator(
                  onRefresh: () async => _refreshLibrary(),
                  child: GridView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 14,
                      childAspectRatio: 0.58,
                    ),
                    itemCount: comics.length,
                    itemBuilder: (context, index) {
                      final comic = comics[index];
                      final selected = _selectedIds.contains(comic.id);
                      return GestureDetector(
                        onLongPress: () => _toggleSelected(comic),
                        onTap: () => _selectionMode
                            ? _toggleSelected(comic)
                            : context.push('/library/comic/${comic.id}'),
                        child: Semantics(
                          selected: selected,
                          label: comic.displayTitle,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: Image.file(
                                        File(comic.coverPath),
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, _, _) =>
                                            const ColoredBox(
                                              color: Colors.black12,
                                              child: Icon(Icons.menu_book),
                                            ),
                                      ),
                                    ),
                                    Positioned(
                                      top: 6,
                                      left: 6,
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          color: Colors.black54,
                                          borderRadius: BorderRadius.circular(
                                            4,
                                          ),
                                        ),
                                        child: const Padding(
                                          padding: EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 3,
                                          ),
                                          child: Text(
                                            'LOCAL',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 10,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (_displayMode == 'compactGrid')
                                      Positioned(
                                        left: 0,
                                        right: 0,
                                        bottom: 0,
                                        child: ColoredBox(
                                          color: Colors.black54,
                                          child: Padding(
                                            padding: const EdgeInsets.all(6),
                                            child: Text(
                                              comic.displayTitle,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: Colors.white,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    if (selected)
                                      Positioned.fill(
                                        child: ColoredBox(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .primary
                                              .withValues(alpha: 0.3),
                                          child: const Align(
                                            alignment: Alignment.topRight,
                                            child: Icon(
                                              Icons.check_circle,
                                              size: 28,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              if (_displayMode != 'compactGrid' &&
                                  _displayMode != 'coverOnly') ...[
                                const SizedBox(height: 6),
                                Text(
                                  comic.displayTitle,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  '${comic.pageCount} pages',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _isImporting ? null : _showImportOptions,
        icon: _isImporting
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.add),
        label: Text(
          _isImporting ? (_progressText ?? 'Scanning') : 'Import comics',
        ),
      ),
    );
  }
}

class _EmptyLibrary extends StatelessWidget {
  const _EmptyLibrary({required this.isImporting, required this.onImport});

  final bool isImporting;
  final VoidCallback onImport;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.collections_bookmark_outlined,
                size: 56,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(height: 20),
              Text(
                'Your library starts here',
                style: theme.textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                'Import CBZ or ZIP comics from your device. Your files stay '
                'where they are, and your library works offline.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: isImporting ? null : onImport,
                icon: const Icon(Icons.add),
                label: const Text('Import comics'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ImportCandidateTile extends StatelessWidget {
  const _ImportCandidateTile({required this.candidate});

  final ComicImportCandidate candidate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (candidate.coverPath.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: Image.file(
                File(candidate.coverPath),
                width: 48,
                height: 66,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => const SizedBox(
                  width: 48,
                  height: 66,
                  child: Icon(Icons.menu_book_outlined),
                ),
              ),
            )
          else
            const SizedBox(
              width: 48,
              height: 66,
              child: Icon(Icons.file_present_outlined),
            ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(candidate.displayTitle, style: theme.textTheme.titleSmall),
                Text(candidate.fileName, style: theme.textTheme.bodySmall),
                if (candidate.pages.isNotEmpty)
                  Text(
                    '${candidate.pages.length} pages · '
                    '${'${candidate.fileSize} bytes'}',
                    style: theme.textTheme.bodySmall,
                  ),
                if (candidate.duplicate)
                  Text(
                    'Already in library — will be skipped',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.secondary,
                    ),
                  ),
                if (candidate.warning != null)
                  Text(
                    candidate.warning!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LibraryError extends StatelessWidget {
  const _LibraryError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Your local library could not be loaded.'),
          const SizedBox(height: 12),
          FilledButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    );
  }
}
