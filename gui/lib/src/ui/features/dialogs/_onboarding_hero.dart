part of 'onboarding_screen.dart';

const String _appVersionLabel = 'v0.3.0';
const double _onboardingTitleSize = 24;
const double _onboardingTitleHeight = 32;

class _OnboardingTopBar extends StatelessWidget {
  const _OnboardingTopBar({required this.onSkip});

  final VoidCallback onSkip;

  Widget _logo(AppTokens t) {
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        color: t.primary,
        borderRadius: BorderRadius.circular(t.radiusSm),
      ),
      alignment: Alignment.center,
      child: Text(
        '1t',
        style: TextStyle(
          color: t.primaryOn,
          fontSize: t.textMicro,
          fontWeight: t.weightSemibold,
          fontFamily: AppTokens.fontMono.first,
          fontFamilyFallback: AppTokens.fontMono.skip(1).toList(),
          height: 1,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: t.space6, vertical: t.space3),
      child: Row(
        children: [
          ExcludeSemantics(child: _logo(t)),
          SizedBox(width: t.space2),
          Expanded(
            child: Text(
              '1t-code',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: t.text,
                fontSize: t.textCode,
                fontWeight: t.weightSemibold,
                height: t.leadingCompact,
              ),
            ),
          ),
          AppButton(
            key: const Key('onboarding-skip'),
            label: tr('gui.onboarding.skip'),
            variant: AppButtonVariant.ghost,
            size: AppButtonSize.small,
            onPressed: onSkip,
          ),
        ],
      ),
    );
  }
}

class _OnboardingVersion extends StatelessWidget {
  const _OnboardingVersion({required this.t, required this.label});

  final AppTokens t;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(t.space6, 0, t.space6, t.space4),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          label,
          style: TextStyle(
            color: t.textMuted,
            fontSize: t.textMeta,
            height: t.lineHeightMeta / t.textMeta,
            fontFeatures: AppTokens.tabularFeatures,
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

  Widget _dot(AppTokens t, int i) {
    final current = i == step;
    final done = i < step;
    final Widget child;
    if (done) {
      child = Icon(Icons.check, size: 12, color: t.primary);
    } else {
      child = Text(
        '${i + 1}',
        style: TextStyle(
          color: current ? t.primaryOn : t.textMuted,
          fontSize: t.textMicro,
          fontWeight: current ? t.weightSemibold : t.weightMedium,
          height: 1,
          fontFeatures: AppTokens.tabularFeatures,
        ),
      );
    }
    return Container(
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        color: current
            ? t.primary
            : done
            ? t.primarySubtle
            : t.stepInactive,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: child,
    );
  }

  Widget _connector(AppTokens t, int i) {
    if (i >= _keys.length - 1) return const SizedBox.shrink();
    return Expanded(
      child: Padding(
        padding: EdgeInsets.only(left: t.space2, right: t.space2),
        child: SizedBox(
          height: 1,
          child: ColoredBox(color: i < step ? t.primary : t.stepInactive),
        ),
      ),
    );
  }

  Widget _segment(AppTokens t, int i) {
    final current = i == step;
    return Expanded(
      child: Semantics(
        container: true,
        selected: current,
        label: '${i + 1} ${tr(_keys[i])}',
        excludeSemantics: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [_dot(t, i), _connector(t, i)]),
            SizedBox(height: t.space2),
            Text(
              tr(_keys[i]),
              style: TextStyle(
                color: current ? t.text : t.textMuted,
                fontSize: t.textMeta,
                fontWeight: current ? t.weightSemibold : t.weightRegular,
                height: t.lineHeightMeta / t.textMeta,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [for (var i = 0; i < _keys.length; i++) _segment(t, i)],
    );
  }
}
