import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../core/constants.dart';
import '../models/post.dart';

class LoadingView extends StatelessWidget {
  const LoadingView({super.key, this.label});
  final String? label;
  @override
  Widget build(BuildContext context) => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const CircularProgressIndicator(),
          if (label != null) ...[const SizedBox(height: 16), Text(label!)],
        ]),
      );
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.message, this.actionLabel, this.onAction});
  final IconData icon;
  final String title;
  final String? message, actionLabel;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 56, color: t.colorScheme.outline),
          const SizedBox(height: 16),
          Text(title, textAlign: TextAlign.center, style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          if (message != null) ...[
            const SizedBox(height: 8),
            Text(message!, textAlign: TextAlign.center, style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant)),
          ],
          if (actionLabel != null) ...[
            const SizedBox(height: 20),
            FilledButton.tonal(
              onPressed: onAction,
              style: FilledButton.styleFrom(minimumSize: const Size(180, 48)),
              child: Text(actionLabel!),
            ),
          ],
        ]),
      ),
    );
  }
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.message, this.onRetry});
  final String message;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) => EmptyState(
        icon: Icons.cloud_off_rounded,
        title: 'Something went wrong',
        message: message,
        actionLabel: onRetry == null ? null : 'Try again',
        onAction: onRetry,
      );
}

class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, required this.url, required this.name, this.radius = 20});
  final String url, name;
  final double radius;
  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final initial = name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
    return CircleAvatar(
      radius: radius,
      backgroundColor: s.primaryContainer,
      foregroundImage: url.isEmpty ? null : CachedNetworkImageProvider(url),
      child: Text(initial, style: TextStyle(color: s.onPrimaryContainer, fontWeight: FontWeight.w700, fontSize: radius * 0.8)),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.subtitle, this.onSeeAll});
  final String title;
  final String? subtitle;
  final VoidCallback? onSeeAll;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 8, 8),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: t.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            if (subtitle != null)
              Text(subtitle!, style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
          ]),
        ),
        if (onSeeAll != null) TextButton(onPressed: onSeeAll, child: const Text('See all')),
      ]),
    );
  }
}

void showSnack(BuildContext context, String message, {bool error = false}) {
  final s = Theme.of(context).colorScheme;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Row(children: [
        Icon(error ? Icons.error_outline : Icons.check_circle_outline, color: error ? s.error : s.primaryContainer),
        const SizedBox(width: 12),
        Expanded(child: Text(message, style: TextStyle(color: s.onInverseSurface))),
      ]),
    ));
}

class CategoryChips extends StatelessWidget {
  const CategoryChips({
    super.key,
    required this.selected,
    required this.onSelected,
    this.showAll = true,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
  });
  final String? selected;
  final ValueChanged<String?> onSelected;
  final bool showAll;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: padding,
        child: Row(children: [
          if (showAll)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(label: const Text('All'), selected: selected == null, onSelected: (_) => onSelected(null)),
            ),
          for (final c in kCategories)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                avatar: Icon(c.icon, size: 18),
                label: Text(c.name),
                selected: selected == c.name,
                onSelected: (_) => onSelected(showAll && selected == c.name ? null : c.name),
              ),
            ),
        ]),
      );
}

class ImageUnavailable extends StatelessWidget {
  const ImageUnavailable({super.key});
  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return ColoredBox(
      color: s.surfaceContainerHighest,
      child: Center(
        child: FittedBox(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.broken_image_outlined, color: s.outline),
              Text('Image unavailable', style: TextStyle(color: s.outline, fontSize: 11)),
            ]),
          ),
        ),
      ),
    );
  }
}

class PostImage extends StatelessWidget {
  const PostImage({super.key, required this.post, this.width = 600, this.fit = BoxFit.cover});
  final Post post;
  final int width;
  final BoxFit fit;
  @override
  Widget build(BuildContext context) => CachedNetworkImage(
        imageUrl: post.thumb(width),
        fit: fit,
        fadeInDuration: const Duration(milliseconds: 200),
        placeholder: (c, _) => ColoredBox(color: Theme.of(c).colorScheme.surfaceContainerHighest),
        errorWidget: (c, _, __) => const ImageUnavailable(),
      );
}
