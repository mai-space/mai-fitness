import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:mai_hub_client/mai_hub_client.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/services.dart';
import '../../hub/hub_service.dart';
import '../../l10n/l10n.dart';
import '../../widgets/common.dart';

/// Familienserver: verbinden, Status, Familie, Kopplung.
class HubPage extends StatelessWidget {
  const HubPage({super.key});

  @override
  Widget build(BuildContext context) {
    final hub = context.services.hub;
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.hubTitle)),
      body: ListenableBuilder(
        listenable: hub,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: hub.connected
              ? _connected(context, hub)
              : [
                  PaddedCard(child: Text(l10n.hubIntro)),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                    icon: const Icon(Icons.cloud_sync_outlined),
                    label: Text(l10n.hubConnect),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => const HubConnectPage()),
                    ),
                  ),
                ],
        ),
      ),
    );
  }

  List<Widget> _connected(BuildContext context, HubService hub) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final acc = hub.account!;
    final last = hub.lastSync;
    return [
      PaddedCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  hub.status == HubStatus.error ? Icons.cloud_off_outlined : Icons.cloud_done_outlined,
                  color: hub.status == HubStatus.error ? theme.colorScheme.error : theme.colorScheme.primary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(l10n.hubConnected, style: theme.textTheme.titleMedium),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(l10n.hubAs(acc.handle, Uri.tryParse(acc.server)?.host ?? acc.server)),
            const SizedBox(height: 4),
            Text(
              hub.syncing
                  ? l10n.hubSyncing
                  : last == null
                      ? l10n.hubNeverSynced
                      : l10n.hubLastSync(DateFormat.yMd(l10n.localeName).add_Hm().format(last)),
              style: theme.textTheme.bodySmall,
            ),
            if (hub.status == HubStatus.error) ...[
              const SizedBox(height: 8),
              Text(
                hub.identityWarning != null ? l10n.hubIdentityChanged : l10n.hubError,
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ],
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: const Icon(Icons.sync),
              label: Text(l10n.hubSyncNow),
              onPressed: hub.syncing ? null : hub.syncNow,
            ),
          ],
        ),
      ),
      SectionTitle(l10n.hubFamily),
      PaddedCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (hub.families.isEmpty) ...[
              Text(l10n.hubNoFamily),
              const SizedBox(height: 12),
              FilledButton.tonalIcon(
                icon: const Icon(Icons.group_add_outlined),
                label: Text(l10n.hubCreateFamily),
                onPressed: () => _createFamily(context),
              ),
            ] else ...[
              if (hub.familyName.isNotEmpty)
                Text(hub.familyName, style: theme.textTheme.titleMedium),
              Text(l10n.hubMembers(hub.families.first.members.join(', '))),
              if (hub.familyName.isEmpty && !hub.families.first.isAdmin) ...[
                const SizedBox(height: 8),
                Text(l10n.hubWaitingKeys, style: theme.textTheme.bodySmall),
              ],
              const SizedBox(height: 12),
              if (hub.families.first.isAdmin) ...[
                FilledButton.tonalIcon(
                  icon: const Icon(Icons.person_add_alt),
                  label: Text(l10n.hubInvite),
                  onPressed: () => _invite(context),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.hubAiFamily),
                  subtitle: Text(l10n.hubAiFamilyText),
                  value: hub.families.first.aiForFitness,
                  onChanged: (v) => _guard(context, () => hub.setFamilyAi(hub.families.first, v)),
                ),
              ],
            ],
            const SizedBox(height: 4),
            TextButton.icon(
              icon: const Icon(Icons.mail_outline),
              label: Text(l10n.hubModeInvite),
              onPressed: () => _acceptInvite(context),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Card(
        child: Column(
          children: [
            ListTile(
              leading: const Icon(Icons.devices_other_outlined),
              title: Text(l10n.hubLinkDevice),
              onTap: () => _guard(context, () async {
                final link = await hub.createDeviceLink();
                if (context.mounted) await _showLink(context, l10n.hubLinkDevice, l10n.hubLinkDeviceText, link, share: false);
              }),
            ),
            ListTile(
              leading: const Icon(Icons.key_outlined),
              title: Text(l10n.hubRecovery),
              onTap: () => _guard(context, () async {
                final key = await hub.setupRecovery();
                if (context.mounted) await showRecoveryKey(context, key);
              }),
            ),
            ListTile(
              leading: Icon(Icons.link_off, color: theme.colorScheme.error),
              title: Text(l10n.hubDisconnect),
              onTap: () async {
                final ok = await confirm(
                  context,
                  title: l10n.hubDisconnectTitle,
                  message: l10n.hubDisconnectText,
                  confirmLabel: l10n.hubDisconnect,
                  cancelLabel: l10n.commonCancel,
                  destructive: true,
                );
                if (ok) await hub.disconnect();
              },
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.lock_outline, size: 18, color: theme.colorScheme.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(l10n.hubPrivacy, style: theme.textTheme.bodySmall)),
        ],
      ),
    ];
  }

  Future<void> _createFamily(BuildContext context) async {
    final l10n = context.l10n;
    final name = await _askText(context, l10n.hubCreateFamily, l10n.hubFamilyName);
    if (name == null || name.trim().isEmpty || !context.mounted) return;
    await _guard(context, () => context.services.hub.createFamily(name));
  }

  Future<void> _invite(BuildContext context) => _guard(context, () async {
    final l10n = context.l10n;
    final link = await context.services.hub.createInvite();
    if (context.mounted) await _showLink(context, l10n.hubInvite, l10n.hubInviteText, link);
  });

  Future<void> _acceptInvite(BuildContext context) async {
    final l10n = context.l10n;
    final raw = await _askText(context, l10n.hubModeInvite, l10n.hubInviteLink);
    if (raw == null || !context.mounted) return;
    final link = HubLink.tryParse(raw.trim());
    if (link is! InviteLink) {
      showSnack(context, l10n.hubLinkInvalid);
      return;
    }
    await _guard(context, () => context.services.hub.acceptInvite(link));
  }
}

