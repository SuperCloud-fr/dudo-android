import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/tavern_button.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../salon/network_salon_session.dart';
import '../../../salon/blocked_players.dart';
import '../../../salon/salon_models.dart';
import '../../../salon/widgets/message_actions.dart';
import '../../../salon/widgets/reaction_bar.dart';
import '../../../salon/widgets/salon_bits.dart';
import '../../../salon/widgets/salon_message_bubble.dart';

/// Live salon chat and quick reactions, shown above the active game table.
class InGameSalonChatSheet extends StatelessWidget {
  const InGameSalonChatSheet({super.key, required this.session});

  final NetworkSalonSession session;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.76,
      minChildSize: 0.48,
      maxChildSize: 0.94,
      builder: (context, scrollController) => Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF2C1D14), Color(0xFF130D08)],
          ),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border.all(color: AppColors.brassDim),
        ),
        child: SafeArea(
          // The bottom belongs to the ReactionBar (raw view inset): no
          // double SafeArea padding over the 3-button nav bar.
          top: false,
          bottom: false,
          child: AnimatedBuilder(
            animation: Listenable.merge([session, BlockedPlayers.instance]),
            builder: (context, _) {
              final messages = List<SalonMessage>.unmodifiable(
                session.messages.where(
                  (message) =>
                      !BlockedPlayers.instance.isBlocked(message.authorName),
                ),
              );
              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
                    child: SalonSectionLabel(
                      l10n.salonFeedSection,
                      trailing: RoundIconButton(
                        icon: Icons.close,
                        semanticLabel: l10n.journalClose,
                        onPressed: () => Navigator.of(context).pop(),
                        size: 40,
                      ),
                    ),
                  ),
                  if (!BlockedPlayers.instance.isEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 8, 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              l10n.salonBlockedCount(
                                BlockedPlayers.instance.names.length,
                              ),
                              style: TextStyle(
                                color: AppColors.parchmentMuted,
                                fontSize: 11,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () => showBlockedPlayersSheet(context),
                            child: Text(l10n.salonManageBlocked),
                          ),
                        ],
                      ),
                    ),
                  Divider(
                    height: 1,
                    color: AppColors.brassDim.withValues(alpha: 0.45),
                  ),
                  Expanded(
                    child: ListView.builder(
                      controller: scrollController,
                      reverse: true,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      itemCount: messages.length,
                      itemBuilder: (context, index) {
                        final message = messages[messages.length - 1 - index];
                        return GestureDetector(
                          onLongPress: () => showMessageActions(
                            context,
                            message: message,
                            session: session,
                          ),
                          child: SalonMessageBubble(message: message),
                        );
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: openConductRules,
                        icon: const Icon(Icons.shield_outlined, size: 14),
                        label: Text(l10n.salonConductRules),
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.brassDim,
                          textStyle: TextStyle(fontSize: 11),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                    child: ReactionBar(
                      players: session.players,
                      onSendReaction: session.sendReaction,
                      onSendChat: session.sendChat,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
