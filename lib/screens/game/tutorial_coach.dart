import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/tavern_button.dart';
import '../../game/models/table_event.dart';
import '../../l10n/generated/app_localizations.dart';

/// Les cartes du mode découverte, chacune une seule fois par partie.
enum TutorialTip { welcome, peek, bid, palifico, turn }

/// Le Vieux Mousse décide quelle notion expliquer et quand. La carte des
/// trois choix est demandée par l'écran au premier appui sur une action.
class TutorialCoach {
  final Set<TutorialTip> _seen = <TutorialTip>{};

  /// Prochaine carte automatique (peek uniquement), ou null.
  TutorialTip? next({
    required GamePhase phase,
    required bool peekLifted,
    required bool canBeginBidding,
    required bool palifico,
  }) {
    if (phase != GamePhase.peek) return null;
    if (!_seen.contains(TutorialTip.welcome)) {
      return _take(TutorialTip.welcome);
    }
    if (!_seen.contains(TutorialTip.peek)) {
      return _take(TutorialTip.peek);
    }
    if (palifico && !_seen.contains(TutorialTip.palifico)) {
      return _take(TutorialTip.palifico);
    }
    if (peekLifted && canBeginBidding && !_seen.contains(TutorialTip.bid)) {
      return _take(TutorialTip.bid);
    }
    return null;
  }

  /// Carte « trois choix » au premier appui sur ANNONCER / DU DO / CALZA.
  bool takeTurn() => _seen.add(TutorialTip.turn);

  TutorialTip? _take(TutorialTip tip) {
    _seen.add(tip);
    return tip;
  }
}

/// Carte plein écran du maître de taverne : elle bloque la table et les
/// bots jusqu'à « Compris ».
class TutorialCard extends StatelessWidget {
  const TutorialCard({super.key, required this.tip, required this.onDismiss});

  final TutorialTip tip;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final (title, body, bullets) = switch (tip) {
      TutorialTip.welcome => (
        l10n.tutorialWelcomeTitle,
        l10n.tutorialWelcomeBody,
        <String>[
          l10n.tutorialWelcomeBullet1,
          l10n.tutorialWelcomeBullet2,
        ],
      ),
      TutorialTip.peek => (
        l10n.tutorialPeekTitle,
        l10n.tutorialPeekBody,
        const <String>[],
      ),
      TutorialTip.bid => (
        l10n.tutorialBidTitle,
        l10n.tutorialBidBody,
        <String>[l10n.tutorialBidBullet],
      ),
      TutorialTip.palifico => (
        l10n.tutorialPalificoTitle,
        l10n.tutorialPalificoBody,
        <String>[l10n.tutorialPalificoBullet],
      ),
      TutorialTip.turn => (
        l10n.tutorialTurnTitle,
        l10n.tutorialTurnBody,
        <String>[l10n.tutorialTurnBullet],
      ),
    };

    return SizedBox.expand(
      child: ColoredBox(
        color: AppColors.ink.withValues(alpha: 0.78),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 430),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF2E1E14), Color(0xFF140D08)],
                ),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: AppColors.brassDim.withValues(alpha: 0.7),
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black54,
                    blurRadius: 26,
                    offset: Offset(0, 12),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.leather,
                          border: Border.all(color: AppColors.brass, width: 2),
                        ),
                        child: Icon(
                          Icons.person,
                          size: 24,
                          color: AppColors.brassBright,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.tutorialSpeaker,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    fontSize: 8,
                                    letterSpacing: 1.8,
                                    color: AppColors.brassDim,
                                  ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              title,
                              style: AppTypography.inscription(
                                size: 20,
                                color: AppColors.parchment,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    body,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: AppColors.parchmentDim,
                      height: 1.45,
                    ),
                  ),
                  if (bullets.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    for (final bullet in bullets)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 5),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '•',
                              style: TextStyle(
                                color: AppColors.brass,
                                fontSize: 14,
                                height: 1.3,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                bullet,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      color: AppColors.parchmentMuted,
                                      height: 1.35,
                                    ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                  const SizedBox(height: 14),
                  TavernButton(
                    label: l10n.tutorialGotIt,
                    expand: true,
                    onPressed: onDismiss,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
