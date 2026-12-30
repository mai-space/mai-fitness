import 'package:flutter/material.dart';

import '../../app/services.dart';
import '../../data/app_database.dart';
import '../../data/repositories/profile_repository.dart';
import '../../l10n/l10n.dart';
import '../../widgets/common.dart';

/// Anzeigename (eigenes Profil ohne Namen = „Ich“).
String profileName(BuildContext context, Profile p) =>
    p.name.trim().isEmpty ? context.l10n.profileSelf : p.name.trim();

/// Farbe eines Profils: gespeichert („#RRGGBB“) oder aus der ID abgeleitet.
Color profileColor(BuildContext context, Profile p) {
  final hex = p.color.replaceFirst('#', '');
  if (hex.length == 6) {
    final v = int.tryParse(hex, radix: 16);
    if (v != null) return Color(0xFF000000 | v);
  }
  const palette = [
    Color(0xFF2E7D6B), Color(0xFF5B6CC2), Color(0xFFB85C38),
    Color(0xFF8E5BA8), Color(0xFF3B83A8), Color(0xFFA0832B),
  ];
  return palette[p.id.codeUnits.fold(0, (a, b) => a + b) % palette.length];
}

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar(this.profile, {super.key, this.radius = 18});

  final Profile profile;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final color = profileColor(context, profile);
    return CircleAvatar(
      radius: radius,
      backgroundColor: color,
      child: Text(
        profileInitials(profile, context.l10n.profileSelf),
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w600,
          fontSize: radius * 0.8,
        ),
      ),
    );
  }
}

/// Profilwahl oben rechts („Für wen?“).
class ProfileButton extends StatelessWidget {
  const ProfileButton({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.services;
    return StreamBuilder<Profile?>(
      stream: s.profiles.watchActive(),
      builder: (context, snapshot) {
        final p = snapshot.data;
        if (p == null) return const SizedBox.shrink();
        return IconButton(
          tooltip: context.l10n.profileActive(profileName(context, p)),
          onPressed: () => showProfilePicker(context),
          icon: ProfileAvatar(p, radius: 15),
        );
      },
    );
  }
}

Future<void> showProfilePicker(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  builder: (sheet) {
    final s = context.services;
    final l10n = context.l10n;
    return SafeArea(
      child: StreamBuilder<List<Profile>>(
        stream: s.profiles.watchAll(),
        builder: (sheet, all) => StreamBuilder<Profile?>(
          stream: s.profiles.watchActive(),
          builder: (sheet, active) => ListView(
            shrinkWrap: true,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                child: Text(l10n.profileFor, style: Theme.of(sheet).textTheme.titleLarge),
              ),
              for (final p in all.data ?? const <Profile>[])
                ListTile(
                  leading: ProfileAvatar(p),
                  title: Text(profileName(context, p)),
                  trailing: p.id == active.data?.id ? const Icon(Icons.check) : null,
                  onTap: () async {
                    await s.profiles.setActive(p.id);
                    if (sheet.mounted) Navigator.of(sheet).pop();
                  },
                ),
              ListTile(
                leading: const Icon(Icons.manage_accounts_outlined),
                title: Text(l10n.profileManage),
                onTap: () {
                  Navigator.of(sheet).pop();
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const ProfilesPage()),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  },
);

/// Profile anlegen, ändern, löschen.
class ProfilesPage extends StatelessWidget {
  const ProfilesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.services;
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.profilesTitle)),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.person_add_alt),
        label: Text(l10n.profileAdd),
        onPressed: () => editProfile(context, null),
      ),
      body: FutureBuilder<String?>(
        future: s.profiles.selfId(),
        builder: (context, self) => StreamBuilder<List<Profile>>(
          stream: s.profiles.watchAll(),
          builder: (context, snapshot) {
            final list = snapshot.data ?? const <Profile>[];
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
                  child: Text(l10n.profilesIntro),
                ),
                for (final p in list)
                  Card(
                    child: ListTile(
                      leading: ProfileAvatar(p),
                      title: Text(profileName(context, p)),
                      subtitle: Text([
                        if (p.id == self.data) l10n.profileYou,
                        p.kind == 'child' ? l10n.profileKindChild : l10n.profileKindAdult,
                        if (p.userId != null && p.id != self.data) l10n.profileLinked,
                      ].join(' · ')),
                      trailing: const Icon(Icons.edit_outlined),
                      onTap: () => editProfile(context, p, isSelf: p.id == self.data),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

Future<void> editProfile(BuildContext context, Profile? p, {bool isSelf = false}) async {
  final l10n = context.l10n;
  final s = context.services;
  final name = TextEditingController(text: p?.name ?? '');
  final year = TextEditingController(text: p?.birthYear?.toString() ?? '');
  var kind = p?.kind == 'child' ? 'child' : 'adult';
  final result = await showDialog<String>(
    context: context,
    builder: (dialog) => StatefulBuilder(
      builder: (dialog, setState) => AlertDialog(
        title: Text(p == null ? l10n.profileAdd : l10n.profileEdit),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              autofocus: p == null,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: l10n.profileName,
                hintText: isSelf ? l10n.profileSelf : null,
              ),
            ),
            const SizedBox(height: 12),
            SegmentedButton<String>(
              segments: [
                ButtonSegment(value: 'adult', label: Text(l10n.profileKindAdult)),
                ButtonSegment(value: 'child', label: Text(l10n.profileKindChild)),
              ],
              selected: {kind},
              onSelectionChanged: (v) => setState(() => kind = v.first),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: year,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: l10n.profileBirthYear),
            ),
          ],
        ),
        actions: [
          if (p != null && !isSelf)
            TextButton(
              onPressed: () => Navigator.pop(dialog, 'delete'),
              child: Text(l10n.commonDelete),
            ),
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, 'save'),
            child: Text(l10n.commonSave),
          ),
        ],
      ),
    ),
  );
  if (!context.mounted) return;
  if (result == 'delete' && p != null) {
    final ok = await confirm(
      context,
      title: l10n.profileDeleteTitle,
      message: l10n.profileDeleteText,
      confirmLabel: l10n.commonDelete,
      cancelLabel: l10n.commonCancel,
      destructive: true,
    );
    if (ok) await s.profiles.delete(p.id);
    return;
  }
  if (result != 'save') return;
  if (name.text.trim().isEmpty && !isSelf) return;
  final y = int.tryParse(year.text.trim());
  await s.profiles.save(
    id: p?.id,
    name: name.text,
    kind: kind,
    birthYear: y != null && y > 1900 && y <= DateTime.now().year ? y : null,
    color: p?.color ?? '',
  );
}
