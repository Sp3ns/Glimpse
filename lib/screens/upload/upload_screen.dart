import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../core/utils/validators.dart';
import '../../models/post.dart';
import '../../providers/auth_provider.dart';
import '../../providers/shell_controller.dart';
import '../../providers/upload_provider.dart';
import '../../widgets/common.dart';
import '../../widgets/post_widgets.dart';

class UploadScreen extends StatefulWidget {
  const UploadScreen({super.key});
  @override
  State<UploadScreen> createState() => _UploadScreenState();
}

class _UploadScreenState extends State<UploadScreen> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _desc = TextEditingController();
  String? _category;
  bool _categoryError = false, _public = true;

  @override
  void initState() {
    super.initState();
    _public = !(context.read<AuthProvider>().profile?.defaultPrivate ?? false);
  }

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final up = context.read<UploadProvider>();
    final formOk = _form.currentState!.validate();
    final imageOk = up.image != null;
    final catOk = _category != null;
    setState(() => _categoryError = !catOk);
    if (!imageOk) {
      showSnack(context, 'Please choose an image first.', error: true);
    }
    if (!formOk || !imageOk || !catOk) return;

    final post = await up.publish(
      title: _title.text,
      description: _desc.text,
      category: _category!,
      isPublic: _public,
    );
    if (!mounted) return;
    if (post == null) {
      if (up.cancelled) {
        showSnack(context, 'Upload cancelled. Your details are still here.');
      } else if (up.publishError != null) {
        showSnack(context, up.publishError!, error: true);
      }
      return;
    }
    final wasPublic = _public;
    _title.clear();
    _desc.clear();
    setState(() => _category = null);
    // Back to Home immediately, then confirm the upload with an option to open the new post.
    context.read<ShellController>().select(ShellController.home);
    await _showPublished(post, isPublic: wasPublic);
  }

  Future<void> _showPublished(Post post, {required bool isPublic}) => showDialog<void>(
        context: context,
        builder: (ctx) {
          final t = Theme.of(ctx);
          return AlertDialog(
            icon: Icon(Icons.check_circle_rounded, size: 44, color: t.colorScheme.primary),
            title: const Text('Post published'),
            content: Text(
              isPublic
                  ? 'Your image is live. Everyone can now discover and save it.'
                  : 'Saved as a private post. Only you can see it.',
              textAlign: TextAlign.center,
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Done')),
              FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size(112, 44)),
                onPressed: () {
                  Navigator.pop(ctx);
                  openPost(context, post);
                },
                icon: const Icon(Icons.visibility_outlined, size: 18),
                label: const Text('View'),
              ),
            ],
          );
        },
      );

  @override
  Widget build(BuildContext context) {
    final up = context.watch<UploadProvider>();
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Upload', style: TextStyle(fontWeight: FontWeight.w800))),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Form(
              key: _form,
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: [
                Text('Share a glimpse', style: t.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text('One image, a clear title and a category. That is all it takes.',
                    style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant)),
                const SizedBox(height: 16),
                _picker(context, up),
                if (up.imageError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(children: [
                      Icon(Icons.error_outline, size: 18, color: t.colorScheme.error),
                      const SizedBox(width: 6),
                      Expanded(child: Text(up.imageError!, style: TextStyle(color: t.colorScheme.error))),
                    ]),
                  ),
                const SizedBox(height: 20),
                _sectionLabel(t, 'Details'),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _title,
                  enabled: !up.busy,
                  maxLength: 80,
                  textInputAction: TextInputAction.next,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(labelText: 'Title', hintText: 'Give your image a clear title'),
                  validator: Validators.title,
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _desc,
                  enabled: !up.busy,
                  maxLength: 500,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(labelText: 'Description (optional)', alignLabelWithHint: true),
                  validator: Validators.description,
                ),
                const SizedBox(height: 12),
                _sectionLabel(t, 'Category'),
                const SizedBox(height: 10),
                CategoryChips(
                  selected: _category,
                  showAll: false,
                  padding: EdgeInsets.zero,
                  onSelected: (c) {
                    if (!up.busy) {
                      setState(() {
                        _category = c;
                        _categoryError = false;
                      });
                    }
                  },
                ),
                if (_categoryError)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text('Choose a category', style: TextStyle(color: t.colorScheme.error)),
                  ),
                const SizedBox(height: 16),
                _sectionLabel(t, 'Visibility'),
                Container(
                  margin: const EdgeInsets.only(top: 10),
                  decoration: BoxDecoration(
                    color: t.colorScheme.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: t.colorScheme.outlineVariant),
                  ),
                  child: SwitchListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                    title: const Text('Make this post public', style: TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(_public ? 'Anyone on Glimpse can find, view and save it' : 'Only you can see it'),
                    value: _public,
                    onChanged: up.busy ? null : (v) => setState(() => _public = v),
                  ),
                ),
                const SizedBox(height: 20),
                if (up.busy) _progress(context, up),
                if (up.publishError != null && !up.busy)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: t.colorScheme.errorContainer, borderRadius: BorderRadius.circular(12)),
                    child: Row(children: [
                      Icon(Icons.error_outline, color: t.colorScheme.error),
                      const SizedBox(width: 10),
                      Expanded(child: Text(up.publishError!, style: TextStyle(color: t.colorScheme.onErrorContainer))),
                    ]),
                  ),
                FilledButton.icon(
                  onPressed: up.busy ? null : _submit,
                  icon: const Icon(Icons.cloud_upload_outlined),
                  label: Text(up.busy ? 'Publishing...' : 'Publish'),
                ),
                if (up.status == UploadStatus.uploading) ...[
                  const SizedBox(height: 8),
                  TextButton(onPressed: up.cancel, child: const Text('Cancel upload')),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _sectionLabel(ThemeData t, String s) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(s.toUpperCase(),
            style: t.textTheme.labelMedium?.copyWith(
              color: t.colorScheme.primary,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.9,
            )),
      );

  Widget _progress(BuildContext context, UploadProvider up) {
    final uploading = up.status == UploadStatus.uploading;
    final pct = (up.progress * 100).clamp(0, 100).round();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(uploading ? 'Uploading image... $pct%' : 'Publishing to Glimpse...'),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(minHeight: 8, value: uploading ? up.progress : null),
        ),
      ]),
    );
  }

  Widget _picker(BuildContext context, UploadProvider up) {
    final t = Theme.of(context);
    if (up.image == null) {
      return Material(
        color: t.colorScheme.surface,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: up.busy ? null : () => up.pick(ImageSource.gallery),
          child: Container(
            constraints: const BoxConstraints(minHeight: 220),
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: up.imageError != null ? t.colorScheme.error : t.colorScheme.outlineVariant),
            ),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: t.colorScheme.primaryContainer, shape: BoxShape.circle),
                child: Icon(Icons.add_photo_alternate_outlined, size: 36, color: t.colorScheme.primary),
              ),
              const SizedBox(height: 12),
              const Text('Choose an image to share', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text('JPG, PNG, WEBP or HEIC, up to 10 MB',
                  style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
              const SizedBox(height: 14),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(minimumSize: const Size(130, 44)),
                  onPressed: up.busy ? null : () => up.pick(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: Text(kIsWeb ? 'Browse files' : 'Gallery'),
                ),
                if (!kIsWeb) ...[
                  const SizedBox(width: 12),
                  FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(minimumSize: const Size(130, 44)),
                    onPressed: up.busy ? null : () => up.pick(ImageSource.camera),
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: const Text('Camera'),
                  ),
                ],
              ]),
            ]),
          ),
        ),
      );
    }
    return Stack(children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 360),
          child: SizedBox(
            width: double.infinity,
            child: Image.memory(
              up.image!.bytes,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) => Container(
                height: 200,
                color: t.colorScheme.surfaceContainerHighest,
                alignment: Alignment.center,
                child: const Text('Preview not available for this file, but it can still be uploaded.'),
              ),
            ),
          ),
        ),
      ),
      if (!up.busy)
        Positioned(
          top: 8,
          right: 8,
          child: Row(children: [
            IconButton.filledTonal(tooltip: 'Choose a different image', icon: const Icon(Icons.swap_horiz), onPressed: () => up.pick(ImageSource.gallery)),
            const SizedBox(width: 4),
            IconButton.filledTonal(tooltip: 'Remove image', icon: const Icon(Icons.close), onPressed: up.clear),
          ]),
        ),
    ]);
  }
}
