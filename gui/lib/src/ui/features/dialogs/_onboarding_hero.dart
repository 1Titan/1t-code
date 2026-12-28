part of 'onboarding_screen.dart';

const String _appVersionLabel = 'v0.3.0';

class _HeroPanel extends StatelessWidget {
  const _HeroPanel({this.compact = false});

  final bool compact;

  Widget _logoTile(AppTokens t, double size, double fontSize) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: t.primary,
        borderRadius: BorderRadius.circular(t.radiusMd),
      ),
      alignment: Alignment.center,
      child: Text(
        '1t',
        style: TextStyle(
          color: t.primaryOn,
          fontSize: fontSize,
          fontWeight: t.weightBold,
          fontFamily: AppTokens.fontMono.join(','),
          height: 1,
        ),
      ),
    );
  }

  Widget _title(AppTokens t) {
    return Text(
      tr('gui.onboarding.title'),
      style: TextStyle(
        color: t.text,
        fontSize: compact ? t.textTitle : t.textDisplay,
        fontWeight: compact ? t.weightSemibold : t.weightBold,
        height: compact
            ? t.lineHeightXl / t.textTitle
            : t.lineHeight2xl / t.textDisplay,
      ),
    );
  }

  Widget _tagline(AppTokens t) {
    return Text(
      tr('gui.onboarding.tagline'),
      style: TextStyle(
        color: t.textMuted,
        fontSize: t.textMd,
        height: t.leadingNormal,
      ),
    );
  }

  List<Widget> _points(AppTokens t) {
    const keys = [
      'gui.onboarding.point1',
      'gui.onboarding.point2',
      'gui.onboarding.point3',
    ];
    return [
      for (var i = 0; i < keys.length; i++) ...[
        if (i > 0) SizedBox(height: t.space3),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: t.primarySubtle,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(Icons.check, size: 14, color: t.primary),
            ),
            SizedBox(width: t.space2),
            Expanded(
              child: Text(
                tr(keys[i]),
                style: TextStyle(
                  color: t.text,
                  fontSize: t.textMd,
                  height: t.leadingNormal,
                ),
              ),
            ),
          ],
        ),
      ],
    ];
  }

  Widget _compactContent(AppTokens t) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _logoTile(t, 40, 16),
            SizedBox(width: t.space3),
            Expanded(child: _title(t)),
          ],
        ),
        SizedBox(height: t.space1),
        _tagline(t),
      ],
    );
  }

  Widget _fullContent(AppTokens t) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _logoTile(t, 56, 24),
        SizedBox(height: t.space6),
        _title(t),
        SizedBox(height: t.space2),
        _tagline(t),
        SizedBox(height: t.space7),
        ..._points(t),
        const Spacer(),
        Text(
          _appVersionLabel,
          style: TextStyle(
            color: t.textMuted,
            fontSize: t.textXs,
            height: t.leadingTight,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: EdgeInsets.all(t.space4),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: t.heroSurface,
          borderRadius: BorderRadius.circular(t.radiusLg),
          border: Border.all(color: t.borderHairline),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(t.radiusLg),
          child: Padding(
            padding: EdgeInsets.all(compact ? t.space5 : t.space10),
            child: compact ? _compactContent(t) : _fullContent(t),
          ),
        ),
      ),
    );
  }
}

class _OnboardingStepper extends StatelessWidget {
  const _OnboardingStepper({required this.step});

  final int step;

  static const List<String> _keys = [
    'gui.onboarding.step.provider',
    'gui.onboarding.step.model',
    'gui.onboarding.step.key',
  ];

  Widget _segment(AppTokens t, bool active) {
    return Expanded(
      child: Container(height: 2, color: active ? t.primary : t.stepInactive),
    );
  }

  Widget _dotNumber(AppTokens t, int i, Color color, FontWeight weight) {
    return Text(
      '${i + 1}',
      style: TextStyle(
        color: color,
        fontSize: t.textXs,
        fontWeight: weight,
        height: 1,
      ),
    );
  }

  Widget _dotCircle(
    AppTokens t, {
    required Color bg,
    Color? border,
    Widget? child,
  }) {
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: bg,
        shape: BoxShape.circle,
        border: border == null ? null : Border.all(color: border),
      ),
      alignment: Alignment.center,
      child: child,
    );
  }

  Widget _dot(AppTokens t, int i) {
    if (i == step) {
      return _dotCircle(
        t,
        bg: t.primary,
        child: _dotNumber(t, i, t.primaryOn, t.weightSemibold),
      );
    }
    if (i < step) {
      return _dotCircle(
        t,
        bg: t.primarySubtle,
        child: Icon(Icons.check, size: 16, color: t.primary),
      );
    }
    return _dotCircle(
      t,
      bg: t.surface,
      border: t.borderSubtle,
      child: _dotNumber(t, i, t.textMuted, t.weightMedium),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < _keys.length; i++)
          Expanded(
            child: Semantics(
              container: true,
              selected: i == step,
              label: '${i + 1} ${tr(_keys[i])}',
              excludeSemantics: true,
              child: Column(
                children: [
                  Row(
                    children: [
                      _segment(t, i > 0 && i <= step),
                      SizedBox(width: t.space1),
                      _dot(t, i),
                      SizedBox(width: t.space1),
                      _segment(t, i < _keys.length - 1 && i + 1 <= step),
                    ],
                  ),
                  SizedBox(height: t.space1),
                  Text(
                    tr(_keys[i]),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: i == step ? t.text : t.textMuted,
                      fontSize: t.textXs,
                      fontWeight: i == step ? t.weightSemibold : t.weightMedium,
                      height: t.leadingTight,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
