import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/utils/validators.dart';
import '../../models/post.dart';
import '../../repositories/post_repository.dart';
import '../../widgets/common.dart';

class EditPostScreen extends StatefulWidget {
  const EditPostScreen({super.key, required this.post});
  final Post post;
  @override
  State<EditPostScreen> createState() => _EditPostScreenState();
}

class _EditPostScreenState extends State<EditPostScreen> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.post.title);
  late final _desc = TextEditingController(text: widget.post.description);
  late String _category = widget.post.category;
  late bool _public = widget.post.isPublic;
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await context.read<PostRepository>().update(widget.post,
          title: _title.text, description: _desc.text, category: _category, isPublic: _public);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context);
      messenger.showSnackBar(const SnackBar(content: Text('Post updated')));
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      showSnack(context, 'Could not save changes. Check your connection.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Edit post')),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            TextFormField(
              controller: _title,
              enabled: !_saving,
              maxLength: 80,
              decoration: const InputDecoration(labelText: 'Title'),
              validator: Validators.title,
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _desc,
              enabled: !_saving,
              maxLength: 500,
              maxLines: 4,
              decoration: const InputDecoration(labelText: 'Description', alignLabelWithHint: true),
              validator: Validators.description,
            ),
            const SizedBox(height: 8),
            const Text('Category', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            CategoryChips(selected: _category, showAll: false, padding: EdgeInsets.zero, onSelected: (c) => setState(() => _category = c ?? _category)),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Public'),
              subtitle: Text(_public ? 'Anyone can find it' : 'Hidden. People who saved it will see it as unavailable'),
              value: _public,
              onChanged: _saving ? null : (v) => setState(() => _public = v),
            ),
            const Text('The image itself cannot be changed. Upload a new post to use a different image.'),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.5)) : const Text('Save changes'),
            ),
          ]),
        ),
      ),
    );
  }
}
