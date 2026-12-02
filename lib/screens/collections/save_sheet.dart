import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/utils/validators.dart';
import '../../models/collection.dart';
import '../../models/post.dart';
import '../../providers/auth_provider.dart';
import '../../providers/collections_provider.dart';
import '../../repositories/collection_repository.dart';
import '../../widgets/common.dart';
import '../../widgets/dialogs.dart';

Future<void> showSaveSheet(BuildContext context, Post post) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => SaveSheet(post: post),
    );

class SaveSheet extends StatefulWidget {
  const SaveSheet({super.key, required this.post});
  final Post post;
  @override
  State<SaveSheet> createState() => _SaveSheetState();
}

class _SaveSheetState extends State<SaveSheet> {
  final Set<String> _busy = {};

  Future<void> _toggle(PostCollection c, bool add) async {
    final me = context.read<AuthProvider>().profile!;
    final repo = context.read<CollectionRepository>();
    setState(() => _busy.add(c.id));
    try {
      if (add) {
        await repo.addToCollection(me: me, post: widget.post, cid: c.id);
      } else {
        await repo.removeFromCollection(me: me, postId: widget.post.id, cid: c.id, post: widget.post);
      }
      if (mounted) showSnack(context, add ? 'Saved to "${c.name}"' : 'Removed from "${c.name}"');
    } catch (_) {
      if (mounted) showSnack(context, 'Could not update "${c.name}". Check your connection.', error: true);
    } finally {
      if (mounted) setState(() => _busy.remove(c.id));
    }
  }

  Future<void> _createNew() async {
    final cp = context.read<CollectionsProvider>();
    final name = await promptForName(
      context,
      title: 'New collection',
      confirmLabel: 'Create',
      validator: (v) => Validators.collectionName(v, existing: cp.names),
    );
    if (name == null || !mounted) return;
    final (id, err) = await cp.create(name);
    if (!mounted) return;
    if (err != null || id == null) {
      showSnack(context, err ?? 'Could not create the collection.', error: true);
      return;
    }
    await _toggle(PostCollection(id: id, name: name), true);
  }

  @override
  Widget build(BuildContext context) {
    final uid = context.read<AuthProvider>().profile!.uid;
    final cols = context.watch<CollectionsProvider>().collections;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: StreamBuilder<SavedRef?>(
          stream: context.read<CollectionRepository>().watchSavedRef(uid, widget.post.id),
          builder: (context, snap) {
            final ids = snap.data?.collectionIds ?? const <String>[];
            return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text('Save to collection', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              ),
              Flexible(
                child: ListView(shrinkWrap: true, children: [
                  for (final c in cols)
                    CheckboxListTile(
                      value: ids.contains(c.id),
                      onChanged: _busy.contains(c.id) ? null : (v) => _toggle(c, v ?? false),
                      title: Text(c.name),
                      subtitle: Text('${c.itemCount} saved'),
                      secondary: _busy.contains(c.id)
                          ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5))
                          : const Icon(Icons.folder_outlined),
                    ),
                ]),
              ),
              ListTile(
                leading: const Icon(Icons.add_circle_outline),
                title: const Text('New collection'),
                onTap: _createNew,
              ),
            ]);
          },
        ),
      ),
    );
  }
}
