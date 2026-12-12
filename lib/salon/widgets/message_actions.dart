import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../../l10n/generated/app_localizations.dart';
import '../blocked_players.dart';
import '../salon_models.dart';

const String conductRulesUrl = 'https://dudo.supercloud.fr/regles-de-conduite';

/// Ouvre les règles de conduite (UGC) dans le navigateur.
Future<void> openConductRules() async {
  final uri = Uri.parse(conductRulesUrl);
  if (await canLaunchUrl(uri)) {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

/// Menu d'un message : signaler (avec raison) ou bloquer son auteur.
Future<void> showMessageActions(
  BuildContext context, {
  required SalonMessage message,
  required SalonSession session,
}) async {
  final l10n = AppLocalizations.of(context)!;
  final action = await showModalBottomSheet<String>(
    context: context,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: AppColors.leatherDeep,
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!message.isMine && message.clientId != null)
            ListTile(
              leading: Icon(Icons.flag_outlined, color: AppColors.brass),
              title: Text(l10n.salonReport),
              onTap: () => Navigator.of(sheetContext).pop('report'),
            ),
          if (!message.isMine)
            ListTile(
              leading: Icon(Icons.block, color: AppColors.bloodBright),
              title: Text('${l10n.salonBlock} ${message.authorName}'),
              onTap: () => Navigator.of(sheetContext).pop('block'),
            ),
          ListTile(
            leading: Icon(Icons.close, color: AppColors.parchmentMuted),
            title: Text(l10n.commonCancel),
            onTap: () => Navigator.of(sheetContext).pop(),
          ),
        ],
      ),
    ),
  );

  if (!context.mounted) return;

  if (action == 'block') {
    await BlockedPlayers.instance.block(message.authorName);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.salonBlocked(message.authorName))),
    );
    return;
  }

  if (action != 'report') return;
  final reason = await showModalBottomSheet<String>(
    context: context,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: AppColors.leatherDeep,
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: Text(
              l10n.salonReportTitle,
              style: Theme.of(sheetContext).textTheme.titleLarge?.copyWith(
                color: AppColors.parchment,
              ),
            ),
          ),
          for (final entry in <String, String>{
            l10n.salonReportReasonSpam: 'spam',
            l10n.salonReportReasonInsult: 'insult',
            l10n.salonReportReasonHarassment: 'harassment',
            l10n.salonReportReasonOther: 'other',
          }.entries)
            ListTile(
              title: Text(entry.key),
              onTap: () => Navigator.of(sheetContext).pop(entry.value),
            ),
        ],
      ),
    ),
  );
  if (reason == null || !context.mounted) return;
  await session.sendReport(
    message.clientId ?? '',
    reason,
    author: message.authorName,
    text: message.body,
  );
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(l10n.salonReportSent)),
  );
}

/// Liste des joueurs bloqués, avec déblocage.
Future<void> showBlockedPlayersSheet(BuildContext context) async {
  final l10n = AppLocalizations.of(context)!;
  await showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: AppColors.leatherDeep,
    builder: (sheetContext) => SafeArea(
      child: ListenableBuilder(
        listenable: BlockedPlayers.instance,
        builder: (context, _) {
          final names = BlockedPlayers.instance.sortedNames;
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: Text(
                  l10n.salonBlockedCount(names.length),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: AppColors.parchment,
                  ),
                ),
              ),
              if (names.isEmpty)
                ListTile(
                  title: Text(
                    l10n.salonBlockedEmpty,
                    style: TextStyle(color: AppColors.parchmentMuted),
                  ),
                )
              else
                for (final name in names)
                  ListTile(
                    title: Text(name),
                    trailing: TextButton(
                      onPressed: () => BlockedPlayers.instance.unblock(name),
                      child: Text(l10n.salonUnblock),
                    ),
                  ),
              if (names.isNotEmpty)
                TextButton(
                  onPressed: BlockedPlayers.instance.unblockAll,
                  child: Text(l10n.salonUnblockAll),
                ),
            ],
          );
        },
      ),
    ),
  );
}
