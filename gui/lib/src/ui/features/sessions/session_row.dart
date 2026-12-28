part of 'session_drawer.dart';

const double _sessionRowRadius = 6;
const double _sessionRowMinHeight = 38;
const double _selectedBarWidth = 2;
const double _runningDotSize = 6;

class _SessionRow extends StatefulWidget {
  const _SessionRow({
    required this.session,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.running,
    required this.onTap,
  });

  final SessionSummary session;
  final String title;
  final String subtitle;
  final bool selected;
  final bool running;
  final VoidCallback onTap;

  @override
  State<_SessionRow> createState() => _SessionRowState();
}

class _SessionRowState extends State<_SessionRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final selected = widget.selected;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final duration = reduceMotion ? Duration.zero : t.durationFast;
    final background = selected
        ? t.rowSelected
        : _hovered
        ? t.rowHover
        : t.transparent;
    final semanticLabel = widget.subtitle.isEmpty
        ? widget.title
        : '${widget.title}, ${widget.subtitle}';
    return Tooltip(
      message: widget.title,
      excludeFromSemantics: true,
      waitDuration: const Duration(milliseconds: 600),
      child: FocusableAction(
        key: Key('session-item-${widget.session.sessionId}'),
        semanticLabel: semanticLabel,
        selected: selected,
        borderRadius: BorderRadius.circular(_sessionRowRadius),
        onTap: widget.onTap,
        child: MouseRegion(
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: AnimatedContainer(
            duration: duration,
            curve: t.easeStandard,
            constraints: const BoxConstraints(minHeight: _sessionRowMinHeight),
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(_sessionRowRadius),
            ),
            child: Stack(
              children: [
                if (selected)
                  Positioned(
                    left: 0,
                    top: 8,
                    bottom: 8,
                    child: Container(
                      key: const Key('session-selected-bar'),
                      width: _selectedBarWidth,
                      decoration: BoxDecoration(
                        color: t.primary,
                        borderRadius: BorderRadius.circular(t.radiusFull),
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 5, 10, 5),
                  child: _texts(t),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _texts(AppTokens t) {
    final selected = widget.selected;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                widget.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: t.sidebarText,
                  fontSize: t.textSm,
                  fontWeight: selected ? t.weightSemibold : t.weightMedium,
                  height: 1.4,
                ),
              ),
            ),
            if (widget.running) ...[
              SizedBox(width: t.space1 + 2),
              _RunningDot(color: t.primary),
            ],
            if (selected) ...[
              SizedBox(width: t.space1 + 2),
              Icon(Icons.check, size: 14, color: t.primary),
            ],
          ],
        ),
        Text(
          widget.subtitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: t.sidebarTextMuted,
            fontSize: t.textMeta,
            fontFeatures: AppTokens.tabularFeatures,
            height: t.lineHeightXs / t.textMeta,
          ),
        ),
      ],
    );
  }
}

class _RunningDot extends StatelessWidget {
  const _RunningDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('session-running-dot'),
      width: _runningDotSize,
      height: _runningDotSize,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}
