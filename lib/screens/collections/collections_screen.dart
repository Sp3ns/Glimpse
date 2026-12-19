import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/utils/validators.dart';
import '../../models/collection.dart';
import '../../providers/collections_provider.dart';
import '../../widgets/common.dart';
import '../../widgets/dialogs.dart';
import 'collection_detail_screen.dart';

Future<void> createCollectionFlow(BuildContext context) async {
  final cp = context.read<CollectionsProvider>();
  final name = await promptForName(
    context,
    title: 'New collection',
    confirmLabel: 'Create',
    validator: (v) => Validators.collectionName(v, existing: cp.names),
  );
  if (name == null || !context.mounted) return;
  final (_, err) = await cp.create(name);
  if (!context.mounted) return;
  showSnack(context, err ?? 'Collection "$name" created', error: err != null);
}

Future<void> renameCollectionFlow(BuildContext context, PostCollection c) async {
  final cp = context.read<CollectionsProvider>();
  final name = await promptForName(
    context,
    title: 'Rename collection',
    confirmLabel: 'Rename',
    initial: c.name,
    validator: (v) => Validators.collectionName(v, existing: cp.names, current: c.name),
  );
  if (name == null || !context.mounted) return;
  final err = await cp.rename(c, name);
  if (!context.mounted) return;
  showSnack(context, err ?? 'Renamed to "$name"', error: err != null);
}

Future<bool> deleteCollectionFlow(BuildContext context, PostCollection c) async {
  final ok = await confirmDialog(
    context,
    title: 'Delete "${c.name}"?',
    message:
        'This removes the collection and your saved links in it. The original images and other people\'s posts are not affected.',
    confirmLabel: 'Delete',
    destructive: true,
  );
  if (!ok || !context.mounted) return false;
  final err = await context.read<CollectionsProvider>().delete(c.id);
  if (!context.mounted) return err == null;
  showSnack(context, err ?? 'Collection deleted', error: err != null);
  return err == null;
}

class CollectionsScreen extends StatelessWidget {
  const CollectionsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final cp = context.watch<CollectionsProvider>();
    return Scaffold(
      appBar: AppBar(title: const Text('Collections', style: TextStyle(fontWeight: FontWeight.w800))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => createCollectionFlow(context),
        icon: const Icon(Icons.add),
        label: const Text('New collection'),
      ),
      body: cp.loading
          ? const LoadingView()
          : cp.error != null
              ? ErrorView(message: cp.error!)
              : cp.collections.isEmpty
                  ? EmptyState(
                      icon: Icons.collections_bookmark_outlined,
                      title: 'No collections yet',
                      message: 'Create a collection to organize the images you love.',
                      actionLabel: 'Create collection',
                      onAction: () => createCollectionFlow(context),
                    )
                  : GridView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 260, mainAxisSpacing: 16, crossAxisSpacing: 16, childAspectRatio: 0.85,
                      ),
                      itemCount: cp.collections.length,
                      itemBuilder: (c, i) => _CollectionCard(collection: cp.collections[i]),
                    ),
    );
  }
}

class _CollectionCard extends StatelessWidget {
  const _CollectionCard({required this.collection});
  final PostCollection collection;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Semantics(
      button: true,
      label: '${collection.name}, ${collection.itemCount} items',
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CollectionDetailScreen(collectionId: collection.id))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: t.colorScheme.outlineVariant),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(17),
                child: SizedBox(
                  width: double.infinity,
                  child: collection.coverUrl.isEmpty
                      ? ColoredBox(color: t.colorScheme.surfaceContainerHighest, child: Icon(Icons.collections_outlined, size: 40, color: t.colorScheme.outline))
                      : AppNetworkImage(
                          url: collection.coverUrl,
                          fit: BoxFit.cover,
                          error: ColoredBox(color: t.colorScheme.surfaceContainerHighest, child: Icon(Icons.collections_outlined, color: t.colorScheme.outline)),
                        ),
                ),
              ),
            ),
          ),
          Row(children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(left: 4, top: 8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(collection.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                  Text('${collection.itemCount} ${collection.itemCount == 1 ? 'image' : 'images'}', style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
                ]),
              ),
            ),
            PopupMenuButton<String>(
              tooltip: 'Collection options',
              onSelected: (v) => v == 'rename' ? renameCollectionFlow(context, collection) : deleteCollectionFlow(context, collection),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'rename', child: Text('Rename')),
                PopupMenuItem(value: 'delete', child: Text('Delete')),
              ],
            ),
          ]),
        ]),
      ),
    );
  }
}
