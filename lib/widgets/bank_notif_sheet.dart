import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/finance_models.dart';
import '../services/ios_native_bridge.dart';
import '../state/finance_store.dart';
import '../theme/pastel_theme.dart';
import '../utils/bank_notif_parser.dart';
import '../utils/formatters.dart';
import 'transaction_sheet.dart';

Future<void> showBankNotifSheet(
  BuildContext context, {
  required FinanceStore store,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: PastelColors.creamBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => _BankNotifSheetBody(store: store),
  );
}

class _BankSample {
  const _BankSample({
    required this.label,
    required this.title,
    required this.text,
  });

  final String label;
  final String title;
  final String text;
}

class _BankNotifSheetBody extends StatefulWidget {
  const _BankNotifSheetBody({required this.store});

  final FinanceStore store;

  @override
  State<_BankNotifSheetBody> createState() => _BankNotifSheetBodyState();
}

class _BankNotifSheetBodyState extends State<_BankNotifSheetBody>
    with WidgetsBindingObserver {
  final TextEditingController _pasteCtrl = TextEditingController();
  bool _androidListenerEnabled = false;
  bool _checkingPermission = true;
  String? _statusMessage;
  bool _statusIsError = false;

  static const List<_BankSample> _samples = [
    _BankSample(
      label: 'BCA Masuk',
      title: 'myBCA',
      text: 'Transfer masuk sebesar Rp 1.500.000 dari PT MAJU JAYA berhasil diterima',
    ),
    _BankSample(
      label: "Livin' QRIS",
      title: "Livin' by Mandiri",
      text: 'Pembayaran QRIS di INDOMARET sebesar Rp 48.500 berhasil',
    ),
    _BankSample(
      label: 'GoPay Kopi',
      title: 'GoPay',
      text: 'Pembayaran berhasil Rp 29.000 di Kopi Kenangan menggunakan GoPay',
    ),
    _BankSample(
      label: 'SeaBank Terima',
      title: 'SeaBank',
      text: 'Dana masuk Rp 250.000 dari Budi Santoso telah diterima di SeaBank',
    ),
  ];

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshNativeStatus();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pasteCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshNativeStatus();
      widget.store.syncNativeBankNotifs();
    }
  }

  Future<void> _refreshNativeStatus() async {
    final enabled = await IosNativeBridge.isNotifListenerEnabled();
    if (!mounted) return;
    setState(() {
      _androidListenerEnabled = enabled;
      _checkingPermission = false;
    });
  }

  Future<void> _parsePasted({String title = ''}) async {
    final raw = _pasteCtrl.text.trim();
    if (raw.isEmpty) {
      setState(() {
        _statusMessage = 'Tempel teks notifikasi bank/dompet digital dulu ya.';
        _statusIsError = true;
      });
      return;
    }
    HapticFeedback.lightImpact();
    final captured = await widget.store.ingestRawBankNotif(
      text: raw,
      title: title,
      ignoreDuplicate: true,
    );
    if (!mounted) return;
    if (captured == null) {
      setState(() {
        _statusMessage =
            'Tidak terdeteksi sebagai transaksi (mungkin OTP, promo, atau nominal tidak ditemukan).';
        _statusIsError = true;
      });
      return;
    }
    _pasteCtrl.clear();
    setState(() {
      _statusIsError = false;
      _statusMessage = widget.store.autoSaveBankNotifs
          ? 'Langsung dicatat: ${captured.sourceName} ${IdFormatters.rupiah(captured.amount)}!'
          : 'Terdeteksi: ${captured.sourceName} ${IdFormatters.rupiah(captured.amount)} — cek Kotak Tinjau di atas.';
    });
  }

  Future<void> _copyText(String text, String label) async {
    await Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.selectionClick();
    if (!mounted) return;
    setState(() {
      _statusIsError = false;
      _statusMessage = '$label berhasil disalin!';
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final pending = widget.store.pendingBankNotifs;

        return DraggableScrollableSheet(
          initialChildSize: 0.88,
          minChildSize: 0.55,
          maxChildSize: 0.95,
          expand: false,
          builder: (ctx, scrollCtrl) {
            return Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: PastelColors.cardBorder,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 14, 8),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: PastelColors.skySoft,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.notifications_active_rounded,
                          color: Color(0xFF0284C7),
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Auto-Baca Notif Bank',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                                color: PastelColors.ink,
                              ),
                            ),
                            Text(
                              'Deteksi transaksi BCA, Livin\', BRImo, GoPay, OVO, DANA',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: PastelColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    controller: scrollCtrl,
                    padding: EdgeInsets.fromLTRB(
                      16,
                      6,
                      16,
                      MediaQuery.of(context).viewInsets.bottom + 24,
                    ),
                    children: [
                      if (_statusMessage != null) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: _statusIsError
                                ? PastelColors.expenseSoft
                                : PastelColors.mintSoft,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: _statusIsError
                                  ? const Color(0xFFFDA4AF)
                                  : const Color(0xFF99F6E4),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                _statusIsError
                                    ? Icons.info_outline_rounded
                                    : Icons.check_circle_rounded,
                                size: 18,
                                color: _statusIsError
                                    ? PastelColors.expense
                                    : PastelColors.mintDeep,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _statusMessage!,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: PastelColors.ink,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],

                      // -------------------------------------------------------
                      // 1. Kotak Tinjau Notif Bank (Review Queue)
                      // -------------------------------------------------------
                      _SectionCard(
                        title: 'Kotak Tinjau (${pending.length})',
                        icon: Icons.inbox_rounded,
                        iconBg: PastelColors.mintSoft,
                        iconColor: PastelColors.mintDeep,
                        trailing: pending.length >= 2
                            ? TextButton(
                                onPressed: () async {
                                  HapticFeedback.lightImpact();
                                  final n = await widget.store
                                      .approveAllBankNotifs();
                                  if (!mounted) return;
                                  setState(() {
                                    _statusIsError = false;
                                    _statusMessage =
                                        '$n transaksi bank berhasil disimpan!';
                                  });
                                },
                                child: const Text(
                                  'Simpan Semua',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: PastelColors.mintDeep,
                                  ),
                                ),
                              )
                            : null,
                        child: pending.isEmpty
                            ? const Padding(
                                padding: EdgeInsets.symmetric(vertical: 8),
                                child: Text(
                                  'Belum ada notifikasi bank yang menunggu ditinjau. Coba tekan salah satu contoh di bawah atau aktifkan Auto-Baca!',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: PastelColors.muted,
                                    height: 1.4,
                                  ),
                                ),
                              )
                            : Column(
                                children: pending.map((item) {
                                  final isInc =
                                      item.type == TransactionType.income;
                                  final cat = widget.store.categoryById(
                                    item.categoryId,
                                    item.type,
                                  );
                                  final walletName =
                                      widget.store.walletNameById(item.walletId);
                                  return Container(
                                    margin: const EdgeInsets.only(top: 10),
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: PastelColors.creamBg,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: PastelColors.cardBorder,
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Flexible(
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 8,
                                                  vertical: 3,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: isInc
                                                      ? PastelColors.incomeSoft
                                                      : PastelColors.expenseSoft,
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                ),
                                                child: Text(
                                                  '${item.sourceName} · ${isInc ? "Masuk" : "Keluar"}',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w800,
                                                    color: isInc
                                                        ? PastelColors.income
                                                        : PastelColors.expense,
                                                  ),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              '${isInc ? "+" : "-"}${IdFormatters.rupiah(item.amount)}',
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w900,
                                                color: isInc
                                                    ? PastelColors.income
                                                    : PastelColors.expense,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          item.note,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                            color: PastelColors.ink,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${cat.label} · $walletName',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                            color: PastelColors.muted,
                                          ),
                                        ),
                                        const SizedBox(height: 10),
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 6,
                                          children: [
                                            FilledButton.icon(
                                              onPressed: () async {
                                                HapticFeedback.lightImpact();
                                                await widget.store
                                                    .approveBankNotif(item.id);
                                                if (!mounted) return;
                                                setState(() {
                                                  _statusIsError = false;
                                                  _statusMessage =
                                                      'Tersimpan: ${IdFormatters.rupiah(item.amount)}';
                                                });
                                              },
                                              style: FilledButton.styleFrom(
                                                backgroundColor:
                                                    PastelColors.mintDeep,
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 12,
                                                  vertical: 7,
                                                ),
                                                minimumSize: Size.zero,
                                              ),
                                              icon: const Icon(
                                                Icons.check_rounded,
                                                size: 16,
                                              ),
                                              label: const Text(
                                                'Simpan',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ),
                                            OutlinedButton.icon(
                                              onPressed: () async {
                                                final saved =
                                                    await showTransactionSheet(
                                                  context,
                                                  store: widget.store,
                                                  prefillBankNotif: item,
                                                );
                                                if (saved == true) {
                                                  await widget.store
                                                      .dismissBankNotif(
                                                    item.id,
                                                  );
                                                }
                                              },
                                              style: OutlinedButton.styleFrom(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 11,
                                                  vertical: 7,
                                                ),
                                                minimumSize: Size.zero,
                                                side: const BorderSide(
                                                  color: PastelColors.cardBorder,
                                                ),
                                              ),
                                              icon: const Icon(
                                                Icons.edit_rounded,
                                                size: 15,
                                                color: PastelColors.ink,
                                              ),
                                              label: const Text(
                                                'Ubah',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                  color: PastelColors.ink,
                                                ),
                                              ),
                                            ),
                                            TextButton(
                                              onPressed: () => widget.store
                                                  .dismissBankNotif(item.id),
                                              style: TextButton.styleFrom(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 10,
                                                  vertical: 7,
                                                ),
                                                minimumSize: Size.zero,
                                              ),
                                              child: const Text(
                                                'Abaikan',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                  color: PastelColors.muted,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  );
                                }).toList(),
                              ),
                      ),

                      const SizedBox(height: 12),

                      // -------------------------------------------------------
                      // 2. Uji / Tempel Notif Bank
                      // -------------------------------------------------------
                      _SectionCard(
                        title: 'Uji / Tempel Teks Notifikasi',
                        icon: Icons.bolt_rounded,
                        iconBg: PastelColors.butterYellow,
                        iconColor: PastelColors.savings,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: _samples.map((s) {
                                return ActionChip(
                                  backgroundColor: PastelColors.creamBg,
                                  side: const BorderSide(
                                    color: PastelColors.cardBorder,
                                  ),
                                  label: Text(
                                    s.label,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: PastelColors.ink,
                                    ),
                                  ),
                                  onPressed: () {
                                    _pasteCtrl.text = s.text;
                                    _parsePasted(title: s.title);
                                  },
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _pasteCtrl,
                              maxLines: 3,
                              minLines: 2,
                              style: const TextStyle(fontSize: 13),
                              decoration: InputDecoration(
                                hintText:
                                    'Contoh: Pembayaran QRIS di Indomaret Rp 48.500 berhasil...',
                                hintStyle: const TextStyle(
                                  fontSize: 12.5,
                                  color: PastelColors.muted,
                                ),
                                filled: true,
                                fillColor: PastelColors.creamBg,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: const BorderSide(
                                    color: PastelColors.cardBorder,
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: const BorderSide(
                                    color: PastelColors.cardBorder,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            FilledButton.icon(
                              onPressed: () => _parsePasted(),
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF0284C7),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              icon: const Icon(Icons.auto_awesome_rounded,
                                  size: 18),
                              label: const Text(
                                'Baca Notifikasi',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 12),

                      // -------------------------------------------------------
                      // 3. Pengaturan Auto-Baca Android
                      // -------------------------------------------------------
                      _SectionCard(
                        title: 'Auto-Baca Otomatis (Android)',
                        icon: Icons.android_rounded,
                        iconBg: PastelColors.mintSoft,
                        iconColor: PastelColors.mintDeep,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.all(11),
                              decoration: BoxDecoration(
                                color: _androidListenerEnabled
                                    ? PastelColors.mintSoft
                                    : PastelColors.creamBg,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: _androidListenerEnabled
                                      ? const Color(0xFF99F6E4)
                                      : PastelColors.cardBorder,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    _androidListenerEnabled
                                        ? Icons.verified_rounded
                                        : Icons.notifications_off_outlined,
                                    color: _androidListenerEnabled
                                        ? PastelColors.mintDeep
                                        : PastelColors.muted,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _checkingPermission
                                          ? 'Memeriksa izin akses notifikasi...'
                                          : _androidListenerEnabled
                                              ? 'Akses Notifikasi Aktif — otomatis menangkap transaksi bank'
                                              : _isAndroid
                                                  ? 'Belum aktif. Izinkan Akses Notifikasi agar CatatUang membaca notif bank secara otomatis.'
                                                  : 'Tersedia otomatis penuh saat dibuka di HP/Tablet Android.',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: PastelColors.ink,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (_isAndroid) ...[
                              const SizedBox(height: 8),
                              FilledButton.tonalIcon(
                                onPressed: () async {
                                  await IosNativeBridge
                                      .openNotifListenerSettings();
                                },
                                icon: const Icon(Icons.settings_rounded,
                                    size: 18),
                                label: Text(
                                  _androidListenerEnabled
                                      ? 'Buka Pengaturan Akses Notifikasi'
                                      : 'Aktifkan Akses Notifikasi Android',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 6),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              activeThumbColor: PastelColors.mintDeep,
                              title: const Text(
                                'Auto-Catat Langsung (tanpa tinjau)',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: PastelColors.ink,
                                ),
                              ),
                              subtitle: const Text(
                                'Jika nonaktif, notif masuk ke Kotak Tinjau dulu supaya Anda bisa cek 1-tap.',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: PastelColors.muted,
                                ),
                              ),
                              value: widget.store.autoSaveBankNotifs,
                              onChanged: (v) =>
                                  widget.store.setAutoSaveBankNotifs(v),
                            ),
                            const Divider(
                              height: 16,
                              color: PastelColors.cardBorder,
                            ),
                            const Text(
                              'Bank & Dompet Digital yang Diizinkan (Privat di Perangkat)',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: PastelColors.ink,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'CatatUang hanya membaca notifikasi dari aplikasi yang dicentang di bawah (bukan WhatsApp/chat pribadi), dan kode OTP otomatis diabaikan.',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: PastelColors.muted,
                                height: 1.35,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children:
                                  BankNotifParser.supportedApps.map((app) {
                                final enabled =
                                    widget.store.enabledBankIds.contains(app.id);
                                return FilterChip(
                                  selected: enabled,
                                  selectedColor: PastelColors.mintSoft,
                                  checkmarkColor: PastelColors.mintDeep,
                                  side: BorderSide(
                                    color: enabled
                                        ? PastelColors.mintPrimary
                                        : PastelColors.cardBorder,
                                  ),
                                  label: Text(
                                    app.name,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: enabled
                                          ? PastelColors.mintDeep
                                          : PastelColors.muted,
                                    ),
                                  ),
                                  onSelected: (_) =>
                                      widget.store.toggleEnabledBank(app.id),
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 12),

                      // -------------------------------------------------------
                      // 4. Panduan iPhone (Apple Shortcuts Automation)
                      // -------------------------------------------------------
                      _SectionCard(
                        title: 'Auto-Catat di iPhone (Apple Shortcuts)',
                        icon: Icons.phone_iphone_rounded,
                        iconBg: PastelColors.lavenderSoft,
                        iconColor: const Color(0xFF7C3AED),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SizedBox(height: 6),
                            const Text(
                              'iOS melarang aplikasi membaca notifikasi app lain secara langsung. Pakai 1 menit setup Apple Shortcuts agar email/SMS notifikasi bank langsung masuk ke CatatUang:',
                              style: TextStyle(
                                fontSize: 12,
                                color: PastelColors.muted,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 8),
                            const _StepLine(
                              num: '1',
                              text:
                                  'Buka app Pintasan (Shortcuts) → Automation → Buat Baru → Email / Pesan (dari bank seperti BCA / Mandiri / GoPay).',
                            ),
                            const _StepLine(
                              num: '2',
                              text:
                                  'Tambahkan aksi "URL Encode" pada isi pesan/email, lalu "Open URLs" ke link di bawah + hasil encode.',
                            ),
                            const _StepLine(
                              num: '3',
                              text:
                                  'Aktifkan "Run Immediately" — setiap transaksi masuk langsung muncul di Kotak Tinjau!',
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                OutlinedButton.icon(
                                  onPressed: () => _copyText(
                                    'catatuang://notif?text=',
                                    'Link App iOS',
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    side: const BorderSide(
                                      color: Color(0xFFDDD6FE),
                                    ),
                                  ),
                                  icon: const Icon(
                                    Icons.copy_rounded,
                                    size: 15,
                                    color: Color(0xFF7C3AED),
                                  ),
                                  label: const Text(
                                    'Salin Link App iOS',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFF7C3AED),
                                    ),
                                  ),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => _copyText(
                                    'https://catatuang-sync-764497569086.asia-southeast1.run.app/?notif=',
                                    'Link Web PWA',
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    side: const BorderSide(
                                      color: PastelColors.cardBorder,
                                    ),
                                  ),
                                  icon: const Icon(
                                    Icons.link_rounded,
                                    size: 15,
                                    color: PastelColors.ink,
                                  ),
                                  label: const Text(
                                    'Salin Link Web PWA',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: PastelColors.ink,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.child,
    this.trailing,
  });

  final String title;
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: PastelColors.cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: PastelColors.cardBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, size: 17, color: iconColor),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      color: PastelColors.ink,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
            child,
          ],
        ),
      ),
    );
  }
}

class _StepLine extends StatelessWidget {
  const _StepLine({required this.num, required this.text});

  final String num;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 20,
            height: 20,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: PastelColors.lavenderSoft,
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text(
              num,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w900,
                color: Color(0xFF7C3AED),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 12,
                color: PastelColors.ink,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