/// Fehler freundlich melden statt abzustürzen.
Future<void> _guard(BuildContext context, Future<void> Function() run) async {
  try {
    await run();
  } catch (e) {
    if (context.mounted) showSnack(context, hubErrorText(context, e));
  }
}

String hubErrorText(BuildContext context, Object e) {
  final l10n = context.l10n;
  if (e is HubApiException && e.message.isNotEmpty) return '${l10n.backupFailed} (${e.message})';
  return l10n.backupFailed;
}

Future<String?> _askText(BuildContext context, String title, String label) {
  final c = TextEditingController();
  final l10n = context.l10n;
  return showDialog<String>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: c,
        autofocus: true,
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: IconButton(
            tooltip: l10n.hubPaste,
            icon: const Icon(Icons.content_paste),
            onPressed: () async {
              final data = await Clipboard.getData(Clipboard.kTextPlain);
              if (data?.text != null) c.text = data!.text!.trim();
            },
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialog), child: Text(l10n.commonCancel)),
        FilledButton(onPressed: () => Navigator.pop(dialog, c.text), child: Text(l10n.commonOk)),
      ],
    ),
  );
}

Future<void> _showLink(BuildContext context, String title, String text, String link, {bool share = true}) {
  final l10n = context.l10n;
  return showDialog<void>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text(title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text),
          const SizedBox(height: 12),
          SelectableText(link, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: link));
            if (dialog.mounted) showSnack(dialog, l10n.hubCopied);
          },
          child: Text(l10n.hubCopy),
        ),
        if (share)
          TextButton(
            onPressed: () => SharePlus.instance.share(ShareParams(text: link)),
            child: Text(l10n.hubShare),
          ),
        FilledButton(onPressed: () => Navigator.pop(dialog), child: Text(l10n.commonOk)),
      ],
    ),
  );
}

Future<void> showRecoveryKey(BuildContext context, String key) {
  final l10n = context.l10n;
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialog) => AlertDialog(
      icon: const Icon(Icons.key_outlined),
      title: Text(l10n.hubRecoveryKey),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l10n.hubRecoveryText),
          const SizedBox(height: 12),
          SelectableText(
            key,
            textAlign: TextAlign.center,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 16, fontWeight: FontWeight.w600),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Clipboard.setData(ClipboardData(text: key)),
          child: Text(l10n.hubCopy),
        ),
        FilledButton(onPressed: () => Navigator.pop(dialog), child: Text(l10n.hubRecoveryDone)),
      ],
    ),
  );
}

enum _Mode { create, invite, link, recover }

/// Verbinden: neues Konto, Einladung, Gerät koppeln oder wiederherstellen.
class HubConnectPage extends StatefulWidget {
  const HubConnectPage({super.key});

  @override
  State<HubConnectPage> createState() => _HubConnectPageState();
}

class _HubConnectPageState extends State<HubConnectPage> {
  final _server = TextEditingController();
  final _handle = TextEditingController();
  final _code = TextEditingController();
  final _link = TextEditingController();
  _Mode _mode = _Mode.create;
  bool _busy = false;
  String? _serverState;

