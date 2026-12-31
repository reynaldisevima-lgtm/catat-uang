import 'package:material_ui/material_ui.dart';

import '../models/finance_models.dart';
import '../state/finance_store.dart';
import '../theme/pastel_theme.dart';

Future<void> showFamilyBookSheet(
  BuildContext context, {
  required FinanceStore store,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: PastelColors.cardBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => _FamilyBookSheetBody(store: store),
  );
}

class _FamilyBookSheetBody extends StatefulWidget {
  const _FamilyBookSheetBody({required this.store});

  final FinanceStore store;

  @override
  State<_FamilyBookSheetBody> createState() => _FamilyBookSheetBodyState();
}

class _FamilyBookSheetBodyState extends State<_FamilyBookSheetBody> {
  final TextEditingController _bookNameCtrl =
      TextEditingController(text: 'Keuangan Keluarga');
  final TextEditingController _inviteCtrl = TextEditingController();
  String? _feedback;

  @override
  void dispose() {
    _bookNameCtrl.dispose();
    _inviteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final store = widget.store;
        final user = store.cloudUser;
        final active = store.activeBook;
        final invites = store.pendingInviteBooks;

        return Padding(
          padding: EdgeInsets.fromLTRB(20, 12, 20, 24 + bottomInset),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFCBD5E1),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F766E).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.people_alt_rounded,
                        color: Color(0xFF0F766E),
                        size: 21,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Buku Keuangan Suami–Istri',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          Text(
                            'Sinkronisasi cloud gratis via Google Cloud Firestore',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text(
                  'Peran Pencatat di HP Ini',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF475569),
                  ),
                ),
                const SizedBox(height: 8),
                SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: FamilyRoles.suami, label: Text('Suami')),
                    ButtonSegment(value: FamilyRoles.istri, label: Text('Istri')),
                    ButtonSegment(
                      value: FamilyRoles.pribadi,
                      label: Text('Pribadi'),
                    ),
                  ],
                  selected: {store.familyRole},
                  onSelectionChanged: (s) => store.setFamilyRole(s.first),
                ),
                const SizedBox(height: 16),
                if (user == null) ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Aktifkan 1 Buku Bersama',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14.5,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Masuk dengan akun Google di HP Suami & HP Istri, lalu undang email pasangan. Setiap transaksi, hutang, dan tabungan langsung tersinkronisasi otomatis.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: Color(0xFF475569),
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: store.isSyncing
                              ? null
                              : () async {
                                  final ok = await store.signInWithGoogle();
                                  if (ok && mounted) {
                                    setState(
                                      () => _feedback = 'Berhasil masuk dengan Google!',
                                    );
                                  }
                                },
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF0F766E),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: const Icon(Icons.login_rounded, size: 18),
                          label: Text(
                            store.isSyncing
                                ? 'Menghubungkan...'
                                : 'Masuk dengan Google',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  // Signed-in user header
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0FDFA),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: const Color(0xFF0F766E).withValues(alpha: 0.25),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.verified_user_rounded,
                          color: Color(0xFF0F766E),
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user.displayName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                ),
                              ),
                              Text(
                                user.email,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: Color(0xFF475569),
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () => store.signOutCloud(),
                          child: const Text('Keluar'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Pending invitations from spouse
                  if (invites.isNotEmpty) ...[
                    const Text(
                      'Undangan Masuk dari Pasangan',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFD97706),
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...invites.map((b) {
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFFBEB),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFFDE68A)),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                b.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            FilledButton(
                              onPressed: store.isSyncing
                                  ? null
                                  : () async {
                                      final ok = await store.acceptInvitation(b);
                                      if (ok && mounted) {
                                        setState(
                                          () => _feedback =
                                              'Berhasil bergabung ke ${b.name}!',
                                        );
                                      }
                                    },
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFFD97706),
                              ),
                              child: const Text('Gabung'),
                            ),
                          ],
                        ),
                      );
                    }),
                    const SizedBox(height: 8),
                  ],

                  // Active Books selector
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Pilih Buku Aktif',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF475569),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: store.isSyncing
                            ? null
                            : () => store.isUsingSharedCloudBook
                                ? store.syncNow()
                                : store.refreshFamilyBooks(),
                        icon: const Icon(Icons.sync_rounded, size: 16),
                        label: Text(
                          store.isSyncing ? 'Sync...' : 'Sinkronkan',
                        ),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('Lokal (Offline)'),
                        selected: active == null,
                        onSelected: (_) => store.useLocalPersonalBook(),
                      ),
                      ...store.memberBooks.map((b) {
                        return ChoiceChip(
                          label: Text('${b.name} (${b.memberIds.length} org)'),
                          selected: active?.id == b.id,
                          onSelected: (_) => store.selectFamilyBook(b),
                        );
                      }),
                    ],
                  ),

                  // Invite spouse if owner of active book
                  if (active != null && active.isOwner(user.uid)) ...[
                    const SizedBox(height: 14),
                    const Text(
                      'Undang Pasangan ke Buku Ini',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF475569),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _inviteCtrl,
                            keyboardType: TextInputType.emailAddress,
                            decoration: InputDecoration(
                              hintText: 'email.pasangan@gmail.com',
                              filled: true,
                              fillColor: const Color(0xFFF8FAFC),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: store.isSyncing
                              ? null
                              : () async {
                                  final email = _inviteCtrl.text.trim();
                                  if (email.isEmpty) return;
                                  final ok = await store.inviteSpouse(email);
                                  if (ok && mounted) {
                                    _inviteCtrl.clear();
                                    setState(
                                      () => _feedback =
                                          'Undangan dikirim ke $email. Minta pasangan login Google di HP-nya lalu tekan Gabung.',
                                    );
                                  }
                                },
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF0F766E),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                          ),
                          child: const Text('Undang'),
                        ),
                      ],
                    ),
                    if (active.invitedEmails.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Menunggu bergabung: ${active.invitedEmails.join(', ')}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ],

                  // Create new shared book
                  const SizedBox(height: 16),
                  const Text(
                    'Buat Buku Keluarga Baru',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF475569),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _bookNameCtrl,
                          decoration: InputDecoration(
                            hintText: 'Nama buku (mis. Keuangan Keluarga)',
                            filled: true,
                            fillColor: const Color(0xFFF8FAFC),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.tonal(
                        onPressed: store.isSyncing
                            ? null
                            : () async {
                                final name = _bookNameCtrl.text.trim();
                                if (name.isEmpty) return;
                                final created = await store.createFamilyBook(
                                  name: name,
                                );
                                if (created != null && mounted) {
                                  setState(
                                    () => _feedback =
                                        'Buku "${created.name}" siap dipakai bersama!',
                                  );
                                }
                              },
                        child: const Text('+ Buat'),
                      ),
                    ],
                  ),
                ],
                if (store.syncError != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    store.syncError!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFFDC2626),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                if (_feedback != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _feedback!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF0F766E),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
