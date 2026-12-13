import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

class DestinationScreen extends StatelessWidget {
  const DestinationScreen._({
    required this.title,
    required this.description,
    required this.icon,
  });

  const DestinationScreen.library()
    : this._(
        title: 'Library',
        description:
            'Your personal comic collection will live here. Local import and '
            'library management are the first reader milestone.',
        icon: Icons.collections_bookmark_outlined,
      );

  const DestinationScreen.updates()
    : this._(
        title: 'Updates',
        description:
            'New issue and source updates will appear here once providers '
            'and update checks are implemented.',
        icon: Icons.update_outlined,
      );

  const DestinationScreen.history()
    : this._(
        title: 'History',
        description:
            'Your reading sessions and resume positions will be recorded '
            'locally in a later reader milestone.',
        icon: Icons.history,
      );

  const DestinationScreen.browse()
    : this._(
        title: 'Browse',
        description:
            'Discover catalogue entries, OPDS libraries and user-configured '
            'sources here. No content provider is bundled by default.',
        icon: Icons.explore_outlined,
      );

  const DestinationScreen.more()
    : this._(
        title: 'More',
        description:
            'Settings, downloads, statistics, backup and optional account features '
            'will be added in later milestones. Your personal reading lists '
            'and events are available below.',
        icon: Icons.more_horiz,
      );

  final String title;
  final String description;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 52, color: theme.colorScheme.primary),
                const SizedBox(height: 20),
                Text(
                  title,
                  style: theme.textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Text(
                  description,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                if (title == 'More') ...[
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: () => context.push('/reading-lists'),
                    icon: const Icon(Icons.format_list_numbered),
                    label: const Text('Reading lists and events'),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () => context.push('/account-sync'),
                    icon: const Icon(Icons.cloud_sync_outlined),
                    label: const Text('Account & sync'),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () => context.push('/backup'),
                    icon: const Icon(Icons.backup_outlined),
                    label: const Text('Backup & restore'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
