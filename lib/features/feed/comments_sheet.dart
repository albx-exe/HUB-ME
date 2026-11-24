import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/format_utils.dart';
import '../../providers/feed_provider.dart';
import '../../providers/session_provider.dart';
import '../../services/jsonbin_service.dart';

Future<void> showCommentsSheet(BuildContext context, String postId) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (_) => _CommentsSheet(postId: postId),
    );

class _CommentsSheet extends StatefulWidget {
  const _CommentsSheet({required this.postId});
  final String postId;

  @override
  State<_CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<_CommentsSheet> {
  final _controller = TextEditingController();
  bool _isSending = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final feed = context.read<FeedProvider>();
    final user = context.read<SessionProvider>().user;
    final post = feed.postById(widget.postId);
    final text = _controller.text.trim();
    if (text.isEmpty || user == null || post == null) return;
    setState(() {
      _isSending = true;
      _error = null;
    });
    try {
      await feed.addComment(post, user, text);
      _controller.clear();
    } on JsonBinException catch (error) {
      _error = error.message;
    }
    if (mounted) setState(() => _isSending = false);
  }

  @override
  Widget build(BuildContext context) {
    final post = context.watch<FeedProvider>().postById(widget.postId);
    final comments = post?.comments ?? const [];
    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.5,
          child: Column(
            children: [
              Text('Commenti', style: Theme.of(context).textTheme.titleMedium),
              Expanded(
                child: comments.isEmpty
                    ? const Center(child: Text('Scrivi il primo commento.'))
                    : ListView(
                        children: [
                          for (final comment in comments)
                            ListTile(
                              title: Text(
                                comment.authorName,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700),
                              ),
                              subtitle: Text(comment.text),
                              trailing: Text(
                                formatAge(comment.createdAt, DateTime.now()),
                                style:
                                    const TextStyle(color: AppColors.muted),
                              ),
                            ),
                        ],
                      ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _controller,
                        maxLength: 300,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          hintText: 'Aggiungi un commento',
                          errorText: _error,
                          counterText: '',
                        ),
                        onSubmitted: (_) => _send(),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Invia',
                      onPressed: _isSending ? null : _send,
                      icon: const Icon(Icons.send, color: AppColors.strait),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