  @override
  void dispose() {
    for (final c in [_server, _handle, _code, _link]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _needsServer => _mode == _Mode.create || _mode == _Mode.recover;

  Future<void> _check() async {
    final l10n = context.l10n;
    setState(() => _busy = true);
    try {
      await HubService.checkServer(HubService.normalizeServer(_server.text));
      _serverState = l10n.hubServerOk;
    } catch (_) {
      _serverState = l10n.hubServerBad;
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _go() async {
    final l10n = context.l10n;
    final hub = context.services.hub;
    setState(() => _busy = true);
    try {
      switch (_mode) {
        case _Mode.create:
          final server = HubService.normalizeServer(_server.text);
          await HubService.checkServer(server);
          await hub.register(
            server: server,
            handle: _handle.text,
            setupCode: _code.text.trim().isEmpty ? null : _code.text.trim(),
          );
        case _Mode.invite:
          final link = HubLink.tryParse(_link.text.trim());
          if (link is! InviteLink) throw const FormatException('link');
          await HubService.checkServer(link.server);
          await hub.register(server: link.server, handle: _handle.text, invite: link);
        case _Mode.link:
          final link = HubLink.tryParse(_link.text.trim());
          if (link is! DeviceLink) throw const FormatException('link');
          await hub.linkDevice(link);
        case _Mode.recover:
          final server = HubService.normalizeServer(_server.text);
          await hub.recover(server: server, handle: _handle.text, recoveryKey: _code.text.trim());
      }
      if (!mounted) return;
      // Neues Konto: Wiederherstellungsschlüssel gleich anbieten.
      if (_mode == _Mode.create || _mode == _Mode.invite) {
        try {
          final key = await hub.setupRecovery();
          if (mounted) await showRecoveryKey(context, key);
        } catch (_) {}
      }
      if (mounted) Navigator.of(context).pop();
    } on FormatException {
      if (mounted) showSnack(context, l10n.hubLinkInvalid);
    } catch (e) {
      if (mounted) showSnack(context, hubErrorText(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _pasteField(TextEditingController c, String label, {String? help}) => TextField(
    controller: c,
    maxLines: 3,
    minLines: 1,
    decoration: InputDecoration(
      labelText: label,
      helperText: help,
      helperMaxLines: 4,
      suffixIcon: IconButton(
        tooltip: context.l10n.hubPaste,
        icon: const Icon(Icons.content_paste),
        onPressed: () async {
          final data = await Clipboard.getData(Clipboard.kTextPlain);
          if (data?.text != null) c.text = data!.text!.trim();
        },
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final labels = {
      _Mode.create: l10n.hubModeNew,
      _Mode.invite: l10n.hubModeInvite,
      _Mode.link: l10n.hubModeLink,
      _Mode.recover: l10n.hubModeRecover,
    };
    return Scaffold(
      appBar: AppBar(title: Text(l10n.hubConnect)),
      body: AbsorbPointer(
        absorbing: _busy,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in _Mode.values)
                  ChoiceChip(
                    label: Text(labels[m]!),
                    selected: _mode == m,
                    onSelected: (_) => setState(() => _mode = m),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            if (_needsServer) ...[
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _server,
                      keyboardType: TextInputType.url,
                      autocorrect: false,
                      decoration: InputDecoration(
                        labelText: l10n.hubServer,
                        hintText: l10n.hubServerHint,
                        helperText: _serverState,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(onPressed: _check, child: Text(l10n.hubCheck)),
                ],
              ),
              const SizedBox(height: 12),
            ],
            if (_mode == _Mode.invite || _mode == _Mode.link) ...[
              _pasteField(
                _link,
                _mode == _Mode.invite ? l10n.hubInviteLink : l10n.hubDeviceLink,
                help: _mode == _Mode.link ? l10n.hubDeviceLinkHelp : null,
              ),
              const SizedBox(height: 12),
            ],
            if (_mode != _Mode.link) ...[
              TextField(
                controller: _handle,
                autocorrect: false,
                decoration: InputDecoration(labelText: l10n.hubHandle, hintText: l10n.hubHandleHint),
              ),
              const SizedBox(height: 12),
            ],
            if (_mode == _Mode.create)
              TextField(
                controller: _code,
                autocorrect: false,
                decoration: InputDecoration(
                  labelText: l10n.hubSetupCode,
                  helperText: l10n.hubSetupCodeHelp,
                  helperMaxLines: 3,
                ),
              ),
            if (_mode == _Mode.recover) _pasteField(_code, l10n.hubRecoveryKey),
            const SizedBox(height: 24),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              onPressed: _busy ? null : _go,
              child: _busy
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                        const SizedBox(width: 12),
                        Text(l10n.hubConnecting),
                      ],
                    )
                  : Text(l10n.hubConnect),
            ),
            const SizedBox(height: 16),
            Text(l10n.hubPrivacy, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
