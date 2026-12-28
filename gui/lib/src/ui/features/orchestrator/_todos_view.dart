import 'package:material_ui/material_ui.dart';

import '../../../domain/domain.dart';
import '../../../l10n.dart';
import '../../shared/shared.dart';
import '../../theme/theme.dart';
import '_orch_common.dart';
import '_orch_row.dart';

const _progressHeight = 4.0;
const _progressTopGap = 8.0;
const _listTopGap = 12.0;

/// TodosPanel 的内容体：标题 + 进度数字 + 4px 细进度条 + 三态行列表。
class TodosContent extends StatelessWidget {
  /// 创建待办内容。
  const TodosContent({
    super.key,
    required this.todos,
    required this.loading,
    this.error,
    this.onRetry,
  });

  /// 待办列表。
  final List<TodoView> todos;

  /// 是否加载中。
  final bool loading;

  /// 错误消息（i18n key 或纯文本）。
  final String? error;

  /// 重试回调。
  final VoidCallback? onRetry;

  int get _done => todos.where((todo) => todo.status == 'completed').length;

  Widget _header(AppTokens t, bool showProgress) {
    return Row(
      children: [
        Expanded(
          child: Text(
            tr('gui.todos.panel.title'),
            style: orchTextStyle(
              t,
              fontSize: t.textSection,
              fontWeight: t.weightSemibold,
              height: t.leadingSnug,
            ),
          ),
        ),
        if (showProgress) ...[
          SizedBox(width: t.space2),
          Text(
            tr(
              'gui.todos.progress',
              vars: {'done': '$_done', 'total': '${todos.length}'},
            ),
            style: orchMonoStyle(t, fontSize: t.textMeta, color: t.textMuted),
          ),
        ],
      ],
    );
  }

  Widget _progressBar(AppTokens t, bool showProgress) {
    if (!showProgress) return const SizedBox.shrink();
    final value = todos.isEmpty ? 0.0 : _done / todos.length;
    return Padding(
      padding: const EdgeInsets.only(top: _progressTopGap),
      child: Semantics(
        container: true,
        label: tr(
          'gui.todos.progress.semantics',
          vars: {'done': '$_done', 'total': '${todos.length}'},
        ),
        child: ExcludeSemantics(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(t.radiusFull),
            child: LinearProgressIndicator(
              value: value,
              minHeight: _progressHeight,
              color: t.primary,
              backgroundColor: t.rowHover,
            ),
          ),
        ),
      ),
    );
  }

  Widget _states() {
    if (loading) {
      return LoadingState(
        label: tr('gui.todos.loading'),
        skeleton: true,
        lines: 3,
      );
    }
    if (error != null) {
      return ErrorState(
        title: tr('gui.todos.error.title'),
        message: orchLocalize(error!),
        onRetry: onRetry,
      );
    }
    if (todos.isEmpty) {
      return EmptyState(
        icon: Icons.checklist_outlined,
        title: tr('gui.todos.empty.title'),
        body: tr('gui.todos.empty.body'),
      );
    }
    return const SizedBox.shrink();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final showProgress = !loading && error == null && todos.isNotEmpty;
    return SingleChildScrollView(
      padding: EdgeInsets.all(t.space4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _header(t, showProgress),
          _progressBar(t, showProgress),
          const SizedBox(height: _listTopGap),
          if (showProgress) _TodoList(todos: todos) else _states(),
        ],
      ),
    );
  }
}

class _TodoList extends StatelessWidget {
  const _TodoList({required this.todos});

  final List<TodoView> todos;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: tr('gui.todos.panel.title'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < todos.length; i++) ...[
            if (i > 0) const OrchDivider(),
            _TodoRow(todo: todos[i], index: i),
          ],
        ],
      ),
    );
  }
}

class _TodoRow extends StatelessWidget {
  const _TodoRow({required this.todo, required this.index});

  final TodoView todo;
  final int index;

  String get _status => switch (todo.status) {
    'completed' => 'completed',
    'in_progress' => 'in_progress',
    _ => 'pending',
  };

  String get _statusLabel {
    switch (_status) {
      case 'completed':
        return tr('gui.todos.status.completed');
      case 'in_progress':
        return tr('gui.todos.status.in_progress');
      default:
        return tr('gui.todos.status.pending');
    }
  }

  String get _displayText {
    if (_status == 'in_progress') {
      final active = todo.activeForm?.trim();
      if (active != null && active.isNotEmpty) return active;
    }
    return todo.content;
  }

  Widget _glyph(AppTokens t, bool reduceMotion) {
    switch (_status) {
      case 'completed':
        return Icon(Icons.check_circle, size: t.iconSm, color: t.successText);
      case 'in_progress':
        if (reduceMotion) {
          return Icon(Icons.timelapse, size: t.iconSm, color: t.primary);
        }
        return SizedBox(
          width: t.iconSm,
          height: t.iconSm,
          child: CircularProgressIndicator(strokeWidth: 2, color: t.primary),
        );
      default:
        return Icon(
          Icons.radio_button_unchecked,
          size: t.iconSm,
          color: t.textMuted,
        );
    }
  }

  TextStyle _textStyle(AppTokens t, bool completed, bool inProgress) {
    return orchTextStyle(
      t,
      fontSize: t.textBody,
      color: completed ? t.textMuted : t.text,
      fontWeight: inProgress ? t.weightSemibold : t.weightRegular,
      height: t.leadingNormal,
    ).copyWith(decoration: completed ? TextDecoration.lineThrough : null);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final text = _displayText;
    final completed = _status == 'completed';
    final inProgress = _status == 'in_progress';
    return Semantics(
      container: true,
      label: _statusLabel,
      child: ConstrainedBox(
        key: ValueKey('v3-todo-row-$index'),
        constraints: const BoxConstraints(minHeight: 36),
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: t.space1),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: t.iconSm,
                height: t.iconSm,
                child: Center(child: _glyph(t, reduceMotion)),
              ),
              SizedBox(width: t.space2),
              Expanded(
                child: Tooltip(
                  message: text,
                  child: Text(
                    text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: _textStyle(t, completed, inProgress),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
