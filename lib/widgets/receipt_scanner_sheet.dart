import 'package:material_ui/material_ui.dart';

import '../models/finance_models.dart';
import '../services/ios_native_bridge.dart';
import '../theme/pastel_theme.dart';
import '../utils/formatters.dart';
import '../utils/receipt_parser.dart';

Future<ParsedReceipt?> showReceiptScannerSheet(BuildContext context) {
  return showModalBottomSheet<ParsedReceipt>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: PastelColors.cardBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => const _ReceiptScannerBody(),
  );
}

class _ReceiptScannerBody extends StatefulWidget {
  const _ReceiptScannerBody();

  @override
  State<_ReceiptScannerBody> createState() => _ReceiptScannerBodyState();
}

class _ReceiptScannerBodyState extends State<_ReceiptScannerBody> {
  final TextEditingController _textCtrl = TextEditingController();
  ParsedReceipt? _parsed;
  bool _scanning = false;
  String? _statusMessage;

  static const String _sampleReceipt = '''
INDOMARET SUDIRMAN
JL. JEND SUDIRMAN NO 12
27/12/2026 14:22
SUSU UHT 1L         19.500
ROTI TAWAR          16.000
KOPI BOTOL          12.500
--------------------------
TOTAL BELANJA       48.000
QRIS                48.000
TERIMA KASIH
''';

  @override
  void dispose() {
    _textCtrl.dispose();
    super.dispose();
  }

  void _parseCurrentText() {
    final raw = _textCtrl.text.trim();
    if (raw.isEmpty) {
      setState(() => _parsed = null);
      return;
    }
    setState(() {
      _parsed = ReceiptParser.parse(raw);
      _statusMessage = _parsed!.hasUsableData
          ? 'Nota berhasil dibaca! Periksa hasil di bawah sebelum disimpan.'
          : 'Teks terbaca, namun nominal total belum terdeteksi. Kamu tetap bisa lanjut isi manual.';
    });
  }

  Future<void> _scanWithIos(String source) async {
    setState(() {
      _scanning = true;
      _statusMessage = null;
    });
    try {
      final ocrText = await IosNativeBridge.scanReceipt(source: source);
      if (!mounted) return;
      if (ocrText == null || ocrText.trim().isEmpty) {
        setState(() {
          _scanning = false;
          _statusMessage = 'Pemindaian dibatalkan atau tidak ada teks terdeteksi.';
        });
        return;
      }
      _textCtrl.text = ocrText;
      setState(() => _scanning = false);
      _parseCurrentText();
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _scanning = false;
        _statusMessage = err.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final parsed = _parsed;
    final suggestedCat = parsed != null
        ? FinanceCategories.findById(
            parsed.suggestedCategoryId,
            TransactionType.expense,
          )
        : null;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottomInset),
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
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F766E).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.document_scanner_rounded,
                    color: Color(0xFF0F766E),
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Baca Nota Otomatis',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      Text(
                        'Vision / ML Kit OCR (Gratis & Offline di iOS & Android)',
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
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _scanning ? null : () => _scanWithIos('camera'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF0F766E),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.camera_alt_rounded, size: 18),
                    label: const Text(
                      'Foto Nota',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _scanning ? null : () => _scanWithIos('gallery'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      side: const BorderSide(color: Color(0xFFCBD5E1)),
                      foregroundColor: const Color(0xFF0F172A),
                    ),
                    icon: const Icon(Icons.photo_library_rounded, size: 18),
                    label: const Text(
                      'Dari Galeri',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
            if (_scanning) ...[
              const SizedBox(height: 14),
              const LinearProgressIndicator(),
            ],
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text(
                    'Atau tempel teks struk / QRIS',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF475569),
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    _textCtrl.text = _sampleReceipt.trim();
                    _parseCurrentText();
                  },
                  child: const Text('Coba Struk Contoh'),
                ),
              ],
            ),
            TextField(
              controller: _textCtrl,
              maxLines: 4,
              onChanged: (_) => _parseCurrentText(),
              style: const TextStyle(fontSize: 12.5),
              decoration: InputDecoration(
                hintText: 'Hasil scan kamera muncul di sini, atau tempel teks nota digital...',
                filled: true,
                fillColor: const Color(0xFFF8FAFC),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
              ),
            ),
            if (_statusMessage != null) ...[
              const SizedBox(height: 10),
              Text(
                _statusMessage!,
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF475569),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            if (parsed != null && suggestedCat != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0FDFA),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: const Color(0xFF0F766E).withValues(alpha: 0.3),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Hasil Pembacaan Nota',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F766E),
                      ),
                    ),
                    const SizedBox(height: 8),
                    _ParsedLine(
                      label: 'Total',
                      value: parsed.amount != null
                          ? IdFormatters.rupiah(parsed.amount!)
                          : 'Belum terdeteksi',
                      bold: true,
                    ),
                    _ParsedLine(
                      label: 'Toko / Nota',
                      value: parsed.merchant ?? '-',
                    ),
                    _ParsedLine(
                      label: 'Kategori',
                      value: suggestedCat.label,
                    ),
                    if (parsed.date != null)
                      _ParsedLine(
                        label: 'Tanggal',
                        value: IdFormatters.shortDate(parsed.date!),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: () => Navigator.of(context).pop(parsed),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF0F766E),
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.check_circle_rounded, size: 18),
                label: const Text(
                  'Gunakan Hasil Nota',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ParsedLine extends StatelessWidget {
  const _ParsedLine({
    required this.label,
    required this.value,
    this.bold = false,
  });

  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: bold ? 15 : 13,
                fontWeight: bold ? FontWeight.w800 : FontWeight.w700,
                color: const Color(0xFF0F172A),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
