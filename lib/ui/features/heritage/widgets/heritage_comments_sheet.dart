import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../data/session_profile.dart';
import '../../../../data/wiring.dart';
import '../../../../domain/models/heritage_post.dart';
import '../../../core/app_feedback.dart';

class HeritageCommentsSheet extends ConsumerStatefulWidget {
  const HeritageCommentsSheet({required this.post, super.key});

  final HeritagePost post;

  @override
  ConsumerState<HeritageCommentsSheet> createState() =>
      _HeritageCommentsSheetState();
}

class _HeritageCommentsSheetState extends ConsumerState<HeritageCommentsSheet> {
  final _input = TextEditingController();
  List<HeritageComment> _comments = const [];
  bool _loading = true;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final api = ref.read(apiClientProvider);
    try {
      final rows = await api.guard(api.listHeritageComments(widget.post.id));
      if (!mounted) return;
      setState(() {
        _comments = rows;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    final api = ref.read(apiClientProvider);
    try {
      final created = await api.guard(
        api.addHeritageComment(widget.post.id, text),
      );
      if (!mounted) return;
      _input.clear();
      setState(() {
        _comments = [..._comments, created];
        _sending = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _sending = false);
      showAppSnack(context, error.toString(), tone: AppFeedbackTone.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final profile = ref.watch(sessionProfileProvider);
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    final compact = MediaQuery.sizeOf(context).width < 520;

    return Padding(
      padding: EdgeInsets.fromLTRB(compact ? 12 : 16, 0, compact ? 12 : 16, 10 + bottom),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: SizedBox(
            height: MediaQuery.sizeOf(context).height * (compact ? 0.62 : 0.65),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Text(
                      'Bình luận (${_comments.length})',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        fontSize: compact ? 14.5 : 16,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => Navigator.pop(context, _comments.length),
                      icon: const Icon(Icons.close_rounded, size: 20),
                    ),
                  ],
                ),
                const Divider(height: 1),
                Expanded(
                  child: _loading
                      ? const Center(child: CircularProgressIndicator())
                      : _error != null
                      ? Center(
                          child: Text(
                            _error!,
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: compact ? 12.5 : 13.5),
                          ),
                        )
                      : _comments.isEmpty
                      ? Center(
                          child: Text(
                            'Chưa có bình luận nào. Hãy là người đầu tiên!',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontSize: compact ? 12.5 : 13.5,
                              color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          itemCount: _comments.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final item = _comments[index];
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                CircleAvatar(
                                  radius: compact ? 13 : 15,
                                  backgroundColor: theme.colorScheme.primary
                                      .withValues(alpha: 0.14),
                                  child: Text(
                                    item.authorName.isNotEmpty
                                        ? item.authorName[0].toUpperCase()
                                        : 'N',
                                    style: TextStyle(
                                      fontSize: compact ? 10.5 : 12,
                                      fontWeight: FontWeight.w800,
                                      color: theme.colorScheme.primary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Container(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: compact ? 10 : 12,
                                      vertical: compact ? 6 : 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: theme.colorScheme.surfaceContainerHighest
                                          .withValues(alpha: 0.5),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.authorName,
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: compact ? 12 : 13,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          item.body,
                                          style: TextStyle(
                                            fontSize: compact ? 12.5 : 13.5,
                                            height: 1.38,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                ),
                if (widget.post.status != 'approved')
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'Bài viết đang chờ duyệt nên tạm khoá bình luận.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: compact ? 12 : 13),
                    ),
                  )
                else if (!profile.isSignedIn)
                  OutlinedButton(
                    onPressed: () {
                      Navigator.pop(context, _comments.length);
                      context.push('/login?next=/heritage');
                    },
                    child: Text(
                      'Đăng nhập để bình luận',
                      style: TextStyle(fontSize: compact ? 12.5 : 13.5),
                    ),
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _input,
                          enabled: !_sending,
                          style: TextStyle(fontSize: compact ? 13 : 14),
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _send(),
                          decoration: InputDecoration(
                            hintText: 'Viết bình luận...',
                            hintStyle: TextStyle(fontSize: compact ? 12.5 : 13.5),
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: compact ? 9 : 11,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      IconButton.filled(
                        visualDensity: compact ? VisualDensity.compact : VisualDensity.standard,
                        onPressed: _sending ? null : _send,
                        icon: _sending
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Icon(Icons.send_rounded, size: compact ? 18 : 20),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
