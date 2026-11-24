import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/feed_provider.dart';
import 'post_card.dart';

/// Feed sociale.
class FeedScreen extends StatefulWidget {
  const FeedScreen({super.key});

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  @override
  void initState() {
    super.initState();
    final feed = context.read<FeedProvider>();
    if (feed.posts.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => feed.load());
    }
  }

  @override
  Widget build(BuildContext context) {
    final feed = context.watch<FeedProvider>();
    if (feed.posts.isEmpty) {
      return Center(
        child: feed.isLoading
            ? const CircularProgressIndicator()
            : const Text('Ancora nessun post: pubblica il primo!'),
      );
    }
    final notice = feed.notice;
    return RefreshIndicator(
      onRefresh: feed.load,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
        itemCount: feed.posts.length + (notice == null ? 0 : 1),
        separatorBuilder: (_, _) => const SizedBox(height: 14),
        itemBuilder: (context, index) {
          if (notice != null && index == 0) return _Notice(notice);
          final post = feed.posts[index - (notice == null ? 0 : 1)];
          return PostCard(key: ValueKey(post.id), post: post);
        },
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.citrus.withValues(alpha: 0.25),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            const Icon(Icons.cloud_off, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text(text)),
          ],
        ),
      );
}
