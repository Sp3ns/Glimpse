import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart' show kIsWeb, debugPrint;
import 'package:flutter/material.dart';
import '../core/constants.dart';
import '../core/theme.dart';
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
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(color: t.colorScheme.primaryContainer.withValues(alpha: 0.55), shape: BoxShape.circle),
            child: Icon(icon, size: 40, color: t.colorScheme.primary),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(title, textAlign: TextAlign.center, style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          if (message != null) ...[
            const SizedBox(height: AppSpacing.xs),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 340),
              child: Text(message!,
                  textAlign: TextAlign.center,
                  style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant)),
            ),
          ],
          if (actionLabel != null) ...[
            const SizedBox(height: AppSpacing.lg),
            FilledButton.tonal(onPressed: onAction, child: Text(actionLabel!)),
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
      foregroundImage: url.isEmpty
          ? null
          : (kIsWeb
              ? NetworkImage(url, webHtmlElementStrategy: WebHtmlElementStrategy.prefer) as ImageProvider
              : CachedNetworkImageProvider(url)),
      // A broken/expired photo URL must fall back to the initials, not throw.
      onForegroundImageError: url.isEmpty ? null : (_, __) {},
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

/// Floating feedback message. Error and success states differ by icon AND wording,
/// never by colour alone (the icon is always accompanied by the message text).
void showSnack(BuildContext context, String message,
    {bool error = false, String? actionLabel, VoidCallback? onAction}) {
  final s = Theme.of(context).colorScheme;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      duration: Duration(seconds: actionLabel == null ? 4 : 7),
      content: Row(children: [
        Icon(error ? Icons.error_outline : Icons.check_circle_outline,
            color: error ? s.error : AppColors.success),
        const SizedBox(width: 12),
        Expanded(child: Text(message, style: const TextStyle(color: AppColors.offWhite))),
      ]),
      action: actionLabel == null
          ? null
          : SnackBarAction(label: actionLabel, textColor: AppColors.softPink, onPressed: onAction ?? () {}),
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
  Widget build(BuildContext context) => AppNetworkImage(url: post.thumb(width), fit: fit);
}


/// Network image that works on Web and mobile.
/// Web: uses a plain HTML <img> element, which keeps working when the image host sends no CORS headers
/// (the canvas-based loader would fail with "Image unavailable"). Mobile: cached_network_image.
class AppNetworkImage extends StatelessWidget {
  const AppNetworkImage({super.key, required this.url, this.fit = BoxFit.cover, this.placeholder, this.error});
  final String url;
  final BoxFit fit;
  final Widget? placeholder;
  final Widget? error;

  @override
  Widget build(BuildContext context) {
    final bg = ColoredBox(color: Theme.of(context).colorScheme.surfaceContainerHighest);
    final ph = placeholder ?? bg;
    final err = error ?? const ImageUnavailable();
    if (kIsWeb) {
      return Image.network(
        url,
        fit: fit,
        webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
        loadingBuilder: (c, child, progress) => progress == null ? child : ph,
        errorBuilder: (c, e, st) {
          debugPrint('Image failed to load: $url ($e)');
          return err;
        },
      );
    }
    return CachedNetworkImage(
      imageUrl: url,
      fit: fit,
      fadeInDuration: const Duration(milliseconds: 200),
      placeholder: (c, _) => ph,
      errorWidget: (c, _, __) => err,
    );
  }
}
