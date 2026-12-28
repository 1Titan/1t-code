import 'package:material_ui/material_ui.dart';

import '../../../application/application.dart';
import '../../../l10n.dart';
import '../../shared/shared.dart';
import '../../theme/theme.dart';
import '../orchestrator/orchestrator_panel.dart';

const double _inspectorTabRadius = 10;
const double _inspectorButtonSize = 32;

/// 右侧检查器：子代理 / 待办 / 用量三页签，使用 IndexedStack 保留滚动位置。
class InspectorPanel extends StatelessWidget {
  /// 创建检查器面板。
  const InspectorPanel({
    super.key,
    required this.controller,
    this.onClose,
    this.onCollapse,
  });

  /// 应用控制器。
  final AppController controller;

  /// 抽屉模式下的关闭回调；为空时不显示关闭按钮。
  final VoidCallback? onClose;

  /// 宽屏模式下的折叠回调（提供时显示折叠图标按钮）。
  final VoidCallback? onCollapse;

  String _tabLabel(InspectorTab tab) => switch (tab) {
    InspectorTab.agents => tr('gui.shell.inspector.tabs.orchestrator'),
    InspectorTab.todos => tr('gui.shell.inspector.tabs.todos'),
    InspectorTab.stats => tr('gui.shell.inspector.tabs.stats'),
  };

  Widget _tab(
    BuildContext context,
    AppTokens t,
    InspectorTab tab,
    bool selected,
  ) {
    return Expanded(
      child: FocusableAction(
        key: Key('inspector-tab-${tab.name}'),
        semanticLabel: _tabLabel(tab),
        selected: selected,
        borderRadius: BorderRadius.circular(_inspectorTabRadius - 2),
        onTap: () => controller.setInspectorTab(tab),
        child: AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : t.durationFast,
          curve: t.easeStandard,
          constraints: const BoxConstraints(minHeight: 30),
          alignment: Alignment.center,
          padding: EdgeInsets.symmetric(
            horizontal: t.space2,
            vertical: t.space1,
          ),
          decoration: BoxDecoration(
            color: selected ? t.surfaceRaised : t.surface.withValues(alpha: 0),
            borderRadius: BorderRadius.circular(_inspectorTabRadius - 2),
            boxShadow: selected ? [t.shadowSm] : null,
          ),
          child: Text(
            _tabLabel(tab),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: selected ? t.primary : t.textMuted,
              fontSize: t.textBody,
              fontWeight: selected ? t.weightSemibold : t.weightMedium,
              height: t.lineHeightSm / t.textBody,
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(AppTokens t) {
    final Widget? action;
    if (onClose != null) {
      action = FocusRing(
        child: IconButton(
          key: const Key('inspector-close'),
          tooltip: tr('gui.shared.close'),
          onPressed: onClose,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints.tightFor(
            width: _inspectorButtonSize,
            height: _inspectorButtonSize,
          ),
          iconSize: 18,
          icon: Icon(Icons.close, size: 18, color: t.textMuted),
        ),
      );
    } else if (onCollapse != null) {
      action = FocusRing(
        child: IconButton(
          key: const Key('inspector-collapse'),
          tooltip: tr('gui.shell.inspector.toggle'),
          onPressed: onCollapse,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints.tightFor(
            width: _inspectorButtonSize,
            height: _inspectorButtonSize,
          ),
          iconSize: 18,
          icon: Icon(
            Icons.keyboard_double_arrow_right,
            size: 18,
            color: t.textMuted,
          ),
        ),
      );
    } else {
      action = null;
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              tr('gui.shell.inspector.title'),
              key: const Key('inspector-title'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: t.text,
                fontSize: t.textSection,
                fontWeight: t.weightSemibold,
                height: t.lineHeightLg / t.textSection,
              ),
            ),
          ),
          ?action,
        ],
      ),
    );
  }

  Widget _tabs(BuildContext context, AppTokens t, InspectorTab current) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: t.space4),
      child: Container(
        constraints: const BoxConstraints(minHeight: 36),
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(_inspectorTabRadius),
          border: Border.all(color: t.borderSubtle),
        ),
        child: Row(
          children: [
            for (final tab in InspectorTab.values)
              _tab(context, t, tab, tab == current),
          ],
        ),
      ),
    );
  }

  Widget _content(AppTokens t) {
    final chat = controller.chat;
    final orchestrator = controller.orchestrator;
    return IndexedStack(
      index: controller.inspectorTab.index,
      children: [
        OrchestratorPanel(
          view: orchestrator.view,
          onSelectAgent: orchestrator.selectAgent,
          onExit: orchestrator.exit,
          error: orchestrator.error,
        ),
        TodosPanel(todos: chat.todos),
        StatsPanel(
          snapshot: chat.isAttached ? chat.snapshot : null,
          sessionPath: controller.cwd,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return ListenableBuilder(
      listenable: Listenable.merge([
        controller,
        controller.chat,
        controller.orchestrator,
        controller.sessions,
      ]),
      builder: (context, _) {
        return Container(
          key: const Key('inspector-panel'),
          decoration: BoxDecoration(
            color: t.canvas,
            border: Border(left: BorderSide(color: t.borderSubtle)),
          ),
          child: SafeArea(
            left: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _header(t),
                _tabs(context, t, controller.inspectorTab),
                SizedBox(height: t.space2),
                Expanded(child: _content(t)),
              ],
            ),
          ),
        );
      },
    );
  }
}
