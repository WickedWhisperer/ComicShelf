import 'package:go_router/go_router.dart';

import '../../features/home/presentation/destination_screen.dart';
import '../../features/library/presentation/library_screen.dart';
import '../../features/library/presentation/comic_detail_screen.dart';
import '../../features/sources/presentation/browse_screen.dart';
import '../../features/reader/presentation/reader_screen.dart';
import '../../features/reading_orders/presentation/reading_lists_screen.dart';
import '../../features/sync/presentation/sync_account_screen.dart';
import '../../features/backup/presentation/backup_screen.dart';
import '../shell/app_shell.dart';

final GoRouter appRouter = GoRouter(
  initialLocation: '/library',
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) {
        return AppShell(navigationShell: navigationShell);
      },
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/library',
              builder: (context, state) => const LibraryScreen(),
              routes: [
                GoRoute(
                  path: 'comic/:comicId',
                  builder: (context, state) => ComicDetailScreen(
                    comicId: state.pathParameters['comicId']!,
                  ),
                ),
              ],
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/updates',
              builder: (context, state) => const DestinationScreen.updates(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/history',
              builder: (context, state) => const DestinationScreen.history(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/browse',
              builder: (context, state) => const BrowseScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/more',
              builder: (context, state) => const DestinationScreen.more(),
            ),
          ],
        ),
      ],
    ),
    GoRoute(
      path: '/backup',
      builder: (context, state) => const BackupScreen(),
    ),
    GoRoute(
      path: '/account-sync',
      builder: (context, state) => const SyncAccountScreen(),
    ),
    GoRoute(
      path: '/reading-lists',
      builder: (context, state) => const ReadingListsScreen(),
    ),
    GoRoute(
      path: '/reader/:comicId',
      builder: (context, state) =>
          ReaderScreen(comicId: state.pathParameters['comicId']!),
    ),
  ],
);
