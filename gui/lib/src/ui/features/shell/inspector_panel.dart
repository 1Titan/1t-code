import 'package:material_ui/material_ui.dart';

import '../../../application/application.dart';
import '../../../l10n.dart';
import '../../shared/shared.dart';
import '../../theme/theme.dart';
import '../orchestrator/orchestrator_panel.dart';

const double _inspectorButtonSize = 32;
const double _inspectorHeaderHeight = 44;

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
        borderRadius: BorderRadius.circular(t.radiusSm),
        onTap: () => controller.setInspectorTab(tab),
        child: AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : t.durationFast,
          curve: t.easeStandard,
          constraints: const BoxConstraints(minHeight: _inspectorButtonSize),
          alignment: Alignment.center,
          padding: EdgeInsets.symmetric(horizontal: t.space2),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: selected ? t.primary : t.transparent,
                width: 2,
              ),
            ),
          ),
          child: Text(
            _tabLabel(tab),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: selected ? t.text : t.textMuted,
              fontSize: t.textSm,
              fontWeight: selected ? t.weightSemibold : t.weightMedium,
              height: 1.4,
            ),
          ),
        ),
      ),
    );
  }

  Widget _headerAction(AppTokens t) {
    if (onClose != null) {
      return FocusRing(
        borderRadius: BorderRadius.circular(t.radiusSm),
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
    }
    if (onCollapse != null) {
      return FocusRing(
        borderRadius: BorderRadius.circular(t.radiusSm),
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
    }
    return const SizedBox.shrink();
  }

  Widget _header(AppTokens t) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: _inspectorHeaderHeight),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
        child: Row(
          children: [
            Expanded(
              child: Text(
                tr('gui.shell.inspector.title'),
                key: const Key('inspector-title'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: t.textMuted,
                  fontSize: t.textMeta,
                  fontWeight: t.weightMedium,
                  height: 1.4,
                ),
              ),
            ),
            _headerAction(t),
          ],
        ),
      ),
    );
  }

  Widget _tabs(BuildContext context, AppTokens t, InspectorTab current) {
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: t.borderHairline)),
      ),
      padding: EdgeInsets.symmetric(horizontal: t.space2),
      child: Row(
        children: [
          for (final tab in InspectorTab.values)
            _tab(context, t, tab, tab == current),
        ],
      ),
    );
  }

  Widget _content() {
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
            color: t.panel,
            border: Border(left: BorderSide(color: t.borderHairline)),
          ),
          child: SafeArea(
            left: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _header(t),
                _tabs(context, t, controller.inspectorTab),
                Expanded(child: _content()),
              ],
            ),
          ),
        );
      },
    );
  }
}
