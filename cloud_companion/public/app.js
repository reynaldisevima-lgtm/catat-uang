import { initializeApp } from 'https://www.gstatic.com/firebasejs/11.1.0/firebase-app.js';
import {
  getAuth, GoogleAuthProvider, signInWithPopup, signInWithRedirect,
  getRedirectResult, signOut, onAuthStateChanged,
} from 'https://www.gstatic.com/firebasejs/11.1.0/firebase-auth.js';
import {
  getFirestore, collection, doc, setDoc, updateDoc, deleteDoc, getDoc,
  query, where, onSnapshot, Timestamp, arrayUnion, arrayRemove,
} from 'https://www.gstatic.com/firebasejs/11.1.0/firebase-firestore.js';

// ============================================================================
// Constants & Registries (100% aligned with Flutter & firestore.rules)
// ============================================================================

const EXPENSE_CATS = [
  { id: 'makan', label: 'Makan & Minum', emoji: '🍽️', color: '#EA580C' },
  { id: 'transport', label: 'Transportasi', emoji: '🚗', color: '#2563EB' },
  { id: 'belanja', label: 'Belanja', emoji: '🛍️', color: '#DB2777' },
  { id: 'tagihan', label: 'Tagihan & Pulsa', emoji: '🧾', color: '#7C3AED' },
  { id: 'kesehatan', label: 'Kesehatan', emoji: '❤️', color: '#DC2626' },
  { id: 'hiburan', label: 'Hiburan', emoji: '🎬', color: '#0891B2' },
  { id: 'tabungan_keluar', label: 'Setor Tabungan', emoji: '🐷', color: '#D97706' },
  { id: 'bayar_hutang', label: 'Bayar Hutang', emoji: '🤝', color: '#9333EA' },
  { id: 'lainnya_keluar', label: 'Lainnya', emoji: '⋯', color: '#64748B' },
];

const INCOME_CATS = [
  { id: 'gaji', label: 'Gaji', emoji: '💼', color: '#059669' },
  { id: 'usaha', label: 'Usaha / Freelance', emoji: '🏪', color: '#0D9488' },
  { id: 'bonus', label: 'Bonus / Hadiah', emoji: '🎁', color: '#16A34A' },
  { id: 'terima_piutang', label: 'Terima Piutang', emoji: '💵', color: '#0284C7' },
  { id: 'tarik_tabungan', label: 'Tarik Tabungan', emoji: '👛', color: '#D97706' },
  { id: 'lainnya_masuk', label: 'Lainnya', emoji: '➕', color: '#475569' },
];

const TRANSFER_CAT = { id: 'transfer', label: 'Transfer Dompet', emoji: '⇄', color: '#0284C7' };

const CUSTOM_ICONS = [
  { id: 'coffee', emoji: '☕' }, { id: 'baby', emoji: '🍼' }, { id: 'pet', emoji: '🐾' },
  { id: 'home', emoji: '🏠' }, { id: 'school', emoji: '🎓' }, { id: 'gift', emoji: '🎁' },
  { id: 'flight', emoji: '✈️' }, { id: 'gym', emoji: '🏋️' }, { id: 'car', emoji: '🚗' },
  { id: 'shop', emoji: '🛒' }, { id: 'bill', emoji: '⚡' }, { id: 'heart', emoji: '💖' },
  { id: 'book', emoji: '📚' }, { id: 'work', emoji: '💼' }, { id: 'invest', emoji: '📈' },
  { id: 'star', emoji: '⭐' },
];

const COLOR_PALETTE = ['#0F9D8A', '#2563EB', '#7C3AED', '#DB2777', '#EA580C', '#D97706', '#059669', '#E11D48', '#0891B2'];

const WALLET_KINDS = [
  { id: 'cash', label: 'Tunai', emoji: '💵' },
  { id: 'bank', label: 'Rekening Bank', emoji: '🏦' },
  { id: 'ewallet', label: 'E-Wallet', emoji: '📱' },
  { id: 'credit', label: 'Kartu Kredit', emoji: '💳' },
];

const SAVINGS_ICONS = [
  { id: 'darurat', label: 'Dana Darurat', emoji: '🛡️', color: '#0F766E' },
  { id: 'gadget', label: 'Gadget', emoji: '📱', color: '#2563EB' },
  { id: 'liburan', label: 'Liburan', emoji: '✈️', color: '#0891B2' },
  { id: 'rumah', label: 'Rumah', emoji: '🏠', color: '#D97706' },
  { id: 'kendaraan', label: 'Kendaraan', emoji: '🛵', color: '#7C3AED' },
  { id: 'pendidikan', label: 'Pendidikan', emoji: '🎓', color: '#DB2777' },
  { id: 'umum', label: 'Tabungan', emoji: '🐷', color: '#16A34A' },
];

const MONTHS_SHORT = ['Jan','Feb','Mar','Apr','Mei','Jun','Jul','Agu','Sep','Okt','Nov','Des'];
const MONTHS_LONG = ['Januari','Februari','Maret','April','Mei','Juni','Juli','Agustus','September','Oktober','November','Desember'];
const DAYS_SHORT = ['Min','Sen','Sel','Rab','Kam','Jum','Sab'];
const LOCAL_KEY = 'catatuang_web_local_v2';
const PREFS_KEY = 'catatuang_web_prefs_v2';

function defaultWallets() {
  const base = new Date('2026-01-01T00:00:00.000Z');
  return [
    { id: 'wallet_cash', name: 'Tunai', kind: 'cash', initialBalance: 0, colorHex: '#0F9D8A', iconId: 'cash', createdAt: base, addedByUid: '', addedByName: 'Saya', addedByRole: 'Pribadi' },
    { id: 'wallet_bank', name: 'Rekening Bank', kind: 'bank', initialBalance: 0, colorHex: '#2563EB', iconId: 'bank', createdAt: base, addedByUid: '', addedByName: 'Saya', addedByRole: 'Pribadi' },
    { id: 'wallet_ewallet', name: 'E-Wallet', kind: 'ewallet', initialBalance: 0, colorHex: '#7C3AED', iconId: 'ewallet', createdAt: base, addedByUid: '', addedByName: 'Saya', addedByRole: 'Pribadi' },
  ];
}

const state = {
  tab: 0,
  period: 'monthly',
  anchorDate: new Date(),
  typeFilter: null,
  roleFilter: null,
  walletFilter: null,
  searchQuery: '',
  debtFilter: null,
  showSettledDebts: true,
  familyRole: 'Suami',
  user: null,
  memberBooks: [],
  invitedBooks: [],
  activeBookId: null,
  transactions: [],
  debts: [],
  savingsGoals: [],
  wallets: defaultWallets(),
  budgets: [],
  recurring: [],
  customCategories: [],
  syncError: null,
  feedback: null,
  authLoading: false,
};

let auth = null;
let db = null;
let provider = null;
let unsubs = [];
let bookUnsubs = [];

// ============================================================================
// Pure Utilities
// ============================================================================

function esc(s) {
  return String(s ?? '').replace(/[&<>"']/g, c => ({ '&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;' }[c]));
}
function safeHex(hex, fb = '#0F9D8A') {
  return /^#([0-9A-Fa-f]{3}|[0-9A-Fa-f]{6}|[0-9A-Fa-f]{8})$/.test(String(hex || '')) ? hex : fb;
}
function emojiForCustomIcon(iconId) {
  return (CUSTOM_ICONS.find(i => i.id === iconId) || { emoji: '⭐' }).emoji;
}
function emojiForWalletKind(kind) {
  return (WALLET_KINDS.find(k => k.id === kind) || WALLET_KINDS[0]).emoji;
}
function labelForWalletKind(kind) {
  return (WALLET_KINDS.find(k => k.id === kind) || WALLET_KINDS[0]).label;
}
function allCats(type) {
  if (type === 'transfer') return [TRANSFER_CAT];
  const base = type === 'income' ? INCOME_CATS : EXPENSE_CATS;
  const custom = state.customCategories
    .filter(c => c.type === type)
    .map(c => ({ id: c.id, label: c.label, emoji: emojiForCustomIcon(c.iconId), color: safeHex(c.colorHex), isCustom: true }));
  return [...base, ...custom];
}
function findCat(id, type) {
  if (type === 'transfer') return TRANSFER_CAT;
  const list = allCats(type);
  return list.find(c => c.id === id) || (type === 'income' ? INCOME_CATS : EXPENSE_CATS).slice(-1)[0];
}
function findSavingsIcon(id) {
  return SAVINGS_ICONS.find(i => i.id === id) || SAVINGS_ICONS[SAVINGS_ICONS.length - 1];
}
function activeWallets() {
  return state.wallets.length ? state.wallets : defaultWallets();
}
function defaultWalletId() {
  return activeWallets()[0].id;
}
function walletName(id) {
  const w = activeWallets().find(x => x.id === id);
  return w ? w.name : activeWallets()[0].name;
}
function fmtRp(n, showSign = false) {
  const neg = n < 0;
  const digits = Math.abs(Math.round(n)).toString().replace(/\B(?=(\d{3})+(?!\d))/g, '.');
  if (neg) return `-Rp ${digits}`;
  if (showSign && n > 0) return `+Rp ${digits}`;
  return `Rp ${digits}`;
}
function fmtDots(n) {
  return Math.abs(Math.round(n)).toString().replace(/\B(?=(\d{3})+(?!\d))/g, '.');
}
function fmtCompact(n) {
  const abs = Math.abs(n), sign = n < 0 ? '-' : '';
  const one = v => { const s = v.toFixed(1); return s.endsWith('.0') ? s.slice(0,-2) : s.replace('.', ','); };
  if (abs >= 1e9) return `${sign}${one(abs/1e9)} M`;
  if (abs >= 1e6) return `${sign}${one(abs/1e6)} jt`;
  if (abs >= 1e3) return `${sign}${one(abs/1e3)} rb`;
  return `${sign}${abs}`;
}
function parseRp(raw) {
  const d = String(raw || '').replace(/[^0-9]/g, '');
  return d ? parseInt(d, 10) : 0;
}
function shortDate(d) {
  const dt = d instanceof Date ? d : new Date(d);
  return `${dt.getDate()} ${MONTHS_SHORT[dt.getMonth()]} ${dt.getFullYear()}`;
}
function monthYear(d) { return `${MONTHS_LONG[d.getMonth()]} ${d.getFullYear()}`; }
function monthKey(d) { return `${d.getFullYear()}-${String(d.getMonth()+1).padStart(2,'0')}`; }
function isSameDay(a, b) { return a.getFullYear()===b.getFullYear() && a.getMonth()===b.getMonth() && a.getDate()===b.getDate(); }
function isSameMonth(a, b) { return a.getFullYear()===b.getFullYear() && a.getMonth()===b.getMonth(); }
function groupDateLabel(d) {
  const now = new Date();
  const t0 = new Date(now.getFullYear(), now.getMonth(), now.getDate());
  const t1 = new Date(d.getFullYear(), d.getMonth(), d.getDate());
  const diff = Math.round((t0 - t1) / 86400000);
  if (diff === 0) return `Hari Ini, ${shortDate(d)}`;
  if (diff === 1) return `Kemarin, ${shortDate(d)}`;
  return `${DAYS_SHORT[d.getDay()]}, ${shortDate(d)}`;
}
function dateInputValue(d) {
  const dt = d instanceof Date ? d : new Date(d);
  return `${dt.getFullYear()}-${String(dt.getMonth()+1).padStart(2,'0')}-${String(dt.getDate()).padStart(2,'0')}`;
}
function activeBook() {
  if (!state.activeBookId) return null;
  return state.memberBooks.find(b => b.id === state.activeBookId) || null;
}
function isCloudMode() { return Boolean(state.user && activeBook()); }
function nextId(prefix) { return `${prefix}_${Date.now()}_${Math.floor(Math.random()*10000)}`; }
function trimmedName(s, fb = 'Pengguna', max = 80) {
  const t = String(s || '').trim().slice(0, max);
  return t || fb;
}

function handleFirestoreError(err, operationType, path) {
  console.error('FirestoreErrorInfo:', JSON.stringify({ error: err?.message || String(err), operationType, path }));
  state.syncError = `Sinkronisasi gagal (${operationType}): ${err?.message || err}`;
  render();
}

// ============================================================================
// Indonesian Receipt Parser
// ============================================================================

function parseReceiptText(rawText) {
  const lines = rawText.split(/\r?\n/).map(l => l.trim()).filter(Boolean);
  const skipTop = /^(pt\.?\s|cv\.?\s|jl\.?\s|jalan\s|telp|npwp|\d+[\s/\-.:]+|struk|nota|receipt|bukti|transaksi|terima\s+kasih|selamat\s+datang)/i;
  let merchant = '';
  for (const l of lines.slice(0, 6)) {
    const clean = l.replace(/[=*#_~]+/g, '').trim();
    if (clean.length >= 3 && clean.length <= 48 && /[a-zA-Z]{2,}/.test(clean) && !skipTop.test(clean)) {
      merchant = clean; break;
    }
  }
  const totalKw = /\b(grand\s*total|total\s*bayar|total\s*belanja|total\s*tagihan|jumlah\s*bayar|net\s*total|total|dibayar|qris|tunai|debit|kredit|bayar)\b/i;
  const ignoreKw = /\b(kembalian|kembali|change|npwp|telp|tel\.|hp|wa|struk|no\.?\s*transaksi|kasir|pos|member|poin|point|hemat|diskon|disc|ppn|pajak|tax|qty|pcs|item|items)\b/i;
  const moneyRe = /(?:rp\.?\s*|idr\s*)?(\d{1,3}(?:[.,]\d{3})+|\d{4,9})(?:[.,]\d{2})?(?!\d)/gi;
  const extractNums = (line) => {
    const s = line.replace(/\b\d{1,2}[/\-.]\d{1,2}[/\-.]\d{2,4}\b/g, ' ').replace(/\b\d{1,2}:\d{2}(?::\d{2})?\b/g, ' ');
    const out = [];
    for (const m of s.matchAll(moneyRe)) {
      const val = parseInt(m[1].replace(/[.,]/g, ''), 10);
      if (val >= 500 && val <= 500000000) out.push(val);
    }
    return out;
  };
  let amount = null, bestPri = -1;
  for (let i = 0; i < lines.length; i++) {
    const l = lines[i];
    if (ignoreKw.test(l) && !/\b(grand\s*total|total\s*bayar|total\s*belanja)\b/i.test(l)) continue;
    if (totalKw.test(l)) {
      const lo = l.toLowerCase();
      let pri = 1;
      if (/grand\s*total|total\s*bayar|total\s*belanja|jumlah\s*bayar/.test(lo)) pri = 4;
      else if (/\btotal\b/.test(lo) && !lo.includes('sub')) pri = 3;
      else if (/qris|dibayar/.test(lo)) pri = 2;
      let nums = extractNums(l);
      if (!nums.length && i + 1 < lines.length) nums = extractNums(lines[i+1]);
      if (nums.length) {
        const cand = nums[nums.length - 1];
        if (pri > bestPri || (pri === bestPri && (!amount || cand >= amount))) {
          bestPri = pri; amount = cand;
        }
      }
    }
  }
  if (!amount) {
    for (const l of lines) {
      if (ignoreKw.test(l)) continue;
      for (const v of extractNums(l)) { if (!amount || v > amount) amount = v; }
    }
  }
  let date = null;
  const dm = rawText.match(/\b(\d{1,2})[/\-.](\d{1,2})[/\-.](\d{2,4})\b/);
  if (dm) {
    let y = parseInt(dm[3], 10); if (y < 100) y += 2000;
    const m = parseInt(dm[2], 10), d = parseInt(dm[1], 10);
    if (y >= 2020 && y <= 2035 && m >= 1 && m <= 12 && d >= 1 && d <= 31) date = new Date(y, m-1, d);
  }
  const matchCat = (t) => {
    if (!t) return null;
    if (/\b(indomaret|alfamart|alfamidi|superindo|hypermart|transmart|tokopedia|shopee|minimarket|swalayan)\b/i.test(t)) return 'belanja';
    if (/\b(pertamina|shell|spbu|bensin|pertalite|pertamax|parkir|tol|gojek|grab|maxim|kai|mrt)\b/i.test(t)) return 'transport';
    if (/\b(apotek|apotik|kimia farma|k24|klinik|rumah sakit|dokter|obat)\b/i.test(t)) return 'kesehatan';
    if (/\b(pln|listrik|token|pdam|indihome|telkomsel|pulsa|paket data|bpjs|wifi)\b/i.test(t)) return 'tagihan';
    if (/\b(xxi|cgv|bioskop|netflix|spotify|tiket|wisata)\b/i.test(t)) return 'hiburan';
    if (/\b(kopi|coffee|cafe|resto|warung|bakso|mie|ayam|soto|nasi|burger|bakery|roti|kfc|mcd|gofood|grabfood)\b/i.test(t)) return 'makan';
    return null;
  };
  return { amount, merchant, date, categoryId: matchCat(merchant) || matchCat(rawText) || 'belanja', rawText };
}

// ============================================================================
// Indonesian Bank & E-Wallet Notification Parser (Matches Flutter BankNotifParser)
// ============================================================================

const BANK_APPS = [
  { id: 'bca', name: 'BCA / myBCA', kind: 'bank', keywords: ['bca', 'mybca', 'm-bca', 'flazz', 'blu'] },
  { id: 'mandiri', name: "Livin' Mandiri", kind: 'bank', keywords: ['mandiri', "livin'", 'livin'] },
  { id: 'bri', name: 'BRImo', kind: 'bank', keywords: ['brimo', 'bri'] },
  { id: 'bni', name: 'wondr / BNI', kind: 'bank', keywords: ['wondr', 'bni'] },
  { id: 'bsi', name: 'BSI / BYOND', kind: 'bank', keywords: ['bsi', 'byond'] },
  { id: 'seabank', name: 'SeaBank', kind: 'bank', keywords: ['seabank'] },
  { id: 'jago', name: 'Bank Jago', kind: 'bank', keywords: ['jago'] },
  { id: 'cimb', name: 'OCTO / CIMB', kind: 'bank', keywords: ['octo', 'cimb'] },
  { id: 'gopay', name: 'GoPay', kind: 'ewallet', keywords: ['gopay', 'gojek'] },
  { id: 'ovo', name: 'OVO', kind: 'ewallet', keywords: ['ovo'] },
  { id: 'dana', name: 'DANA', kind: 'ewallet', keywords: ['dana'] },
  { id: 'shopeepay', name: 'ShopeePay', kind: 'ewallet', keywords: ['shopeepay', 'spay'] },
  { id: 'linkaja', name: 'LinkAja', kind: 'ewallet', keywords: ['linkaja'] },
];

const BANK_NOTIF_SAMPLES = [
  { label: 'BCA Masuk', text: 'myBCA: Transfer masuk sebesar Rp 1.500.000 dari PT MAJU JAYA berhasil diterima' },
  { label: "Livin' QRIS", text: "Livin' by Mandiri: Pembayaran QRIS di INDOMARET sebesar Rp 48.500 berhasil" },
  { label: 'GoPay Kopi', text: 'GoPay: Pembayaran berhasil Rp 29.000 di Kopi Kenangan menggunakan GoPay' },
  { label: 'SeaBank Terima', text: 'SeaBank: Dana masuk Rp 250.000 dari Budi Santoso telah diterima di SeaBank' },
];

function matchWalletForBankNotif(sourceId, sourceName, fallbackKind) {
  const ws = activeWallets();
  const sId = (sourceId || '').toLowerCase();
  const sFirst = (sourceName || '').toLowerCase().split(' ')[0];
  for (const w of ws) {
    const lo = (w.name || '').toLowerCase();
    if (sId && sId !== 'generic' && lo.includes(sId)) return w.id;
    if (sFirst && lo.includes(sFirst)) return w.id;
  }
  const byKind = ws.find(w => w.kind === fallbackKind);
  return byKind ? byKind.id : defaultWalletId();
}

function parseBankNotif(rawText) {
  const text = String(rawText || '').trim();
  if (text.length < 6) return null;

  const ignoreOtpPromo = /\b(kode\s*otp|otp\b|pin\s*rahasia|jangan\s+berikan|rahasia|verifikasi\s+login|promo\b|diskon\s+s\/d|cashback\s+hingga|voucher\s+gratis|klaim\s+sekarang|menangkan|undian)\b/i;
  const confirmedTx = /\b(berhasil|sukses|diterima|masuk|terpotong|pembayaran|bayar|transfer|qris|debit|kredit|debited|credited|top\s*up|tarik\s+tunai|pembelian)\b/i;
  if (/\b(kode\s*otp|jangan\s+berikan|pin\s*rahasia)\b/i.test(text)) return null;
  if (ignoreOtpPromo.test(text) && !confirmedTx.test(text)) return null;

  const moneyMatch = text.match(/(?:rp\.?\s*|idr\s*)(\d{1,3}(?:[.,]\d{3})+(?:[.,]\d{1,2})?|\d{4,10})(?!\d)/i)
    || text.match(/\b(?:sebesar|nominal|jumlah|total)\s*(?:rp\.?\s*|idr\s*)?(\d{1,3}(?:[.,]\d{3})+|\d{4,10})\b/i);
  if (!moneyMatch) return null;
  let token = moneyMatch[1].trim();
  const decMatch = token.match(/[.,]\d{1,2}$/);
  if (decMatch) token = token.slice(0, -decMatch[0].length);
  const amount = parseInt(token.replace(/[^0-9]/g, ''), 10);
  if (!amount || amount < 500 || amount > 1000000000000) return null;

  const incomeRe = /\b(uang\s+masuk|dana\s+masuk|transfer\s+masuk|saldo\s+bertambah|menerima\s+(?:dana|transfer|uang|pembayaran)?|berhasil\s+diterima|telah\s+diterima|pembayaran\s+diterima|top\s*up\s+(?:saldo\s+)?berhasil|isi\s+saldo\s+berhasil|cashback\s+diterima|terima\s+dana|terima\s+transfer|kiriman\s+dari|incoming\s+transfer|credited|kredit\s+sebesar|masuk\s+sebesar|masuk\s+rp)\b/i;
  const expenseRe = /\b(pembayaran|bayar|dibayar|qris|transfer\s+(?:berhasil\s+)?ke\b|kirim\s+(?:uang|dana)\s+ke|debit|debited|terpotong|pengeluaran|transaksi\s+(?:di|berhasil)|pembelian|tagihan|tarik\s+tunai|keluar\s+sebesar|berhasil\s+dikirim|payment\s+to|purchase\s+at)\b/i;
  if (!confirmedTx.test(text) && !incomeRe.test(text) && !expenseRe.test(text)) return null;

  const hasInc = incomeRe.test(text), hasExp = expenseRe.test(text);
  let type = 'expense';
  if (hasInc && !hasExp) type = 'income';
  else if (hasInc && hasExp && /\b(uang\s+masuk|dana\s+masuk|transfer\s+masuk|menerima|diterima|top\s*up\s+(?:saldo\s+)?berhasil|isi\s+saldo|kredit|credited)\b/i.test(text)) {
    type = 'income';
  }

  let source = null;
  const lo = text.toLowerCase();
  for (const app of BANK_APPS) {
    if (app.keywords.some(kw => new RegExp(`\\b${kw.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}\\b`, 'i').test(lo))) {
      source = app; break;
    }
  }
  const sourceId = source ? source.id : 'generic';
  const sourceName = source ? source.name : 'Notif Bank';
  const walletKind = source ? source.kind : 'bank';

  let merchant = '';
  const mMatch = text.match(/(?:\b(?:di|ke|dari|merchant|penerima|pengirim|at|to|from)\s+)([A-Za-z0-9][A-Za-z0-9 .&/\-]{2,36})/i);
  if (mMatch) {
    let cand = mMatch[1].split(/\b(sebesar|rp\.?|idr|berhasil|sukses|pada|tgl|tanggal|dengan|via|menggunakan|saldo|sisa)\b/i)[0].trim();
    cand = cand.replace(/[\s\-.,:;!]+$/, '').trim();
    if (cand.length >= 2 && cand.toLowerCase() !== sourceName.toLowerCase()) merchant = cand.slice(0, 40);
  }

  let categoryId = type === 'income' ? 'lainnya_masuk' : 'belanja';
  const combined = `${merchant} ${text}`.toLowerCase();
  if (type === 'income') {
    if (/\b(gaji|payroll|salary)\b/i.test(combined)) categoryId = 'gaji';
    else if (/\b(bonus|cashback|hadiah|reward)\b/i.test(combined)) categoryId = 'bonus';
    else if (/\b(usaha|toko|jualan|invoice|freelance)\b/i.test(combined)) categoryId = 'usaha';
  } else {
    const matchExp = (t) => {
      if (!t) return null;
      if (/\b(indomaret|alfamart|alfamidi|superindo|hypermart|transmart|tokopedia|shopee|blibli|lazada|minimarket|swalayan)\b/i.test(t)) return 'belanja';
      if (/\b(pertamina|shell|spbu|bensin|parkir|tol|gojek|grab|maxim|kai|mrt|transjakarta|bluebird)\b/i.test(t)) return 'transport';
      if (/\b(apotek|apotik|kimia farma|k24|klinik|rumah sakit|dokter|halodoc)\b/i.test(t)) return 'kesehatan';
      if (/\b(pln|listrik|token|pdam|indihome|biznet|telkomsel|indosat|xl|pulsa|paket data|bpjs|wifi|tagihan)\b/i.test(t)) return 'tagihan';
      if (/\b(xxi|cgv|bioskop|netflix|spotify|youtube|tiket|traveloka)\b/i.test(t)) return 'hiburan';
      if (/\b(kopi|coffee|starbucks|kenangan|fore|cafe|resto|warung|bakso|mie|ayam|soto|nasi|burger|kfc|mcd|hokben|gofood|grabfood|shopeefood|bakery|roti)\b/i.test(t)) return 'makan';
      return null;
    };
    categoryId = matchExp(merchant) || matchExp(text) || 'belanja';
  }

  const walletId = matchWalletForBankNotif(sourceId, sourceName, walletKind);
  const note = merchant ? `${merchant} (${sourceName})` : `${sourceName}: ${text.slice(0, 70)}`;
  return { type, amount, sourceId, sourceName, walletId, categoryId, merchant, note, date: new Date(), rawText: text };
}

// ============================================================================
// LocalStorage & Firestore Sync
// ============================================================================

function saveLocal() {
  try {
    localStorage.setItem(PREFS_KEY, JSON.stringify({
      familyRole: state.familyRole,
      activeBookId: state.activeBookId,
    }));
    if (!isCloudMode()) {
      localStorage.setItem(LOCAL_KEY, JSON.stringify({
        transactions: state.transactions.map(t => ({ ...t, date: t.date.toISOString(), createdAt: t.createdAt.toISOString() })),
        debts: state.debts.map(d => ({ ...d, createdAt: d.createdAt.toISOString(), dueDate: d.dueDate || '' })),
        savingsGoals: state.savingsGoals.map(g => ({ ...g, createdAt: g.createdAt.toISOString(), targetDate: g.targetDate || '' })),
        wallets: state.wallets.map(w => ({ ...w, createdAt: w.createdAt.toISOString() })),
        budgets: state.budgets.map(b => ({ ...b, createdAt: b.createdAt.toISOString() })),
        recurring: state.recurring.map(r => ({ ...r, createdAt: r.createdAt.toISOString() })),
        customCategories: state.customCategories.map(c => ({ ...c, createdAt: c.createdAt.toISOString() })),
      }));
    }
  } catch (_) {}
}

function loadLocal() {
  try {
    const p = JSON.parse(localStorage.getItem(PREFS_KEY) || '{}');
    if (p.familyRole) state.familyRole = p.familyRole;
    if (p.activeBookId) state.activeBookId = p.activeBookId;
    const raw = JSON.parse(localStorage.getItem(LOCAL_KEY) || 'null');
    if (raw) {
      state.transactions = (raw.transactions || []).map(t => ({
        ...t,
        walletId: t.walletId || 'wallet_cash',
        toWalletId: t.toWalletId || '',
        date: new Date(t.date),
        createdAt: new Date(t.createdAt || t.date),
      }));
      state.debts = (raw.debts || []).map(d => ({ ...d, createdAt: new Date(d.createdAt) }));
      state.savingsGoals = (raw.savingsGoals || []).map(g => ({ ...g, createdAt: new Date(g.createdAt) }));
      state.wallets = (raw.wallets && raw.wallets.length)
        ? raw.wallets.map(w => ({ ...w, createdAt: new Date(w.createdAt || Date.now()) }))
        : defaultWallets();
      state.budgets = (raw.budgets || []).map(b => ({ ...b, createdAt: new Date(b.createdAt || Date.now()) }));
      state.recurring = (raw.recurring || []).map(r => ({ ...r, createdAt: new Date(r.createdAt || Date.now()) }));
      state.customCategories = (raw.customCategories || []).map(c => ({ ...c, createdAt: new Date(c.createdAt || Date.now()) }));
      sortAll();
    }
  } catch (_) {}
}

function sortAll() {
  state.transactions.sort((a, b) => b.date - a.date);
  state.debts.sort((a, b) => {
    const sa = a.paidAmount >= a.totalAmount, sb = b.paidAmount >= b.totalAmount;
    if (sa !== sb) return sa ? 1 : -1;
    return b.createdAt - a.createdAt;
  });
  state.savingsGoals.sort((a, b) => {
    const ra = a.savedAmount >= a.targetAmount, rb = b.savedAmount >= b.targetAmount;
    if (ra !== rb) return ra ? 1 : -1;
    return b.createdAt - a.createdAt;
  });
  state.recurring.sort((a, b) => (a.dayOfMonth || 1) - (b.dayOfMonth || 1));
}

function detachBookListeners() {
  bookUnsubs.forEach(u => { try { u(); } catch (_) {} });
  bookUnsubs = [];
}

function attachBookListeners(bookId) {
  detachBookListeners();
  if (!db || !state.user || !bookId) return;

  const uTx = onSnapshot(collection(db, 'books', bookId, 'transactions'), snap => {
    state.transactions = snap.docs.map(d => {
      const v = d.data();
      return {
        id: d.id,
        type: v.type === 'income' ? 'income' : v.type === 'transfer' ? 'transfer' : 'expense',
        amount: Number(v.amount || 0),
        categoryId: v.categoryId || 'belanja',
        date: v.date?.toDate ? v.date.toDate() : new Date(),
        note: v.note || '',
        merchant: v.merchant || '',
        walletId: v.walletId || 'wallet_cash',
        toWalletId: v.toWalletId || '',
        addedByUid: v.addedByUid || '',
        addedByName: v.addedByName || 'Pasangan',
        addedByRole: v.addedByRole || 'Pribadi',
        createdAt: v.createdAt?.toDate ? v.createdAt.toDate() : new Date(),
      };
    });
    sortAll(); render();
  }, err => handleFirestoreError(err, 'list', `books/${bookId}/transactions`));

  const uDebt = onSnapshot(collection(db, 'books', bookId, 'debts'), snap => {
    state.debts = snap.docs.map(d => {
      const v = d.data();
      let payments = [];
      try { payments = JSON.parse(v.paymentsJson || '[]'); } catch (_) {}
      return {
        id: d.id, personName: v.personName || '', type: v.type === 'owedToMe' ? 'owedToMe' : 'owe',
        totalAmount: Number(v.totalAmount || 0), paidAmount: Number(v.paidAmount || 0),
        dueDate: v.dueDate || '', note: v.note || '', payments,
        addedByUid: v.addedByUid || '', addedByName: v.addedByName || 'Pasangan', addedByRole: v.addedByRole || 'Pribadi',
        createdAt: v.createdAt?.toDate ? v.createdAt.toDate() : new Date(),
      };
    });
    sortAll(); render();
  }, err => handleFirestoreError(err, 'list', `books/${bookId}/debts`));

  const uSav = onSnapshot(collection(db, 'books', bookId, 'savings'), snap => {
    state.savingsGoals = snap.docs.map(d => {
      const v = d.data();
      let entries = [];
      try { entries = JSON.parse(v.entriesJson || '[]'); } catch (_) {}
      return {
        id: d.id, name: v.name || '', targetAmount: Number(v.targetAmount || 0), savedAmount: Number(v.savedAmount || 0),
        iconId: v.iconId || 'umum', targetDate: v.targetDate || '', note: v.note || '', entries,
        addedByUid: v.addedByUid || '', addedByName: v.addedByName || 'Pasangan', addedByRole: v.addedByRole || 'Pribadi',
        createdAt: v.createdAt?.toDate ? v.createdAt.toDate() : new Date(),
      };
    });
    sortAll(); render();
  }, err => handleFirestoreError(err, 'list', `books/${bookId}/savings`));

  const uWal = onSnapshot(collection(db, 'books', bookId, 'wallets'), snap => {
    const list = snap.docs.map(d => {
      const v = d.data();
      return {
        id: d.id, name: v.name || 'Dompet', kind: v.kind || 'cash',
        initialBalance: Number(v.initialBalance || 0),
        colorHex: safeHex(v.colorHex), iconId: v.iconId || v.kind || 'cash',
        addedByUid: v.addedByUid || '', addedByName: v.addedByName || 'Pasangan', addedByRole: v.addedByRole || 'Pribadi',
        createdAt: v.createdAt?.toDate ? v.createdAt.toDate() : new Date(),
      };
    });
    state.wallets = list.length ? list : defaultWallets();
    render();
  }, err => handleFirestoreError(err, 'list', `books/${bookId}/wallets`));

  const uBdg = onSnapshot(collection(db, 'books', bookId, 'budgets'), snap => {
    state.budgets = snap.docs.map(d => {
      const v = d.data();
      return {
        id: d.id, categoryId: v.categoryId || 'makan', monthlyLimit: Number(v.monthlyLimit || 0),
        addedByUid: v.addedByUid || '', addedByName: v.addedByName || 'Pasangan', addedByRole: v.addedByRole || 'Pribadi',
        createdAt: v.createdAt?.toDate ? v.createdAt.toDate() : new Date(),
      };
    });
    render();
  }, err => handleFirestoreError(err, 'list', `books/${bookId}/budgets`));

  const uRec = onSnapshot(collection(db, 'books', bookId, 'recurring'), snap => {
    state.recurring = snap.docs.map(d => {
      const v = d.data();
      return {
        id: d.id, title: v.title || '', type: v.type === 'income' ? 'income' : 'expense',
        amount: Number(v.amount || 0), categoryId: v.categoryId || 'tagihan',
        walletId: v.walletId || 'wallet_cash', dayOfMonth: Number(v.dayOfMonth || 1),
        note: v.note || '', lastPaidMonth: v.lastPaidMonth || '',
        addedByUid: v.addedByUid || '', addedByName: v.addedByName || 'Pasangan', addedByRole: v.addedByRole || 'Pribadi',
        createdAt: v.createdAt?.toDate ? v.createdAt.toDate() : new Date(),
      };
    });
    sortAll(); render();
  }, err => handleFirestoreError(err, 'list', `books/${bookId}/recurring`));

  const uCat = onSnapshot(collection(db, 'books', bookId, 'categories'), snap => {
    state.customCategories = snap.docs.map(d => {
      const v = d.data();
      return {
        id: d.id, label: v.label || 'Kustom', type: v.type === 'income' ? 'income' : 'expense',
        iconId: v.iconId || 'star', colorHex: safeHex(v.colorHex),
        addedByUid: v.addedByUid || '', addedByName: v.addedByName || 'Pasangan', addedByRole: v.addedByRole || 'Pribadi',
        createdAt: v.createdAt?.toDate ? v.createdAt.toDate() : new Date(),
      };
    });
    render();
  }, err => handleFirestoreError(err, 'list', `books/${bookId}/categories`));

  bookUnsubs = [uTx, uDebt, uSav, uWal, uBdg, uRec, uCat];
}

// ============================================================================
// CRUD Operations (Cloud Firestore + LocalStorage)
// ============================================================================

function authorMeta(existing, now) {
  return {
    addedByUid: existing ? existing.addedByUid : (state.user?.uid || ''),
    addedByName: existing ? trimmedName(existing.addedByName, state.familyRole) : trimmedName(state.user?.displayName, state.familyRole),
    addedByRole: existing ? existing.addedByRole : state.familyRole,
    createdAt: Timestamp.fromDate(existing?.createdAt || now),
    updatedAt: Timestamp.fromDate(now),
  };
}

async function saveTransaction({ id, type, amount, categoryId, date, note, merchant, walletId, toWalletId }) {
  const now = new Date();
  const existing = id ? state.transactions.find(t => t.id === id) : null;
  const txId = id || nextId('tx');
  const isTransfer = type === 'transfer';
  const srcWallet = walletId || defaultWalletId();
  const dstWallet = isTransfer ? (toWalletId || '') : '';
  const record = {
    id: txId,
    type,
    amount: Math.round(amount),
    categoryId: isTransfer ? 'transfer' : (categoryId || 'belanja'),
    date,
    note: (note || '').trim().slice(0, 240),
    merchant: (merchant || '').trim().slice(0, 100),
    walletId: srcWallet,
    toWalletId: dstWallet,
    addedByUid: existing?.addedByUid || state.user?.uid || '',
    addedByName: trimmedName(existing?.addedByName || state.user?.displayName, state.familyRole),
    addedByRole: existing?.addedByRole || state.familyRole,
    createdAt: existing?.createdAt || now,
  };

  if (isCloudMode()) {
    try {
      await setDoc(doc(db, 'books', state.activeBookId, 'transactions', txId), {
        type: record.type,
        amount: record.amount,
        categoryId: record.categoryId,
        date: Timestamp.fromDate(record.date),
        note: record.note,
        merchant: record.merchant,
        walletId: record.walletId,
        toWalletId: record.toWalletId,
        ...authorMeta(existing, now),
      });
    } catch (err) { handleFirestoreError(err, existing ? 'update' : 'create', `books/${state.activeBookId}/transactions/${txId}`); }
  } else {
    if (existing) state.transactions = state.transactions.map(t => t.id === txId ? record : t);
    else state.transactions.push(record);
    sortAll(); saveLocal(); render();
  }
}

async function removeTransaction(id) {
  if (isCloudMode()) {
    try { await deleteDoc(doc(db, 'books', state.activeBookId, 'transactions', id)); }
    catch (err) { handleFirestoreError(err, 'delete', `books/${state.activeBookId}/transactions/${id}`); }
  } else {
    state.transactions = state.transactions.filter(t => t.id !== id);
    saveLocal(); render();
  }
}

async function saveWallet({ id, name, kind, initialBalance, colorHex }) {
  const now = new Date();
  const existing = id ? state.wallets.find(w => w.id === id) : null;
  const wId = id || nextId('wlt');
  const cleanName = trimmedName(name, 'Dompet', 60);
  const record = {
    id: wId, name: cleanName, kind: kind || 'bank',
    initialBalance: Math.round(initialBalance || 0),
    colorHex: safeHex(colorHex), iconId: kind || 'bank',
    addedByUid: existing?.addedByUid || state.user?.uid || '',
    addedByName: trimmedName(existing?.addedByName || state.user?.displayName, state.familyRole),
    addedByRole: existing?.addedByRole || state.familyRole,
    createdAt: existing?.createdAt || now,
  };
  if (isCloudMode()) {
    try {
      await setDoc(doc(db, 'books', state.activeBookId, 'wallets', wId), {
        name: record.name, kind: record.kind, initialBalance: record.initialBalance,
        colorHex: record.colorHex, iconId: record.iconId,
        ...authorMeta(existing, now),
      });
    } catch (err) { handleFirestoreError(err, existing ? 'update' : 'create', `books/${state.activeBookId}/wallets/${wId}`); }
  } else {
    if (existing) state.wallets = state.wallets.map(w => w.id === wId ? record : w);
    else state.wallets.push(record);
    saveLocal(); render();
  }
}

async function removeWallet(id) {
  if (activeWallets().length <= 1) return;
  if (state.walletFilter === id) state.walletFilter = null;
  if (isCloudMode()) {
    try { await deleteDoc(doc(db, 'books', state.activeBookId, 'wallets', id)); }
    catch (err) { handleFirestoreError(err, 'delete', `books/${state.activeBookId}/wallets/${id}`); }
  } else {
    state.wallets = state.wallets.filter(w => w.id !== id);
    saveLocal(); render();
  }
}

async function saveBudget({ categoryId, monthlyLimit }) {
  const now = new Date();
  const existing = state.budgets.find(b => b.categoryId === categoryId) || null;
  const bId = existing ? existing.id : `bdg_${categoryId}`;
  const record = {
    id: bId, categoryId, monthlyLimit: Math.round(monthlyLimit),
    addedByUid: existing?.addedByUid || state.user?.uid || '',
    addedByName: trimmedName(existing?.addedByName || state.user?.displayName, state.familyRole),
    addedByRole: existing?.addedByRole || state.familyRole,
    createdAt: existing?.createdAt || now,
  };
  if (isCloudMode()) {
    try {
      await setDoc(doc(db, 'books', state.activeBookId, 'budgets', bId), {
        categoryId: record.categoryId, monthlyLimit: record.monthlyLimit,
        ...authorMeta(existing, now),
      });
    } catch (err) { handleFirestoreError(err, existing ? 'update' : 'create', `books/${state.activeBookId}/budgets/${bId}`); }
  } else {
    if (existing) state.budgets = state.budgets.map(b => b.id === bId ? record : b);
    else state.budgets.push(record);
    saveLocal(); render();
  }
}

async function removeBudget(id) {
  if (isCloudMode()) {
    try { await deleteDoc(doc(db, 'books', state.activeBookId, 'budgets', id)); }
    catch (err) { handleFirestoreError(err, 'delete', `books/${state.activeBookId}/budgets/${id}`); }
  } else {
    state.budgets = state.budgets.filter(b => b.id !== id);
    saveLocal(); render();
  }
}

async function saveRecurring({ id, title, type, amount, categoryId, walletId, dayOfMonth, note, lastPaidMonth }) {
  const now = new Date();
  const existing = id ? state.recurring.find(r => r.id === id) : null;
  const rId = id || nextId('rec');
  const record = {
    id: rId,
    title: trimmedName(title, 'Rutin', 80),
    type: type === 'income' ? 'income' : 'expense',
    amount: Math.round(amount),
    categoryId: categoryId || 'tagihan',
    walletId: walletId || defaultWalletId(),
    dayOfMonth: Math.max(1, Math.min(31, Math.round(dayOfMonth || 1))),
    note: (note || '').trim().slice(0, 240),
    lastPaidMonth: lastPaidMonth ?? (existing?.lastPaidMonth || ''),
    addedByUid: existing?.addedByUid || state.user?.uid || '',
    addedByName: trimmedName(existing?.addedByName || state.user?.displayName, state.familyRole),
    addedByRole: existing?.addedByRole || state.familyRole,
    createdAt: existing?.createdAt || now,
  };
  if (isCloudMode()) {
    try {
      await setDoc(doc(db, 'books', state.activeBookId, 'recurring', rId), {
        title: record.title, type: record.type, amount: record.amount,
        categoryId: record.categoryId, walletId: record.walletId,
        dayOfMonth: record.dayOfMonth, note: record.note, lastPaidMonth: record.lastPaidMonth,
        ...authorMeta(existing, now),
      });
    } catch (err) { handleFirestoreError(err, existing ? 'update' : 'create', `books/${state.activeBookId}/recurring/${rId}`); }
  } else {
    if (existing) state.recurring = state.recurring.map(r => r.id === rId ? record : r);
    else state.recurring.push(record);
    sortAll(); saveLocal(); render();
  }
}

async function payRecurringNow(recId) {
  const rec = state.recurring.find(r => r.id === recId);
  if (!rec) return;
  const now = new Date();
  await saveTransaction({
    type: rec.type,
    amount: rec.amount,
    categoryId: rec.categoryId,
    date: now,
    note: rec.note ? `${rec.title} (${rec.note})` : `${rec.title} (Rutin)`,
    merchant: '',
    walletId: rec.walletId,
  });
  await saveRecurring({ ...rec, lastPaidMonth: monthKey(now) });
}

async function removeRecurring(id) {
  if (isCloudMode()) {
    try { await deleteDoc(doc(db, 'books', state.activeBookId, 'recurring', id)); }
    catch (err) { handleFirestoreError(err, 'delete', `books/${state.activeBookId}/recurring/${id}`); }
  } else {
    state.recurring = state.recurring.filter(r => r.id !== id);
    saveLocal(); render();
  }
}

async function saveCustomCategory({ label, type, iconId, colorHex }) {
  const now = new Date();
  const cId = nextId('cat');
  const record = {
    id: cId,
    label: trimmedName(label, 'Kustom', 40),
    type: type === 'income' ? 'income' : 'expense',
    iconId: iconId || 'star',
    colorHex: safeHex(colorHex),
    addedByUid: state.user?.uid || '',
    addedByName: trimmedName(state.user?.displayName, state.familyRole),
    addedByRole: state.familyRole,
    createdAt: now,
  };
  if (isCloudMode()) {
    try {
      await setDoc(doc(db, 'books', state.activeBookId, 'categories', cId), {
        label: record.label, type: record.type, iconId: record.iconId, colorHex: record.colorHex,
        ...authorMeta(null, now),
      });
    } catch (err) { handleFirestoreError(err, 'create', `books/${state.activeBookId}/categories/${cId}`); }
  } else {
    state.customCategories.push(record);
    saveLocal(); render();
  }
}

async function removeCustomCategory(id) {
  if (isCloudMode()) {
    try { await deleteDoc(doc(db, 'books', state.activeBookId, 'categories', id)); }
    catch (err) { handleFirestoreError(err, 'delete', `books/${state.activeBookId}/categories/${id}`); }
  } else {
    state.customCategories = state.customCategories.filter(c => c.id !== id);
    saveLocal(); render();
  }
}

async function saveDebt({ id, personName, type, totalAmount, dueDate, note }) {
  const now = new Date();
  const existing = id ? state.debts.find(d => d.id === id) : null;
  const debtId = id || nextId('debt');
  const paidAmount = existing ? Math.min(existing.paidAmount, totalAmount) : 0;
  const payments = existing ? existing.payments : [];
  const record = {
    id: debtId, personName: trimmedName(personName, 'Pihak', 80), type,
    totalAmount: Math.round(totalAmount), paidAmount: Math.round(paidAmount),
    dueDate: dueDate || '', note: (note || '').trim().slice(0, 240), payments,
    addedByUid: existing?.addedByUid || state.user?.uid || '',
    addedByName: trimmedName(existing?.addedByName || state.user?.displayName, state.familyRole),
    addedByRole: existing?.addedByRole || state.familyRole,
    createdAt: existing?.createdAt || now,
  };
  if (isCloudMode()) {
    try {
      await setDoc(doc(db, 'books', state.activeBookId, 'debts', debtId), {
        personName: record.personName, type: record.type, totalAmount: record.totalAmount,
        paidAmount: record.paidAmount, dueDate: record.dueDate, note: record.note,
        paymentsJson: JSON.stringify(record.payments).slice(0, 10000),
        ...authorMeta(existing, now),
      });
    } catch (err) { handleFirestoreError(err, existing ? 'update' : 'create', `books/${state.activeBookId}/debts/${debtId}`); }
  } else {
    if (existing) state.debts = state.debts.map(d => d.id === debtId ? record : d);
    else state.debts.push(record);
    sortAll(); saveLocal(); render();
  }
}

async function payDebt({ debtId, amount, note, alsoAddTx }) {
  const d = state.debts.find(x => x.id === debtId);
  if (!d) return;
  const eff = Math.min(Math.max(0, d.totalAmount - d.paidAmount), Math.round(amount));
  if (eff <= 0) return;
  const now = new Date();
  const nextPayments = [{ id: nextId('dpay'), amount: eff, date: now.toISOString(), note: (note || '').trim() }, ...d.payments];
  const nextPaid = d.paidAmount + eff;
  if (isCloudMode()) {
    try {
      await updateDoc(doc(db, 'books', state.activeBookId, 'debts', d.id), {
        paidAmount: nextPaid, paymentsJson: JSON.stringify(nextPayments).slice(0, 10000), updatedAt: Timestamp.fromDate(now),
      });
    } catch (err) { handleFirestoreError(err, 'update', `books/${state.activeBookId}/debts/${d.id}`); return; }
  } else {
    d.paidAmount = nextPaid; d.payments = nextPayments; sortAll(); saveLocal();
  }
  if (alsoAddTx) {
    const isOwe = d.type === 'owe';
    const base = isOwe ? `Bayar hutang ke ${d.personName}` : `Terima piutang dari ${d.personName}`;
    await saveTransaction({
      type: isOwe ? 'expense' : 'income', amount: eff,
      categoryId: isOwe ? 'bayar_hutang' : 'terima_piutang', date: now,
      note: note?.trim() ? `${base} (${note.trim()})` : base, merchant: '', walletId: defaultWalletId(),
    });
  } else render();
}

async function removeDebt(id) {
  if (isCloudMode()) {
    try { await deleteDoc(doc(db, 'books', state.activeBookId, 'debts', id)); }
    catch (err) { handleFirestoreError(err, 'delete', `books/${state.activeBookId}/debts/${id}`); }
  } else {
    state.debts = state.debts.filter(d => d.id !== id); saveLocal(); render();
  }
}

async function saveGoal({ id, name, targetAmount, initialSaved, iconId, targetDate, note }) {
  const now = new Date();
  const existing = id ? state.savingsGoals.find(g => g.id === id) : null;
  const goalId = id || nextId('goal');
  const savedAmount = existing ? existing.savedAmount : Math.round(initialSaved || 0);
  const entries = existing ? existing.entries : (savedAmount > 0 ? [{ id: nextId('sav'), amount: savedAmount, isDeposit: true, date: now.toISOString(), note: 'Saldo awal' }] : []);
  const record = {
    id: goalId, name: trimmedName(name, 'Tabungan', 80),
    targetAmount: Math.round(targetAmount), savedAmount, iconId: iconId || 'umum',
    targetDate: targetDate || '', note: (note || '').trim().slice(0, 240), entries,
    addedByUid: existing?.addedByUid || state.user?.uid || '',
    addedByName: trimmedName(existing?.addedByName || state.user?.displayName, state.familyRole),
    addedByRole: existing?.addedByRole || state.familyRole,
    createdAt: existing?.createdAt || now,
  };
  if (isCloudMode()) {
    try {
      await setDoc(doc(db, 'books', state.activeBookId, 'savings', goalId), {
        name: record.name, targetAmount: record.targetAmount, savedAmount: record.savedAmount,
        iconId: record.iconId, targetDate: record.targetDate, note: record.note,
        entriesJson: JSON.stringify(record.entries).slice(0, 10000),
        ...authorMeta(existing, now),
      });
    } catch (err) { handleFirestoreError(err, existing ? 'update' : 'create', `books/${state.activeBookId}/savings/${goalId}`); }
  } else {
    if (existing) state.savingsGoals = state.savingsGoals.map(g => g.id === goalId ? record : g);
    else state.savingsGoals.push(record);
    sortAll(); saveLocal(); render();
  }
}

async function adjustGoal({ goalId, amount, isDeposit, note, alsoAddTx }) {
  const g = state.savingsGoals.find(x => x.id === goalId);
  if (!g) return;
  const eff = isDeposit ? Math.round(amount) : Math.min(g.savedAmount, Math.round(amount));
  if (eff <= 0) return;
  const now = new Date();
  const nextEntries = [{ id: nextId('sav'), amount: eff, isDeposit, date: now.toISOString(), note: (note || '').trim() }, ...g.entries];
  const nextSaved = isDeposit ? g.savedAmount + eff : g.savedAmount - eff;
  if (isCloudMode()) {
    try {
      await updateDoc(doc(db, 'books', state.activeBookId, 'savings', g.id), {
        savedAmount: nextSaved, entriesJson: JSON.stringify(nextEntries).slice(0, 10000), updatedAt: Timestamp.fromDate(now),
      });
    } catch (err) { handleFirestoreError(err, 'update', `books/${state.activeBookId}/savings/${g.id}`); return; }
  } else {
    g.savedAmount = nextSaved; g.entries = nextEntries; sortAll(); saveLocal();
  }
  if (alsoAddTx) {
    const base = isDeposit ? `Setor tabungan: ${g.name}` : `Tarik tabungan: ${g.name}`;
    await saveTransaction({
      type: isDeposit ? 'expense' : 'income', amount: eff,
      categoryId: isDeposit ? 'tabungan_keluar' : 'tarik_tabungan', date: now,
      note: note?.trim() ? `${base} (${note.trim()})` : base, merchant: '', walletId: defaultWalletId(),
    });
  } else render();
}

async function removeGoal(id) {
  if (isCloudMode()) {
    try { await deleteDoc(doc(db, 'books', state.activeBookId, 'savings', id)); }
    catch (err) { handleFirestoreError(err, 'delete', `books/${state.activeBookId}/savings/${id}`); }
  } else {
    state.savingsGoals = state.savingsGoals.filter(g => g.id !== id); saveLocal(); render();
  }
}

// ============================================================================
// Derived Analytics (Wallets, Budgets, Recurring, Search, Suami-Istri Split)
// ============================================================================

function walletBalance(walletId) {
  const w = activeWallets().find(x => x.id === walletId);
  let bal = w ? Number(w.initialBalance || 0) : 0;
  const fb = defaultWalletId();
  for (const tx of state.transactions) {
    const src = tx.walletId || fb;
    if (tx.type === 'income' && src === walletId) bal += tx.amount;
    else if (tx.type === 'expense' && src === walletId) bal -= tx.amount;
    else if (tx.type === 'transfer') {
      if (src === walletId) bal -= tx.amount;
      if (tx.toWalletId === walletId) bal += tx.amount;
    }
  }
  return bal;
}

function totalBalance() {
  const init = activeWallets().reduce((s, w) => s + Number(w.initialBalance || 0), 0);
  return init + state.transactions.reduce((s, t) => s + (t.type === 'income' ? t.amount : t.type === 'expense' ? -t.amount : 0), 0);
}
function totalRemainingOwe() { return state.debts.filter(d => d.type === 'owe').reduce((s, d) => s + Math.max(0, d.totalAmount - d.paidAmount), 0); }
function totalRemainingOwed() { return state.debts.filter(d => d.type === 'owedToMe').reduce((s, d) => s + Math.max(0, d.totalAmount - d.paidAmount), 0); }
function totalSavings() { return state.savingsGoals.reduce((s, g) => s + g.savedAmount, 0); }

function periodTx() {
  return state.transactions.filter(tx => {
    if (state.period === 'daily') return isSameDay(tx.date, state.anchorDate);
    if (state.period === 'monthly') return isSameMonth(tx.date, state.anchorDate);
    return true;
  });
}

function filteredHomeTx() {
  const q = state.searchQuery.trim().toLowerCase();
  return periodTx().filter(tx => {
    if (state.typeFilter && tx.type !== state.typeFilter) return false;
    if (state.roleFilter && tx.addedByRole !== state.roleFilter) return false;
    if (state.walletFilter && tx.walletId !== state.walletFilter && tx.toWalletId !== state.walletFilter) return false;
    if (q) {
      const cat = findCat(tx.categoryId, tx.type);
      const hay = `${tx.note} ${tx.merchant} ${tx.addedByRole} ${tx.addedByName} ${cat.label} ${walletName(tx.walletId)}`.toLowerCase();
      if (!hay.includes(q)) return false;
    }
    return true;
  });
}

function budgetStatuses(monthRef) {
  const spentByCat = {};
  state.transactions.filter(t => t.type === 'expense' && isSameMonth(t.date, monthRef)).forEach(t => {
    spentByCat[t.categoryId] = (spentByCat[t.categoryId] || 0) + t.amount;
  });
  return state.budgets.map(b => {
    const spent = spentByCat[b.categoryId] || 0;
    const ratio = b.monthlyLimit > 0 ? spent / b.monthlyLimit : 0;
    return {
      budget: b,
      cat: findCat(b.categoryId, 'expense'),
      spent,
      remaining: b.monthlyLimit - spent,
      ratio,
      over: spent > b.monthlyLimit,
      warn: spent <= b.monthlyLimit && ratio >= 0.8,
    };
  }).sort((a, b) => b.ratio - a.ratio);
}

function unpaidRecurring(ref = new Date()) {
  const mk = monthKey(ref);
  return state.recurring.filter(r => r.lastPaidMonth !== mk);
}

function roleSplitSummary(items) {
  const nonTransfer = items.filter(t => t.type !== 'transfer');
  const map = {};
  let totalExp = 0;
  for (const t of nonTransfer) {
    const r = t.addedByRole || 'Pribadi';
    if (!map[r]) map[r] = { role: r, income: 0, expense: 0, count: 0 };
    map[r].count += 1;
    if (t.type === 'income') map[r].income += t.amount;
    else { map[r].expense += t.amount; totalExp += t.amount; }
  }
  const order = { Suami: 0, Istri: 1, Pribadi: 2 };
  return Object.values(map)
    .sort((a, b) => (order[a.role] ?? 9) - (order[b.role] ?? 9))
    .map(s => ({ ...s, expenseShare: totalExp > 0 ? Math.round((s.expense / totalExp) * 100) : 0 }));
}

function buildCsvText(items, label) {
  const cell = v => {
    const s = String(v ?? '').replace(/"/g, '""');
    return /[",\n\r]/.test(s) ? `"${s}"` : s;
  };
  const lines = ['\uFEFFTanggal,Tipe,Kategori,Dompet,Dompet Tujuan,Nominal,Pencatat,Toko,Catatan'];
  for (const tx of items) {
    const cat = findCat(tx.categoryId, tx.type);
    const tLabel = tx.type === 'income' ? 'Pemasukan' : tx.type === 'transfer' ? 'Transfer' : 'Pengeluaran';
    lines.push([
      cell(dateInputValue(tx.date)), cell(tLabel), cell(cat.label),
      cell(walletName(tx.walletId)), cell(tx.toWalletId ? walletName(tx.toWalletId) : ''),
      tx.amount, cell(tx.addedByRole), cell(tx.merchant), cell(tx.note),
    ].join(','));
  }
  const inc = items.filter(t => t.type === 'income').reduce((s, t) => s + t.amount, 0);
  const exp = items.filter(t => t.type === 'expense').reduce((s, t) => s + t.amount, 0);
  lines.push('');
  lines.push(`Ringkasan,${cell(label)},,,,,,,`);
  lines.push(`Total Pemasukan,,,,,${inc},,,`);
  lines.push(`Total Pengeluaran,,,,,${exp},,,`);
  lines.push(`Selisih Arus Kas,,,,,${inc - exp},,,`);
  return lines.join('\n');
}

function buildReadableSummary(items, label) {
  const inc = items.filter(t => t.type === 'income').reduce((s, t) => s + t.amount, 0);
  const exp = items.filter(t => t.type === 'expense').reduce((s, t) => s + t.amount, 0);
  const splits = roleSplitSummary(items);
  const lines = [
    `=== LAPORAN CATATUANG (${label}) ===`,
    `Total Saldo Bersih : ${fmtRp(totalBalance())}`,
    `Pemasukan          : ${fmtRp(inc)}`,
    `Pengeluaran        : ${fmtRp(exp)}`,
    `Selisih Arus Kas   : ${fmtRp(inc - exp, true)}`,
    `Jumlah Transaksi   : ${items.length}`,
  ];
  if (splits.length) {
    lines.push('', '--- Ringkasan Suami–Istri ---');
    splits.forEach(s => lines.push(`• ${s.role}: Masuk ${fmtRp(s.income)} | Keluar ${fmtRp(s.expense)} (${s.count}x)`));
  }
  lines.push('', '--- Saldo Dompet ---');
  activeWallets().forEach(w => lines.push(`• ${w.name}: ${fmtRp(walletBalance(w.id))}`));
  return lines.join('\n');
}

// ============================================================================
// Mascot & Balance Count-Up Animations
// ============================================================================

function mascotMarkup(size = 54) {
  return `<span class="mascot-wrap" data-act="tap-mascot" title="Tap maskot CatatUang!">
    <img class="mascot-img" src="/icon-192.png" alt="CatatUang Mascot" width="${size}" height="${size}" style="width:${size}px;height:${size}px;" />
  </span>`;
}

function triggerMascotWiggle(el) {
  if (!el) return;
  try { navigator.vibrate?.(12); } catch (_) {}
  el.classList.remove('wiggling');
  void el.offsetWidth;
  el.classList.add('wiggling');
  const icons = ['✨', '🪙', '💛', '⭐', '🌸'];
  for (let i = 0; i < 6; i++) {
    const s = document.createElement('span');
    s.className = 'sparkle-dot';
    s.textContent = icons[i % icons.length];
    const ang = (Math.PI * 2 * i) / 6 + (Math.random() * 0.4 - 0.2);
    const dist = 28 + Math.random() * 20;
    s.style.setProperty('--tx', `${Math.round(Math.cos(ang) * dist)}px`);
    s.style.setProperty('--ty', `${Math.round(Math.sin(ang) * dist)}px`);
    el.appendChild(s);
    setTimeout(() => s.remove(), 680);
  }
  setTimeout(() => el.classList.remove('wiggling'), 600);
}

const lastAnimatedVals = {};
function animateHeroNumbers() {
  document.querySelectorAll('[data-countup]').forEach(el => {
    const key = el.getAttribute('data-countup');
    const target = Number(el.getAttribute('data-val') || 0);
    const prev = key in lastAnimatedVals ? lastAnimatedVals[key] : Math.round(target * 0.72);
    lastAnimatedVals[key] = target;
    if (prev === target) { el.textContent = fmtRp(target); return; }
    const start = performance.now(), dur = 520;
    const tick = (now) => {
      const p = Math.min(1, (now - start) / dur);
      const eased = 1 - Math.pow(1 - p, 3);
      el.textContent = fmtRp(Math.round(prev + (target - prev) * eased));
      if (p < 1) requestAnimationFrame(tick);
    };
    requestAnimationFrame(tick);
  });
}

// ============================================================================
// Screen Rendering (4 Tabs)
// ============================================================================

const NAV_ITEMS = [
  { label: 'Beranda', icon: '👛' },
  { label: 'Statistik', icon: '📊' },
  { label: 'Hutang', icon: '🤝' },
  { label: 'Tabungan', icon: '🐷' },
];

function renderNavigation() {
  document.getElementById('bottom-nav').innerHTML = NAV_ITEMS.map((it, i) => `
    <button class="nav-item ${state.tab === i ? 'active' : ''}" data-act="set-tab" data-idx="${i}">
      <span class="nav-pill">${it.icon}</span><span>${it.label}</span>
    </button>
  `).join('');

  document.getElementById('nav-rail').innerHTML = `
    <div style="margin-bottom:10px;">${mascotMarkup(48)}</div>
    ${NAV_ITEMS.map((it, i) => `
      <button class="nav-item ${state.tab === i ? 'active' : ''}" style="width:100%;" data-act="set-tab" data-idx="${i}">
        <span class="nav-pill">${it.icon}</span><span>${it.label}</span>
      </button>
    `).join('')}
  `;

  const fabBtn = document.getElementById('fab-btn');
  fabBtn.classList.remove('fab-lavender', 'fab-amber', 'fab-pop');
  if (state.tab === 2) fabBtn.classList.add('fab-lavender');
  else if (state.tab === 3) fabBtn.classList.add('fab-amber');
  void fabBtn.offsetWidth;
  fabBtn.classList.add('fab-pop');
  document.getElementById('fab-label').textContent = state.tab === 2 ? 'Hutang' : state.tab === 3 ? 'Target' : 'Catat';
}

function periodLabelText() {
  return state.period === 'daily' ? groupDateLabel(state.anchorDate) : state.period === 'monthly' ? monthYear(state.anchorDate) : 'Semua Waktu';
}

function renderHome() {
  const pItems = periodTx();
  const visible = filteredHomeTx();
  const pInc = pItems.filter(t => t.type === 'income').reduce((s, t) => s + t.amount, 0);
  const pExp = pItems.filter(t => t.type === 'expense').reduce((s, t) => s + t.amount, 0);
  const book = activeBook();
  const bookTitle = book ? book.name : 'Buku Lokal';
  const wallets = activeWallets();
  const alerts = budgetStatuses(new Date()).filter(s => s.over || s.warn);
  const unpaidRec = unpaidRecurring(new Date());

  const groups = {};
  visible.forEach(t => {
    const k = dateInputValue(t.date);
    (groups[k] = groups[k] || []).push(t);
  });
  const groupKeys = Object.keys(groups).sort().reverse();

  return `
    <div class="topbar">
      <h1>CatatUang</h1>
      <div style="display:flex;align-items:center;gap:4px;">
        <button class="icon-btn active" title="Baca Nota" data-act="open-receipt"><span class="scan-ico"></span></button>
        <button class="icon-btn ${isCloudMode() ? 'active' : ''}" title="Buku Keluarga Suami–Istri" data-act="open-family">${isCloudMode() ? '☁️' : '👥'}</button>
        <button class="icon-btn" title="Menu" data-act="open-menu">⋯</button>
      </div>
    </div>

    <div class="quick-bar">
      <button class="book-pill" data-act="open-family">
        <span class="txt">${isCloudMode() ? '👥' : '📘'} ${esc(bookTitle)} · ${esc(state.familyRole)}</span>
        <span style="color:var(--muted);font-size:16px;">›</span>
      </button>
      <button class="scan-pill" data-act="open-receipt"><span class="scan-ico"></span> Baca Nota</button>
    </div>

    ${state.syncError ? `<div class="err-banner">${esc(state.syncError)}</div>` : ''}

    <div class="hero-card">
      <div class="hero-top">
        <div style="min-width:0;">
          <div class="hero-label">Total Saldo Bersih</div>
          <div class="hero-amount" data-countup="balance" data-val="${totalBalance()}" style="margin-bottom:4px;">${fmtRp(totalBalance())}</div>
        </div>
        ${mascotMarkup(58)}
      </div>
      <div class="hero-grid" style="margin-top:14px;">
        <div class="hero-mini">
          <div class="hero-mini-ico" style="background:var(--green-soft);color:var(--green);">↓</div>
          <div style="min-width:0;">
            <div style="font-size:11px;color:var(--muted);font-weight:700;">Pemasukan</div>
            <div style="font-size:13px;font-weight:900;color:var(--text);overflow:hidden;text-overflow:ellipsis;white-space:nowrap;">${fmtRp(pInc)}</div>
          </div>
        </div>
        <div class="hero-mini">
          <div class="hero-mini-ico" style="background:var(--red-soft);color:var(--red);">↑</div>
          <div style="min-width:0;">
            <div style="font-size:11px;color:var(--muted);font-weight:700;">Pengeluaran</div>
            <div style="font-size:13px;font-weight:900;color:var(--text);overflow:hidden;text-overflow:ellipsis;white-space:nowrap;">${fmtRp(pExp)}</div>
          </div>
        </div>
      </div>
    </div>

    <div class="section-head">
      <span class="section-title">Dompet & Rekening</span>
      <div style="display:flex;gap:4px;">
        <button class="link-btn" style="color:var(--blue);" data-act="open-transfer">⇄ Transfer</button>
        <button class="link-btn" data-act="open-wallet">+ Dompet</button>
      </div>
    </div>
    <div class="wallet-strip">
      ${wallets.map(w => {
        const bal = walletBalance(w.id);
        const sel = state.walletFilter === w.id;
        return `
          <div class="wallet-card ${sel ? 'selected' : ''}" data-act="toggle-wallet" data-id="${esc(w.id)}">
            <button class="wallet-edit-btn" title="Ubah dompet" data-act="edit-wallet" data-id="${esc(w.id)}">✏️</button>
            <div style="display:flex;align-items:center;gap:6px;padding-right:22px;">
              <span style="width:24px;height:24px;border-radius:8px;background:${safeHex(w.colorHex)}22;display:inline-flex;align-items:center;justify-content:center;font-size:13px;">${emojiForWalletKind(w.kind)}</span>
              <span style="font-size:12px;font-weight:800;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;">${esc(w.name)}</span>
            </div>
            <div style="font-size:14px;font-weight:900;margin-top:10px;color:${bal < 0 ? 'var(--red)' : 'var(--text)'};">${fmtRp(bal)}</div>
          </div>
        `;
      }).join('')}
    </div>

    ${alerts.length ? `
      <div class="banner-pill ${alerts[0].over ? 'banner-danger' : 'banner-warn'}" data-act="open-budgets">
        <div style="font-size:12px;font-weight:800;">
          ⚠️ ${alerts[0].over
            ? `Anggaran ${esc(alerts[0].cat.label)} melebihi batas (${Math.round(alerts[0].ratio*100)}%)!`
            : `Anggaran ${esc(alerts[0].cat.label)} sudah ${Math.round(alerts[0].ratio*100)}% bulan ini.`}
        </div>
        <span style="font-size:16px;color:var(--muted);">›</span>
      </div>
    ` : ''}

    ${unpaidRec.length ? `
      <div class="banner-pill banner-rec">
        <div style="min-width:0;cursor:pointer;" data-act="open-recurring">
          <div style="font-size:12px;font-weight:900;">🗓️ ${unpaidRec.length} Rutin belum dicatat bulan ini</div>
          <div style="font-size:11.5px;color:var(--muted);font-weight:700;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;">${esc(unpaidRec[0].title)} · ${fmtRp(unpaidRec[0].amount)}</div>
        </div>
        <button class="btn btn-purple" style="padding:7px 13px;font-size:12px;border-radius:12px;" data-act="pay-rec" data-id="${esc(unpaidRec[0].id)}">Catat</button>
      </div>
    ` : ''}

    <div class="quick-grid">
      <button class="quick-card" style="background:var(--amber-soft);border-color:#FDE68A;" data-act="set-tab" data-idx="3">
        <div style="font-size:18px;">🐷</div>
        <div style="font-size:11px;color:var(--muted);font-weight:700;margin-top:5px;">Tabungan</div>
        <div style="font-size:13.5px;font-weight:900;margin-top:2px;">${fmtCompact(totalSavings())}</div>
      </button>
      <button class="quick-card" style="background:var(--red-soft);border-color:#FECDD3;" data-act="set-tab" data-idx="2">
        <div style="font-size:18px;">🤝</div>
        <div style="font-size:11px;color:var(--muted);font-weight:700;margin-top:5px;">Sisa Hutang</div>
        <div style="font-size:13.5px;font-weight:900;margin-top:2px;">${fmtCompact(totalRemainingOwe())}</div>
      </button>
      <button class="quick-card" style="background:var(--mint-soft);border-color:#A7F3D0;" data-act="set-tab" data-idx="2">
        <div style="font-size:18px;">💵</div>
        <div style="font-size:11px;color:var(--muted);font-weight:700;margin-top:5px;">Piutang</div>
        <div style="font-size:13.5px;font-weight:900;margin-top:2px;">${fmtCompact(totalRemainingOwed())}</div>
      </button>
    </div>

    <div class="tool-strip">
      <button class="tool-pill" data-act="open-bank-notif">🔔 Notif Bank</button>
      <button class="tool-pill" data-act="open-budgets">🎯 Anggaran</button>
      <button class="tool-pill" data-act="open-recurring">🗓️ Rutin</button>
      <button class="tool-pill" data-act="open-categories">🏷️ Kategori</button>
      <button class="tool-pill" data-act="open-export">📥 Ekspor CSV/PDF</button>
    </div>

    <div class="seg-control">
      ${[['daily','Harian'],['monthly','Bulanan'],['all','Semua']].map(([v,l]) => `
        <button class="seg-btn ${state.period === v ? 'active' : ''}" data-act="set-period" data-val="${v}">${l}</button>
      `).join('')}
    </div>

    ${state.period !== 'all' ? `
      <div class="date-stepper">
        <button class="icon-btn" data-act="step-date" data-delta="-1">‹</button>
        <span>${esc(periodLabelText())}</span>
        <button class="icon-btn" data-act="step-date" data-delta="1">›</button>
      </div>
    ` : ''}

    <div class="search-box">
      <span class="s-ico">🔍</span>
      <input id="home-search" placeholder="Cari catatan, toko, kategori, dompet..." value="${esc(state.searchQuery)}" />
      ${state.searchQuery ? `<button class="s-clr" data-act="clear-search">✕</button>` : ''}
    </div>

    <div class="chip-row">
      <button class="chip ${!state.typeFilter ? 'dark' : ''}" data-act="set-type-filter" data-val="">Semua (${pItems.length})</button>
      <button class="chip ${state.typeFilter === 'expense' ? 'dark' : ''}" data-act="set-type-filter" data-val="expense">Keluar</button>
      <button class="chip ${state.typeFilter === 'income' ? 'dark' : ''}" data-act="set-type-filter" data-val="income">Masuk</button>
      <button class="chip ${state.typeFilter === 'transfer' ? 'dark' : ''}" data-act="set-type-filter" data-val="transfer">Transfer</button>
      <button class="chip ${state.roleFilter === 'Suami' ? 'dark' : ''}" data-act="toggle-role-filter" data-val="Suami">Suami</button>
      <button class="chip ${state.roleFilter === 'Istri' ? 'dark' : ''}" data-act="toggle-role-filter" data-val="Istri">Istri</button>
      ${state.walletFilter ? `<button class="chip dark" data-act="toggle-wallet" data-id="${esc(state.walletFilter)}">Dompet: ${esc(walletName(state.walletFilter))} ×</button>` : ''}
    </div>

    ${groupKeys.length === 0 ? `
      <div class="empty-box">
        <div style="margin-bottom:12px;">${mascotMarkup(76)}</div>
        <div style="font-size:16px;font-weight:800;">Belum ada transaksi</div>
        <p style="font-size:13px;color:var(--muted);margin:6px 0 16px;">Tekan <b>+ Catat</b> atau <b>Baca Nota</b> untuk mulai mencatat keuangan keluarga.</p>
        ${state.transactions.length === 0 && !isCloudMode() ? `<button class="btn btn-outline" data-act="load-sample">✨ Coba dengan Data Contoh</button>` : ''}
      </div>
    ` : groupKeys.map(k => {
      const items = groups[k];
      const dayNet = items.reduce((s, t) => s + (t.type === 'income' ? t.amount : t.type === 'expense' ? -t.amount : 0), 0);
      return `
        <div class="group-head">
          <span>${esc(groupDateLabel(items[0].date))}</span>
          <span style="color:${dayNet >= 0 ? 'var(--green)' : 'var(--red)'}">${fmtRp(dayNet, true)}</span>
        </div>
        <div class="tx-list-card">
          ${items.map(tx => {
            const cat = findCat(tx.categoryId, tx.type);
            const isInc = tx.type === 'income';
            const isTrf = tx.type === 'transfer';
            const badge = tx.addedByRole === 'Suami'
              ? '<span class="role-badge role-suami">Suami</span>'
              : tx.addedByRole === 'Istri' ? '<span class="role-badge role-istri">Istri</span>' : '';
            const sub = [tx.note, !isTrf ? walletName(tx.walletId) : ''].filter(Boolean).join(' · ');
            return `
              <div class="tx-row" data-act="edit-tx" data-id="${esc(tx.id)}">
                <div class="cat-ico" style="background:${safeHex(cat.color)}20;">${cat.emoji}</div>
                <div style="flex:1;min-width:0;">
                  <div style="font-weight:800;font-size:14.5px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">${esc(cat.label)}${badge}</div>
                  ${sub ? `<div style="font-size:12px;color:var(--muted);white-space:nowrap;overflow:hidden;text-overflow:ellipsis;margin-top:2px;">${esc(sub)}</div>` : ''}
                </div>
                <div style="font-weight:900;font-size:14px;color:${isTrf ? 'var(--blue)' : isInc ? 'var(--green)' : 'var(--red)'};white-space:nowrap;">
                  ${isTrf ? fmtRp(tx.amount) : fmtRp(isInc ? tx.amount : -tx.amount, true)}
                </div>
                <button class="icon-btn" style="width:30px;height:30px;font-size:15px;color:var(--muted);" data-act="del-tx" data-id="${esc(tx.id)}" title="Hapus">🗑️</button>
              </div>
            `;
          }).join('')}
        </div>
      `;
    }).join('')}
  `;
}

function renderStats() {
  const items = periodTx();
  const inc = items.filter(t => t.type === 'income').reduce((s, t) => s + t.amount, 0);
  const exp = items.filter(t => t.type === 'expense').reduce((s, t) => s + t.amount, 0);
  const net = inc - exp;
  const rate = inc > 0 ? Math.max(-100, Math.min(100, Math.round((net / inc) * 100))) : 0;
  const splits = roleSplitSummary(items);
  const bStatuses = budgetStatuses(state.anchorDate);

  const byCat = {};
  items.filter(t => t.type === 'expense').forEach(t => { byCat[t.categoryId] = (byCat[t.categoryId] || 0) + t.amount; });
  const breakdown = Object.entries(byCat)
    .map(([id, total]) => ({ cat: findCat(id, 'expense'), total, pct: exp > 0 ? (total / exp) * 100 : 0 }))
    .sort((a, b) => b.total - a.total);

  const r = 72, circ = 2 * Math.PI * r;
  let off = 0;
  const slices = breakdown.map(b => {
    const dash = (b.pct / 100) * circ;
    const el = `<circle r="${r}" cx="96" cy="96" fill="transparent" stroke="${safeHex(b.cat.color)}" stroke-width="24" stroke-linecap="round" stroke-dasharray="${Math.max(2, dash - 3)} ${circ}" stroke-dashoffset="${-off}" />`;
    off += dash;
    return el;
  }).join('');

  const today = new Date();
  const points = [];
  for (let i = 6; i >= 0; i--) {
    const d = new Date(today.getFullYear(), today.getMonth(), today.getDate() - i);
    let dInc = 0, dExp = 0;
    state.transactions.forEach(tx => {
      if (isSameDay(tx.date, d)) {
        if (tx.type === 'income') dInc += tx.amount;
        else if (tx.type === 'expense') dExp += tx.amount;
      }
    });
    points.push({ d, dInc, dExp });
  }
  const maxVal = Math.max(1, ...points.flatMap(p => [p.dInc, p.dExp]));

  return `
    <div class="topbar">
      <h1>Statistik & Grafik</h1>
      <button class="icon-btn active" title="Ekspor Laporan" data-act="open-export">📥</button>
    </div>

    <div class="seg-control" style="margin-top:4px;">
      ${[['daily','Harian'],['monthly','Bulanan'],['all','Semua']].map(([v,l]) => `
        <button class="seg-btn ${state.period === v ? 'active' : ''}" data-act="set-period" data-val="${v}">${l}</button>
      `).join('')}
    </div>

    ${state.period !== 'all' ? `
      <div class="date-stepper">
        <button class="icon-btn" data-act="step-date" data-delta="-1">‹</button>
        <span>${esc(periodLabelText())}</span>
        <button class="icon-btn" data-act="step-date" data-delta="1">›</button>
      </div>
    ` : ''}

    <div class="hero-grid" style="margin-top:14px;">
      <div class="card" style="background:var(--green-soft);border-color:#A7F3D0;">
        <div style="font-size:12px;font-weight:700;color:var(--muted);">Pemasukan</div>
        <div style="font-size:16px;font-weight:900;color:var(--green);margin-top:5px;">${fmtRp(inc)}</div>
      </div>
      <div class="card" style="background:var(--red-soft);border-color:#FECDD3;">
        <div style="font-size:12px;font-weight:700;color:var(--muted);">Pengeluaran</div>
        <div style="font-size:16px;font-weight:900;color:var(--red);margin-top:5px;">${fmtRp(exp)}</div>
      </div>
    </div>

    <div class="card" style="margin-top:10px;display:flex;justify-content:space-between;align-items:center;gap:10px;">
      <div style="min-width:0;">
        <div style="font-size:12.5px;color:var(--muted);font-weight:700;">Selisih Arus Kas</div>
        <div style="font-size:18px;font-weight:900;color:${net >= 0 ? 'var(--green)' : 'var(--red)'};margin-top:4px;">${fmtRp(net, true)}</div>
      </div>
      <div style="background:var(--butter);border-radius:14px;padding:8px 14px;text-align:right;flex-shrink:0;">
        <div style="font-size:11px;color:var(--muted);font-weight:700;">Rasio Hemat</div>
        <div style="font-size:15px;font-weight:900;">${rate}%</div>
      </div>
    </div>

    <div class="card" style="margin-top:14px;padding:18px;">
      <div style="font-size:16px;font-weight:900;">Ringkasan Suami–Istri</div>
      <div style="font-size:12.5px;color:var(--muted);margin-top:2px;">Kontribusi pemasukan & pengeluaran per pencatat</div>
      ${splits.length === 0 ? `<div style="color:var(--muted);padding:16px 0;font-size:13px;">Belum ada transaksi pada periode ini.</div>` : `
        <div style="display:flex;flex-direction:column;gap:10px;margin-top:14px;">
          ${splits.map(s => {
            const col = s.role === 'Suami' ? '#1D4ED8' : s.role === 'Istri' ? '#BE185D' : '#475569';
            return `
              <div style="padding:12px;border-radius:16px;background:${col}12;border:1px solid ${col}33;">
                <div style="display:flex;justify-content:space-between;font-size:13.5px;font-weight:900;color:${col};">
                  <span>${esc(s.role)} · ${s.count} transaksi</span>
                  <span style="color:var(--muted);font-size:12px;">${s.expenseShare}% keluar</span>
                </div>
                <div style="display:flex;justify-content:space-between;font-size:12px;font-weight:700;margin-top:6px;">
                  <span style="color:var(--green);">Masuk: ${fmtRp(s.income)}</span>
                  <span style="color:var(--red);">Keluar: ${fmtRp(s.expense)}</span>
                </div>
                <div class="progress-track" style="height:6px;margin-top:7px;background:#fff;">
                  <div class="progress-fill" style="width:${s.expenseShare}%;background:${col};"></div>
                </div>
              </div>
            `;
          }).join('')}
        </div>
      `}
    </div>

    <div class="card" style="margin-top:14px;padding:18px;">
      <div style="display:flex;justify-content:space-between;align-items:center;">
        <div>
          <div style="font-size:16px;font-weight:900;">Anggaran Bulanan</div>
          <div style="font-size:12.5px;color:var(--muted);margin-top:2px;">Batas pengeluaran · ${esc(monthYear(state.anchorDate))}</div>
        </div>
        <button class="link-btn" data-act="open-budgets">Atur</button>
      </div>
      ${bStatuses.length === 0 ? `
        <div style="margin-top:12px;">
          <div style="font-size:13px;color:var(--muted);margin-bottom:10px;">Belum ada batas anggaran bulanan.</div>
          <button class="btn btn-outline" style="width:100%;" data-act="open-budgets">+ Buat Batas Anggaran</button>
        </div>
      ` : `<div style="display:flex;flex-direction:column;gap:12px;margin-top:14px;">
        ${bStatuses.map(st => {
          const barCol = st.over ? 'var(--red)' : st.warn ? 'var(--amber)' : 'var(--primary)';
          return `
            <div>
              <div style="display:flex;justify-content:space-between;font-size:13.5px;font-weight:800;">
                <span>${st.cat.emoji} ${esc(st.cat.label)}</span>
                <span style="color:${barCol};">${Math.round(st.ratio*100)}%</span>
              </div>
              <div class="progress-track" style="height:7px;margin:6px 0 4px;">
                <div class="progress-fill" style="width:${Math.min(100, Math.round(st.ratio*100))}%;background:${barCol};"></div>
              </div>
              <div style="display:flex;justify-content:space-between;font-size:11.5px;color:var(--muted);font-weight:700;">
                <span>${fmtRp(st.spent)} / ${fmtRp(st.budget.monthlyLimit)}</span>
                <span style="color:${st.over ? 'var(--red)' : 'var(--primary-dark)'};">${st.over ? `Lebih ${fmtCompact(-st.remaining)}` : `Sisa ${fmtCompact(st.remaining)}`}</span>
              </div>
            </div>
          `;
        }).join('')}
      </div>`}
    </div>

    <div class="card" style="margin-top:14px;padding:18px;">
      <div style="font-size:16px;font-weight:900;">Pengeluaran per Kategori</div>
      <div style="font-size:12.5px;color:var(--muted);margin-top:2px;">Distribusi pengeluaran pada periode terpilih</div>
      ${breakdown.length === 0 ? `<div style="text-align:center;color:var(--muted);padding:32px 0;font-size:13.5px;">Belum ada pengeluaran pada periode ini.</div>` : `
        <div style="display:flex;justify-content:center;position:relative;margin:20px 0;">
          <svg class="donut-svg" width="192" height="192" viewBox="0 0 192 192">
            <circle r="${r}" cx="96" cy="96" fill="transparent" stroke="#F3ECE2" stroke-width="24" />
            ${slices}
          </svg>
          <div style="position:absolute;inset:0;display:flex;flex-direction:column;align-items:center;justify-content:center;">
            <span style="font-size:12px;color:var(--muted);font-weight:700;">Total Keluar</span>
            <span style="font-size:20px;font-weight:900;margin-top:2px;">${fmtCompact(exp)}</span>
          </div>
        </div>
        <div style="display:flex;flex-direction:column;gap:12px;">
          ${breakdown.map(b => `
            <div style="display:flex;align-items:center;gap:12px;">
              <div class="cat-ico" style="width:36px;height:36px;font-size:17px;background:${safeHex(b.cat.color)}20;">${b.cat.emoji}</div>
              <div style="flex:1;min-width:0;">
                <div style="display:flex;justify-content:space-between;font-size:13.5px;font-weight:800;">
                  <span>${esc(b.cat.label)}</span><span>${fmtRp(b.total)}</span>
                </div>
                <div style="display:flex;align-items:center;gap:10px;margin-top:5px;">
                  <div class="progress-track" style="height:7px;flex:1;"><div class="progress-fill" style="width:${b.pct}%;background:${safeHex(b.cat.color)};"></div></div>
                  <span style="font-size:12px;font-weight:700;color:var(--muted);width:36px;text-align:right;">${Math.round(b.pct)}%</span>
                </div>
              </div>
            </div>
          `).join('')}
        </div>
      `}
    </div>

    <div class="card" style="margin-top:14px;padding:18px;">
      <div style="font-size:16px;font-weight:900;">Arus Kas 7 Hari Terakhir</div>
      <div style="font-size:12.5px;color:var(--muted);margin-top:2px;">Perbandingan pemasukan & pengeluaran harian</div>
      <div style="display:flex;justify-content:flex-end;gap:14px;font-size:12px;font-weight:700;color:var(--muted);margin:14px 0 12px;">
        <span><span style="display:inline-block;width:10px;height:10px;border-radius:3px;background:var(--green);margin-right:5px;"></span>Pemasukan</span>
        <span><span style="display:inline-block;width:10px;height:10px;border-radius:3px;background:var(--red);margin-right:5px;"></span>Pengeluaran</span>
      </div>
      <div style="display:grid;grid-template-columns:repeat(7,1fr);gap:4px;height:165px;align-items:end;">
        ${points.map((p, idx) => {
          const hInc = p.dInc > 0 ? Math.max(8, Math.round((p.dInc / maxVal) * 116)) : 4;
          const hExp = p.dExp > 0 ? Math.max(8, Math.round((p.dExp / maxVal) * 116)) : 4;
          const delay = idx * 45;
          return `
            <div style="display:flex;flex-direction:column;align-items:center;height:100%;justify-content:flex-end;">
              <div style="display:flex;align-items:flex-end;gap:4px;flex:1;">
                <div class="bar-anim" style="animation-delay:${delay}ms;width:10px;height:${hInc}px;border-radius:6px;background:${p.dInc > 0 ? 'var(--green)' : '#EFE6DA'};"></div>
                <div class="bar-anim" style="animation-delay:${delay + 35}ms;width:10px;height:${hExp}px;border-radius:6px;background:${p.dExp > 0 ? 'var(--red)' : '#EFE6DA'};"></div>
              </div>
              <div style="font-size:11.5px;font-weight:700;margin-top:8px;">${DAYS_SHORT[p.d.getDay()]}</div>
              <div style="font-size:10.5px;color:var(--muted);">${p.d.getDate()}</div>
            </div>
          `;
        }).join('')}
      </div>
    </div>
  `;
}

function renderDebts() {
  const list = state.debts.filter(d => {
    if (state.debtFilter && d.type !== state.debtFilter) return false;
    const settled = d.paidAmount >= d.totalAmount && d.totalAmount > 0;
    if (!state.showSettledDebts && settled) return false;
    return true;
  });
  return `
    <div class="topbar"><h1>Hutang & Piutang</h1></div>
    <div class="hero-grid" style="margin-top:4px;">
      <div class="card" style="background:var(--red-soft);border-color:#FECDD3;">
        <div style="font-size:13px;font-weight:800;">Hutang Saya</div>
        <div style="font-size:11px;color:var(--muted);font-weight:600;">Harus dibayar</div>
        <div style="font-size:15.5px;font-weight:900;color:var(--red);margin-top:8px;">${fmtRp(totalRemainingOwe())}</div>
      </div>
      <div class="card" style="background:var(--mint-soft);border-color:#A7F3D0;">
        <div style="font-size:13px;font-weight:800;">Piutang</div>
        <div style="font-size:11px;color:var(--muted);font-weight:600;">Akan diterima</div>
        <div style="font-size:15.5px;font-weight:900;color:var(--green);margin-top:8px;">${fmtRp(totalRemainingOwed())}</div>
      </div>
    </div>
    <div style="display:flex;align-items:center;justify-content:space-between;gap:8px;margin-top:14px;">
      <div class="chip-row" style="margin-top:0;">
        <button class="chip ${!state.debtFilter ? 'teal' : ''}" data-act="set-debt-filter" data-val="">Semua</button>
        <button class="chip ${state.debtFilter === 'owe' ? 'teal' : ''}" data-act="set-debt-filter" data-val="owe">Hutang Saya</button>
        <button class="chip ${state.debtFilter === 'owedToMe' ? 'teal' : ''}" data-act="set-debt-filter" data-val="owedToMe">Piutang</button>
      </div>
      <button class="icon-btn" title="Tampilkan/Sembunyikan Lunas" data-act="toggle-settled">${state.showSettledDebts ? '👁️' : '🙈'}</button>
    </div>
    ${list.length === 0 ? `
      <div class="empty-box">
        <div style="margin-bottom:12px;">${mascotMarkup(76)}</div>
        <div style="font-size:16px;font-weight:800;">Belum ada catatan hutang / piutang</div>
        <p style="font-size:13px;color:var(--muted);margin-top:6px;">Tekan <b>+ Hutang</b> untuk mencatat pinjaman atau piutang beserta jatuh temponya.</p>
      </div>
    ` : `<div style="display:flex;flex-direction:column;gap:12px;margin-top:14px;">
      ${list.map(d => {
        const rem = Math.max(0, d.totalAmount - d.paidAmount);
        const settled = rem === 0 && d.totalAmount > 0;
        const isOwe = d.type === 'owe';
        const pct = d.totalAmount > 0 ? Math.min(100, Math.round((d.paidAmount / d.totalAmount) * 100)) : 0;
        const accent = settled ? '#7A6D66' : (isOwe ? '#E11D48' : '#059669');
        const dueDt = d.dueDate ? new Date(d.dueDate) : null;
        const overdue = !settled && dueDt && dueDt < new Date(new Date().setHours(0,0,0,0));
        return `
          <div class="card" style="padding:16px;border-color:${overdue ? '#FDA4AF' : 'var(--border)'};">
            <div style="display:flex;align-items:center;gap:12px;">
              <div class="cat-ico" style="width:42px;height:42px;background:${accent}18;color:${accent};font-weight:900;">${isOwe ? '↑' : '↓'}</div>
              <div style="flex:1;min-width:0;">
                <div style="display:flex;align-items:center;justify-content:space-between;gap:8px;">
                  <strong style="font-size:15.5px;">${esc(d.personName)}</strong>
                  <span style="padding:3px 9px;border-radius:99px;font-size:11px;font-weight:800;background:${settled ? 'var(--green-soft)' : accent + '18'};color:${settled ? 'var(--green)' : accent};">
                    ${settled ? 'Lunas' : (isOwe ? 'Hutang' : 'Piutang')}
                  </span>
                </div>
                ${d.note ? `<div style="font-size:12.5px;color:var(--muted);margin-top:2px;">${esc(d.note)}</div>` : ''}
              </div>
            </div>
            <div style="display:flex;justify-content:space-between;margin-top:14px;">
              <div><div style="font-size:11.5px;color:var(--muted);font-weight:600;">Sisa Tagihan</div><div style="font-size:17px;font-weight:900;color:${accent};">${fmtRp(rem)}</div></div>
              <div style="text-align:right;"><div style="font-size:11.5px;color:var(--muted);font-weight:600;">Total Awal</div><div style="font-size:13.5px;font-weight:800;">${fmtRp(d.totalAmount)}</div></div>
            </div>
            <div class="progress-track" style="height:8px;margin-top:10px;"><div class="progress-fill" style="width:${pct}%;background:${settled ? 'var(--green)' : accent};"></div></div>
            <div style="display:flex;justify-content:space-between;font-size:12px;color:var(--muted);font-weight:600;margin-top:8px;gap:8px;">
              <span>Terbayar ${pct}% (${fmtCompact(d.paidAmount)})</span>
              ${dueDt ? `<span style="color:${overdue ? 'var(--red)' : 'var(--muted)'};font-weight:700;">${overdue ? 'Lewat tempo: ' : 'Tempo: '}${shortDate(dueDt)}</span>` : ''}
            </div>
            <div style="display:flex;align-items:center;gap:8px;margin-top:12px;">
              ${!settled ? `<button class="btn btn-tonal" style="flex:1;padding:10px;" data-act="pay-debt" data-id="${esc(d.id)}">💵 ${isOwe ? 'Bayar / Cicil' : 'Terima Bayar'}</button>` : '<div style="flex:1;"></div>'}
              <button class="icon-btn" data-act="edit-debt" data-id="${esc(d.id)}" title="Ubah">✏️</button>
              <button class="icon-btn" data-act="del-debt" data-id="${esc(d.id)}" title="Hapus">🗑️</button>
            </div>
          </div>
        `;
      }).join('')}
    </div>`}
  `;
}

function renderSavings() {
  const saved = totalSavings();
  const target = state.savingsGoals.reduce((s, g) => s + g.targetAmount, 0);
  const overallPct = target > 0 ? Math.min(100, Math.round((saved / target) * 100)) : 0;
  return `
    <div class="topbar"><h1>Tabungan & Target</h1></div>
    <div class="hero-card hero-amber">
      <div class="hero-top">
        <div style="min-width:0;">
          <div class="hero-label">Total Tabungan Terkumpul</div>
          <div class="hero-amount" data-countup="savings" data-val="${saved}" style="margin-bottom:10px;">${fmtRp(saved)}</div>
        </div>
        ${mascotMarkup(56)}
      </div>
      <div class="progress-track" style="background:rgba(255,255,255,0.72);"><div class="progress-fill" style="width:${overallPct}%;background:var(--amber);"></div></div>
      <div style="display:flex;justify-content:space-between;font-size:12px;font-weight:700;color:var(--muted);margin-top:8px;">
        <span>${state.savingsGoals.length} target tabungan</span>
        <span style="color:var(--text);font-weight:800;">${target > 0 ? `${overallPct}% dari ${fmtCompact(target)}` : 'Belum ada target'}</span>
      </div>
    </div>
    ${state.savingsGoals.length === 0 ? `
      <div class="empty-box">
        <div style="margin-bottom:12px;">${mascotMarkup(76)}</div>
        <div style="font-size:16px;font-weight:800;">Belum ada target tabungan</div>
        <p style="font-size:13px;color:var(--muted);margin-top:6px;">Buat celengan untuk dana darurat, liburan keluarga, atau target lainnya.</p>
      </div>
    ` : `<div style="display:flex;flex-direction:column;gap:12px;margin-top:14px;">
      ${state.savingsGoals.map(g => {
        const opt = findSavingsIcon(g.iconId);
        const pct = g.targetAmount > 0 ? Math.min(100, Math.round((g.savedAmount / g.targetAmount) * 100)) : 0;
        const rem = Math.max(0, g.targetAmount - g.savedAmount);
        const reached = g.targetAmount > 0 && g.savedAmount >= g.targetAmount;
        return `
          <div class="card" style="padding:16px;">
            <div style="display:flex;align-items:center;gap:12px;">
              <div class="cat-ico" style="width:44px;height:44px;background:${opt.color}20;">${opt.emoji}</div>
              <div style="flex:1;min-width:0;">
                <div style="display:flex;align-items:center;justify-content:space-between;gap:8px;">
                  <strong style="font-size:15.5px;">${esc(g.name)}</strong>
                  ${reached ? `<span style="padding:3px 9px;border-radius:99px;font-size:11px;font-weight:800;background:var(--green-soft);color:var(--green);">Tercapai!</span>` : ''}
                </div>
                ${g.note ? `<div style="font-size:12.5px;color:var(--muted);margin-top:2px;">${esc(g.note)}</div>` : ''}
              </div>
            </div>
            <div style="display:flex;justify-content:space-between;align-items:baseline;margin-top:14px;gap:8px;">
              <div style="font-size:17px;font-weight:900;color:${opt.color};">${fmtRp(g.savedAmount)}</div>
              <div style="font-size:12.5px;font-weight:600;color:var(--muted);">Target ${fmtRp(g.targetAmount)}</div>
            </div>
            <div class="progress-track" style="margin-top:8px;"><div class="progress-fill" style="width:${pct}%;background:${opt.color};"></div></div>
            <div style="display:flex;justify-content:space-between;font-size:12px;color:var(--muted);font-weight:600;margin-top:8px;gap:8px;">
              <span>${pct}% · Kurang ${fmtCompact(rem)}</span>
              ${g.targetDate ? `<span>${shortDate(new Date(g.targetDate))}</span>` : ''}
            </div>
            <div style="display:flex;align-items:center;gap:8px;margin-top:12px;">
              <button class="btn btn-tonal" style="flex:1;padding:10px;" data-act="goal-dep" data-id="${esc(g.id)}">+ Setor</button>
              <button class="btn btn-outline" style="flex:1;padding:10px;" ${g.savedAmount <= 0 ? 'disabled' : ''} data-act="goal-wdr" data-id="${esc(g.id)}">− Tarik</button>
              <button class="icon-btn" data-act="edit-goal" data-id="${esc(g.id)}" title="Ubah">✏️</button>
              <button class="icon-btn" data-act="del-goal" data-id="${esc(g.id)}" title="Hapus">🗑️</button>
            </div>
          </div>
        `;
      }).join('')}
    </div>`}
  `;
}

function render() {
  renderNavigation();
  const el = document.getElementById('main-content');
  el.innerHTML = state.tab === 0 ? renderHome() : state.tab === 1 ? renderStats() : state.tab === 2 ? renderDebts() : renderSavings();
  animateHeroNumbers();
  const searchEl = document.getElementById('home-search');
  if (searchEl) {
    searchEl.addEventListener('input', (e) => {
      state.searchQuery = e.target.value;
      const pos = e.target.selectionStart;
      render();
      const again = document.getElementById('home-search');
      if (again) { again.focus(); again.setSelectionRange(pos, pos); }
    });
  }
}

// ============================================================================
// Modals (All 6 New Features + Core Modals)
// ============================================================================

function openModal(html) {
  document.getElementById('modal-sheet').innerHTML = `<div class="handle"></div>${html}`;
  document.getElementById('modal-backdrop').classList.add('open');
}
function closeModal() {
  document.getElementById('modal-backdrop').classList.remove('open');
}

function openMenuSheet() {
  openModal(`
    <h3 style="margin:0 0 14px;font-size:18px;font-weight:900;">Menu CatatUang</h3>
    <div style="display:flex;flex-direction:column;gap:9px;">
      <button class="btn btn-tonal" data-act="m-family">👥 Buku Keuangan Suami–Istri</button>
      <button class="btn btn-outline" data-act="m-bank-notif">🔔 Baca Notif Bank & E-Wallet</button>
      <button class="btn btn-outline" data-act="m-transfer">⇄ Transfer Antar Dompet</button>
      <button class="btn btn-outline" data-act="m-budgets">🎯 Anggaran Bulanan</button>
      <button class="btn btn-outline" data-act="m-recurring">🗓️ Tagihan & Transaksi Rutin</button>
      <button class="btn btn-outline" data-act="m-categories">🏷️ Kategori Kustom</button>
      <button class="btn btn-outline" data-act="m-export">📥 Ekspor Laporan (CSV / PDF)</button>
      ${!isCloudMode() ? `<button class="btn btn-outline" data-act="m-sample">✨ Isi Data Contoh (Lokal)</button>` : ''}
      ${!isCloudMode() ? `<button class="btn btn-outline" style="color:var(--red);" data-act="m-clear">🗑️ Reset Data Lokal</button>` : ''}
      <button class="btn btn-outline" data-act="close-modal">Tutup</button>
    </div>
  `);
}

function loadSampleData() {
  const now = new Date();
  const ago = n => new Date(now.getFullYear(), now.getMonth(), now.getDate() - n);
  state.wallets = [
    { id: 'wallet_cash', name: 'Tunai', kind: 'cash', initialBalance: 350000, colorHex: '#0F9D8A', iconId: 'cash', createdAt: ago(30), addedByUid: '', addedByName: 'Suami', addedByRole: 'Suami' },
    { id: 'wallet_bank', name: 'BCA Keluarga', kind: 'bank', initialBalance: 1200000, colorHex: '#2563EB', iconId: 'bank', createdAt: ago(30), addedByUid: '', addedByName: 'Suami', addedByRole: 'Suami' },
    { id: 'wallet_ewallet', name: 'GoPay / QRIS', kind: 'ewallet', initialBalance: 250000, colorHex: '#7C3AED', iconId: 'ewallet', createdAt: ago(30), addedByUid: '', addedByName: 'Istri', addedByRole: 'Istri' },
  ];
  state.customCategories = [
    { id: 'cat_kopi', label: 'Ngopi & Jajan', type: 'expense', iconId: 'coffee', colorHex: '#EA580C', createdAt: ago(10), addedByUid: '', addedByName: 'Istri', addedByRole: 'Istri' },
  ];
  state.budgets = [
    { id: 'bdg_belanja', categoryId: 'belanja', monthlyLimit: 300000, createdAt: ago(15), addedByUid: '', addedByName: 'Suami', addedByRole: 'Suami' },
    { id: 'bdg_tagihan', categoryId: 'tagihan', monthlyLimit: 500000, createdAt: ago(15), addedByUid: '', addedByName: 'Suami', addedByRole: 'Suami' },
  ];
  state.recurring = [
    { id: nextId('rec'), title: 'Listrik PLN & WiFi Rumah', type: 'expense', amount: 450000, categoryId: 'tagihan', walletId: 'wallet_bank', dayOfMonth: 5, note: 'Tagihan bulanan', lastPaidMonth: '', createdAt: ago(20), addedByUid: '', addedByName: 'Suami', addedByRole: 'Suami' },
    { id: nextId('rec'), title: 'Uang Belanja Mingguan', type: 'expense', amount: 500000, categoryId: 'belanja', walletId: 'wallet_ewallet', dayOfMonth: 1, note: 'Kebutuhan dapur', lastPaidMonth: '', createdAt: ago(20), addedByUid: '', addedByName: 'Istri', addedByRole: 'Istri' },
  ];
  state.transactions = [
    { id: nextId('tx'), type: 'income', amount: 5500000, categoryId: 'gaji', date: ago(3), note: 'Gaji bulanan', merchant: '', walletId: 'wallet_bank', toWalletId: '', addedByUid: '', addedByName: 'Suami', addedByRole: 'Suami', createdAt: ago(3) },
    { id: nextId('tx'), type: 'transfer', amount: 500000, categoryId: 'transfer', date: ago(2), note: 'BCA Keluarga → GoPay / QRIS', merchant: '', walletId: 'wallet_bank', toWalletId: 'wallet_ewallet', addedByUid: '', addedByName: 'Suami', addedByRole: 'Suami', createdAt: ago(2) },
    { id: nextId('tx'), type: 'expense', amount: 48000, categoryId: 'belanja', date: now, note: 'INDOMARET SUDIRMAN (Baca Nota)', merchant: 'INDOMARET SUDIRMAN', walletId: 'wallet_ewallet', toWalletId: '', addedByUid: '', addedByName: 'Istri', addedByRole: 'Istri', createdAt: now },
    { id: nextId('tx'), type: 'expense', amount: 30000, categoryId: 'transport', date: now, note: 'Bensin motor', merchant: '', walletId: 'wallet_cash', toWalletId: '', addedByUid: '', addedByName: 'Suami', addedByRole: 'Suami', createdAt: now },
    { id: nextId('tx'), type: 'expense', amount: 215000, categoryId: 'belanja', date: ago(1), note: 'Belanja dapur & sayur', merchant: '', walletId: 'wallet_cash', toWalletId: '', addedByUid: '', addedByName: 'Istri', addedByRole: 'Istri', createdAt: ago(1) },
    { id: nextId('tx'), type: 'expense', amount: 150000, categoryId: 'tagihan', date: ago(2), note: 'Paket data & listrik', merchant: '', walletId: 'wallet_bank', toWalletId: '', addedByUid: '', addedByName: 'Suami', addedByRole: 'Suami', createdAt: ago(2) },
    { id: nextId('tx'), type: 'income', amount: 650000, categoryId: 'usaha', date: ago(1), note: 'Pesanan kue & freelance', merchant: '', walletId: 'wallet_bank', toWalletId: '', addedByUid: '', addedByName: 'Istri', addedByRole: 'Istri', createdAt: ago(1) },
  ];
  state.debts = [
    { id: nextId('debt'), personName: 'Raka', type: 'owe', totalAmount: 500000, paidAmount: 200000, dueDate: new Date(now.getTime()+10*86400000).toISOString(), note: 'Patungan tiket perjalanan', payments: [], addedByUid: '', addedByName: 'Suami', addedByRole: 'Suami', createdAt: ago(5) },
    { id: nextId('debt'), personName: 'Dina', type: 'owedToMe', totalAmount: 300000, paidAmount: 0, dueDate: new Date(now.getTime()+7*86400000).toISOString(), note: 'Talangan makan bareng', payments: [], addedByUid: '', addedByName: 'Istri', addedByRole: 'Istri', createdAt: ago(2) },
  ];
  state.savingsGoals = [
    { id: nextId('goal'), name: 'Dana Darurat Keluarga', targetAmount: 10000000, savedAmount: 3500000, iconId: 'darurat', targetDate: new Date(now.getTime()+180*86400000).toISOString(), note: 'Target 3x pengeluaran bulanan', entries: [], addedByUid: '', addedByName: 'Suami', addedByRole: 'Suami', createdAt: ago(14) },
    { id: nextId('goal'), name: 'Liburan Keluarga', targetAmount: 8000000, savedAmount: 2250000, iconId: 'liburan', targetDate: new Date(now.getTime()+120*86400000).toISOString(), note: 'Nabung rutin tiap gajian', entries: [], addedByUid: '', addedByName: 'Istri', addedByRole: 'Istri', createdAt: ago(7) },
  ];
  sortAll(); saveLocal(); render();
}

// --- Transaction Modal (Expense / Income / Transfer + Wallets + Custom Cats) ---
let txDraft = null;
function openTxSheet(id, prefill = null) {
  const ex = id ? state.transactions.find(t => t.id === id) : null;
  const ws = activeWallets();
  txDraft = {
    id: ex?.id || null,
    type: ex?.type || prefill?.type || 'expense',
    amount: ex?.amount || prefill?.amount || 0,
    categoryId: ex?.categoryId || prefill?.categoryId || 'makan',
    walletId: ex?.walletId || (prefill?.walletId && ws.some(w => w.id === prefill.walletId) ? prefill.walletId : ws[0].id),
    toWalletId: ex?.toWalletId || (ws[1]?.id || ws[0].id),
    date: ex?.date || prefill?.date || new Date(),
    note: ex?.note || prefill?.note || (prefill?.merchant ? `${prefill.merchant} (Baca Nota)` : ''),
    merchant: ex?.merchant || prefill?.merchant || '',
  };
  renderTxModal();
}

function renderTxModal() {
  const ws = activeWallets();
  const isTrf = txDraft.type === 'transfer';
  const cats = allCats(txDraft.type);
  if (!isTrf && !cats.some(c => c.id === txDraft.categoryId)) txDraft.categoryId = cats[0].id;
  openModal(`
    <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:14px;">
      <h3 style="margin:0;font-size:18px;font-weight:900;">${txDraft.id ? 'Ubah Transaksi' : 'Catat Transaksi Harian'}</h3>
      ${!txDraft.id ? `<button class="btn btn-tonal" style="padding:7px 12px;font-size:12.5px;" data-act="open-receipt">🧾 Baca Nota</button>` : ''}
    </div>
    <div style="display:grid;grid-template-columns:repeat(3,1fr);gap:8px;margin-bottom:14px;">
      <button class="btn" style="padding:10px;background:${txDraft.type==='expense'?'var(--red-soft)':'var(--soft)'};color:${txDraft.type==='expense'?'var(--red)':'var(--muted)'};border:1.5px solid ${txDraft.type==='expense'?'var(--red)':'transparent'};" data-act="tx-type" data-val="expense">Keluar</button>
      <button class="btn" style="padding:10px;background:${txDraft.type==='income'?'var(--green-soft)':'var(--soft)'};color:${txDraft.type==='income'?'var(--green)':'var(--muted)'};border:1.5px solid ${txDraft.type==='income'?'var(--green)':'transparent'};" data-act="tx-type" data-val="income">Masuk</button>
      <button class="btn" style="padding:10px;background:${isTrf?'#E0F2FE':'var(--soft)'};color:${isTrf?'var(--blue)':'var(--muted)'};border:1.5px solid ${isTrf?'var(--blue)':'transparent'};" data-act="tx-type" data-val="transfer">Transfer</button>
    </div>
    <div class="rp-wrap">
      <span>Rp</span>
      <input id="tx-amt-input" inputmode="numeric" placeholder="0" value="${txDraft.amount > 0 ? fmtDots(txDraft.amount) : ''}" />
    </div>
    <div class="chip-row" style="margin-top:10px;">
      ${[10000,25000,50000,100000,250000].map(v => `<button class="chip" style="padding:6px 11px;" data-act="tx-qamt" data-val="${v}">${fmtCompact(v)}</button>`).join('')}
    </div>
    <label class="field-label">${isTrf ? 'Dari Dompet' : 'Sumber Dompet'}</label>
    <div class="chip-row" style="margin-top:0;">
      ${ws.map(w => {
        const sel = w.id === txDraft.walletId;
        return `<button class="chip" style="background:${sel ? safeHex(w.colorHex) : 'var(--soft)'};color:${sel ? '#fff' : 'var(--text)'};border-color:${sel ? safeHex(w.colorHex) : 'var(--border)'};" data-act="tx-wallet" data-id="${esc(w.id)}">${emojiForWalletKind(w.kind)} ${esc(w.name)}</button>`;
      }).join('')}
    </div>
    ${isTrf ? `
      <label class="field-label">Ke Dompet Tujuan</label>
      <div class="chip-row" style="margin-top:0;">
        ${ws.map(w => {
          const sel = w.id === txDraft.toWalletId;
          return `<button class="chip" style="background:${sel ? safeHex(w.colorHex) : 'var(--soft)'};color:${sel ? '#fff' : 'var(--text)'};border-color:${sel ? safeHex(w.colorHex) : 'var(--border)'};" data-act="tx-towallet" data-id="${esc(w.id)}">${emojiForWalletKind(w.kind)} ${esc(w.name)}</button>`;
        }).join('')}
      </div>
    ` : `
      <div style="display:flex;justify-content:space-between;align-items:center;margin-top:12px;">
        <label class="field-label" style="margin:0;">Kategori</label>
        <button class="link-btn" data-act="open-categories">+ Kustom</button>
      </div>
      <div class="chip-row" style="margin-top:6px;">
        ${cats.map(c => {
          const sel = c.id === txDraft.categoryId;
          return `<button class="chip" style="background:${sel ? safeHex(c.color) : 'var(--soft)'};color:${sel ? '#fff' : 'var(--text)'};border-color:${sel ? safeHex(c.color) : 'var(--border)'};" data-act="tx-cat" data-id="${esc(c.id)}">${c.emoji} ${esc(c.label)}</button>`;
        }).join('')}
      </div>
    `}
    <label class="field-label">Tanggal</label>
    <input id="tx-date-input" class="input" type="date" value="${dateInputValue(txDraft.date)}" />
    <label class="field-label">Catatan / Nama Toko (opsional)</label>
    <input id="tx-note-input" class="input" placeholder="Contoh: Indomaret, Nasi goreng..." value="${esc(txDraft.note)}" />
    <div id="tx-err" class="err-banner" style="display:none;"></div>
    <button class="btn ${isTrf ? 'btn-blue' : txDraft.type==='expense' ? 'btn-red' : 'btn-green'}" style="width:100%;margin-top:16px;padding:15px;" data-act="submit-tx">
      ${txDraft.id ? 'Simpan Perubahan' : isTrf ? `Catat Transfer (${esc(state.familyRole)})` : `Simpan Transaksi (${esc(state.familyRole)})`}
    </button>
  `);
  bindRpInput('tx-amt-input', v => { txDraft.amount = v; });
  document.getElementById('tx-date-input')?.addEventListener('change', e => { if (e.target.value) txDraft.date = new Date(e.target.value + 'T12:00:00'); });
  document.getElementById('tx-note-input')?.addEventListener('input', e => { txDraft.note = e.target.value; });
}

// --- Wallet Modal ---
let walletDraft = null;
function openWalletSheet(id = null) {
  const ex = id ? activeWallets().find(w => w.id === id) : null;
  walletDraft = {
    id: ex?.id || null, name: ex?.name || '', kind: ex?.kind || 'bank',
    initialBalance: ex?.initialBalance || 0, colorHex: ex?.colorHex || COLOR_PALETTE[0],
  };
  renderWalletModal();
}
function renderWalletModal() {
  openModal(`
    <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:12px;">
      <h3 style="margin:0;font-size:18px;font-weight:900;">${walletDraft.id ? 'Ubah Dompet' : 'Tambah Dompet / Rekening'}</h3>
      ${walletDraft.id && activeWallets().length > 1 ? `<button class="icon-btn" style="color:var(--red);" data-act="del-wallet" data-id="${esc(walletDraft.id)}">🗑️</button>` : ''}
    </div>
    <label class="field-label" style="margin-top:0;">Nama Dompet / Rekening</label>
    <input id="w-name" class="input" placeholder="Contoh: BCA, Mandiri, GoPay, Dana" value="${esc(walletDraft.name)}" />
    <label class="field-label">Jenis Sumber Dana</label>
    <div class="chip-row" style="margin-top:0;">
      ${WALLET_KINDS.map(k => `<button class="chip ${walletDraft.kind===k.id?'teal':''}" data-act="w-kind" data-val="${k.id}">${k.emoji} ${k.label}</button>`).join('')}
    </div>
    <label class="field-label">Saldo Awal (opsional)</label>
    <div class="rp-wrap"><span>Rp</span><input id="w-init" inputmode="numeric" placeholder="0" value="${walletDraft.initialBalance > 0 ? fmtDots(walletDraft.initialBalance) : ''}" /></div>
    <label class="field-label">Warna Kartu</label>
    <div class="chip-row" style="margin-top:0;">
      ${COLOR_PALETTE.map(c => `<button class="color-dot ${walletDraft.colorHex===c?'sel':''}" style="background:${c};" data-act="w-col" data-val="${c}"></button>`).join('')}
    </div>
    <button class="btn btn-primary" style="width:100%;margin-top:16px;padding:15px;" data-act="submit-wallet">Simpan Dompet</button>
  `);
  document.getElementById('w-name')?.addEventListener('input', e => { walletDraft.name = e.target.value; });
  bindRpInput('w-init', v => { walletDraft.initialBalance = v; });
}

// --- Budgets Modal ---
let budgetDraftCat = 'makan';
function openBudgetsSheet() {
  const cats = allCats('expense');
  if (!cats.some(c => c.id === budgetDraftCat)) budgetDraftCat = cats[0].id;
  const statuses = budgetStatuses(state.anchorDate);
  openModal(`
    <h3 style="margin:0 0 4px;font-size:18px;font-weight:900;">Anggaran Bulanan</h3>
    <div style="font-size:12.5px;color:var(--muted);margin-bottom:12px;">Batas maksimal per kategori · ${esc(monthYear(state.anchorDate))}</div>
    <div class="chip-row" style="margin-top:0;">
      ${cats.map(c => `<button class="chip" style="background:${budgetDraftCat===c.id?safeHex(c.color):'var(--soft)'};color:${budgetDraftCat===c.id?'#fff':'var(--text)'};" data-act="bdg-cat" data-id="${esc(c.id)}">${c.emoji} ${esc(c.label)}</button>`).join('')}
    </div>
    <div style="display:flex;gap:8px;margin-top:12px;">
      <div class="rp-wrap" style="flex:1;"><span>Rp</span><input id="bdg-limit" inputmode="numeric" placeholder="1.500.000" style="font-size:18px;padding:11px 0;" /></div>
      <button class="btn btn-primary" data-act="submit-budget">Simpan</button>
    </div>
    <div style="display:flex;flex-direction:column;gap:10px;margin-top:16px;">
      ${statuses.length === 0 ? `<div style="text-align:center;color:var(--muted);font-size:13px;padding:12px 0;">Belum ada anggaran aktif.</div>` : statuses.map(st => {
        const col = st.over ? 'var(--red)' : st.warn ? 'var(--amber)' : 'var(--primary)';
        return `
          <div style="background:var(--soft);border:1px solid var(--border);border-radius:16px;padding:12px;">
            <div style="display:flex;align-items:center;justify-content:space-between;gap:8px;">
              <strong style="font-size:13.5px;">${st.cat.emoji} ${esc(st.cat.label)}</strong>
              <div style="display:flex;align-items:center;gap:6px;">
                <strong style="color:${col};">${Math.round(st.ratio*100)}%</strong>
                <button class="icon-btn" style="width:28px;height:28px;font-size:14px;" data-act="del-budget" data-id="${esc(st.budget.id)}">🗑️</button>
              </div>
            </div>
            <div class="progress-track" style="height:7px;margin:6px 0;"><div class="progress-fill" style="width:${Math.min(100,Math.round(st.ratio*100))}%;background:${col};"></div></div>
            <div style="font-size:11.5px;color:var(--muted);font-weight:700;">Terpakai ${fmtRp(st.spent)} / ${fmtRp(st.budget.monthlyLimit)}</div>
          </div>
        `;
      }).join('')}
    </div>
  `);
  bindRpInput('bdg-limit', () => {});
}

// --- Recurring Bills Modal ---
let recFormOpen = false;
let recType = 'expense';
function openRecurringSheet() {
  const now = new Date();
  const mk = monthKey(now);
  const cats = allCats(recType);
  openModal(`
    <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:12px;">
      <div>
        <h3 style="margin:0;font-size:18px;font-weight:900;">Tagihan & Transaksi Rutin</h3>
        <div style="font-size:12px;color:var(--muted);">Listrik, WiFi, cicilan, atau gaji dalam 1 klik</div>
      </div>
      <button class="btn btn-tonal" style="padding:7px 12px;font-size:12.5px;" data-act="rec-toggle-form">${recFormOpen ? 'Tutup' : '+ Baru'}</button>
    </div>
    ${recFormOpen ? `
      <div style="background:var(--soft);border:1px solid var(--border);border-radius:18px;padding:13px;margin-bottom:14px;">
        <div style="display:grid;grid-template-columns:1fr 1fr;gap:8px;margin-bottom:10px;">
          <button class="chip ${recType==='expense'?'dark':''}" data-act="rec-type" data-val="expense">Tagihan / Keluar</button>
          <button class="chip ${recType==='income'?'dark':''}" data-act="rec-type" data-val="income">Pemasukan Rutin</button>
        </div>
        <input id="rec-title" class="input" placeholder="Nama (mis. Listrik PLN, WiFi, Gaji)" style="margin-bottom:8px;" />
        <div style="display:grid;grid-template-columns:2fr 1fr;gap:8px;margin-bottom:8px;">
          <input id="rec-amt" class="input" inputmode="numeric" placeholder="Nominal (Rp)" />
          <input id="rec-day" class="input" type="number" min="1" max="31" value="5" placeholder="Tgl" />
        </div>
        <select id="rec-cat" class="input" style="margin-bottom:10px;">
          ${cats.map(c => `<option value="${esc(c.id)}">${c.emoji} ${esc(c.label)}</option>`).join('')}
        </select>
        <button class="btn btn-primary" style="width:100%;" data-act="submit-rec">Simpan Jadwal Rutin</button>
      </div>
    ` : ''}
    <div style="display:flex;flex-direction:column;gap:9px;">
      ${state.recurring.length === 0 ? `<div style="text-align:center;color:var(--muted);padding:18px 0;">Belum ada jadwal tagihan / rutin.</div>` : state.recurring.map(r => {
        const paid = r.lastPaidMonth === mk;
        const cat = findCat(r.categoryId, r.type);
        return `
          <div style="display:flex;align-items:center;gap:10px;padding:12px;border-radius:16px;background:${paid ? 'var(--green-soft)' : 'var(--soft)'};border:1px solid var(--border);">
            <div class="cat-ico" style="width:38px;height:38px;font-size:18px;background:${safeHex(cat.color)}20;">${cat.emoji}</div>
            <div style="flex:1;min-width:0;">
              <div style="font-weight:800;font-size:13.5px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;">${esc(r.title)}</div>
              <div style="font-size:11.5px;color:var(--muted);font-weight:700;">Tiap tgl ${r.dayOfMonth} · ${fmtRp(r.amount)}</div>
            </div>
            ${paid ? `<span style="font-size:11px;font-weight:800;color:var(--green);">✓ Dicatat</span>` : `<button class="btn btn-primary" style="padding:7px 11px;font-size:12px;" data-act="pay-rec" data-id="${esc(r.id)}">Catat</button>`}
            <button class="icon-btn" style="width:28px;height:28px;font-size:14px;" data-act="del-rec" data-id="${esc(r.id)}">🗑️</button>
          </div>
        `;
      }).join('')}
    </div>
  `);
  bindRpInput('rec-amt', () => {});
}

// --- Custom Categories Modal ---
let catDraft = { type: 'expense', iconId: 'coffee', colorHex: COLOR_PALETTE[4] };
function openCustomCategoriesSheet() {
  const customs = state.customCategories.filter(c => c.type === catDraft.type);
  openModal(`
    <h3 style="margin:0 0 4px;font-size:18px;font-weight:900;">Kategori Kustom</h3>
    <div style="font-size:12.5px;color:var(--muted);margin-bottom:12px;">Buat kategori khusus keluarga (mis. Susu Anak, Skincare, Dividen)</div>
    <div style="display:grid;grid-template-columns:1fr 1fr;gap:8px;margin-bottom:10px;">
      <button class="chip ${catDraft.type==='expense'?'dark':''}" data-act="cc-type" data-val="expense">Pengeluaran</button>
      <button class="chip ${catDraft.type==='income'?'dark':''}" data-act="cc-type" data-val="income">Pemasukan</button>
    </div>
    <input id="cc-label" class="input" placeholder="Nama kategori baru..." />
    <label class="field-label">Pilih Ikon</label>
    <div class="chip-row" style="margin-top:0;">
      ${CUSTOM_ICONS.map(ic => `<button class="chip" style="padding:6px 10px;font-size:16px;background:${catDraft.iconId===ic.id?catDraft.colorHex:'var(--soft)'};" data-act="cc-ico" data-val="${ic.id}">${ic.emoji}</button>`).join('')}
    </div>
    <label class="field-label">Pilih Warna</label>
    <div class="chip-row" style="margin-top:0;">
      ${COLOR_PALETTE.map(c => `<button class="color-dot ${catDraft.colorHex===c?'sel':''}" style="background:${c};" data-act="cc-col" data-val="${c}"></button>`).join('')}
    </div>
    <button class="btn btn-primary" style="width:100%;margin-top:14px;" data-act="submit-cc">+ Tambah Kategori</button>
    <div class="chip-row" style="margin-top:14px;">
      ${customs.length === 0 ? `<div style="font-size:12.5px;color:var(--muted);">Belum ada kategori kustom pada tipe ini.</div>` : customs.map(c => `
        <span class="chip" style="display:inline-flex;align-items:center;gap:6px;background:${safeHex(c.colorHex)}18;color:var(--text);">
          ${emojiForCustomIcon(c.iconId)} ${esc(c.label)}
          <button style="border:0;background:transparent;cursor:pointer;font-weight:900;color:var(--muted);padding:0 2px;" data-act="del-cc" data-id="${esc(c.id)}">×</button>
        </span>
      `).join('')}
    </div>
  `);
}

// --- Export Report Modal (Download CSV, Print/PDF, Copy WhatsApp Summary) ---
function openExportSheet() {
  const items = state.tab === 0 ? filteredHomeTx() : periodTx();
  const label = periodLabelText();
  const summary = buildReadableSummary(items, label);
  openModal(`
    <h3 style="margin:0 0 4px;font-size:18px;font-weight:900;">Ekspor Laporan Keuangan</h3>
    <div style="font-size:12.5px;color:var(--muted);margin-bottom:12px;">Periode: ${esc(label)} (${items.length} transaksi)</div>
    <pre style="white-space:pre-wrap;font-family:ui-monospace,monospace;font-size:12px;line-height:1.45;background:var(--soft);border:1px solid var(--border);border-radius:16px;padding:12px;max-height:220px;overflow:auto;">${esc(summary)}</pre>
    <div style="display:flex;flex-direction:column;gap:9px;margin-top:12px;">
      <button class="btn btn-primary" data-act="dl-csv">📥 Unduh File CSV (Excel / Sheets)</button>
      <button class="btn btn-tonal" data-act="print-pdf">🖨️ Cetak / Simpan sebagai PDF</button>
      <button class="btn btn-outline" data-act="copy-summary">📋 Salin Ringkasan (WhatsApp)</button>
    </div>
  `);
}

// --- Baca Nota Modal ---
const SAMPLE_RECEIPT = `INDOMARET SUDIRMAN\nJL. JEND SUDIRMAN NO 12\n27/12/2026 14:22\nSUSU UHT 1L         19.500\nROTI TAWAR          16.000\nKOPI BOTOL          12.500\n--------------------------\nTOTAL BELANJA       48.000\nQRIS                48.000`;
let parsedReceipt = null;
function openReceiptSheet() {
  parsedReceipt = null;
  openModal(`
    <div style="display:flex;align-items:center;gap:12px;margin-bottom:14px;">
      <div class="cat-ico" style="width:40px;height:40px;background:var(--mint-soft);">🧾</div>
      <div>
        <h3 style="margin:0;font-size:18px;font-weight:900;">Baca Nota Otomatis</h3>
        <div style="font-size:12px;color:var(--muted);">Tempel teks struk digital / QRIS / e-wallet</div>
      </div>
    </div>
    <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:6px;">
      <span style="font-size:12.5px;font-weight:800;color:var(--muted);">Teks Nota / Struk</span>
      <button class="link-btn" data-act="sample-receipt">Coba Struk Contoh</button>
    </div>
    <textarea id="receipt-raw" class="input" rows="5" placeholder="Tempel teks nota belanja, struk QRIS, BCA, GoPay..."></textarea>
    <div id="receipt-preview" style="margin-top:12px;"></div>
  `);
  document.getElementById('receipt-raw')?.addEventListener('input', updateReceiptPreview);
}
function updateReceiptPreview() {
  const txt = (document.getElementById('receipt-raw')?.value || '').trim();
  const box = document.getElementById('receipt-preview');
  if (!txt) { box.innerHTML = ''; parsedReceipt = null; return; }
  parsedReceipt = parseReceiptText(txt);
  const cat = findCat(parsedReceipt.categoryId, 'expense');
  box.innerHTML = `
    <div class="ok-banner" style="padding:14px;">
      <div style="font-size:12px;font-weight:900;margin-bottom:8px;">Hasil Pembacaan Nota</div>
      <div style="display:flex;justify-content:space-between;margin-bottom:4px;"><span>Total</span><strong>${parsedReceipt.amount ? fmtRp(parsedReceipt.amount) : 'Belum terdeteksi'}</strong></div>
      <div style="display:flex;justify-content:space-between;margin-bottom:4px;"><span>Toko</span><strong>${esc(parsedReceipt.merchant || '-')}</strong></div>
      <div style="display:flex;justify-content:space-between;margin-bottom:4px;"><span>Kategori</span><strong>${cat.emoji} ${esc(cat.label)}</strong></div>
      ${parsedReceipt.date ? `<div style="display:flex;justify-content:space-between;"><span>Tanggal</span><strong>${shortDate(parsedReceipt.date)}</strong></div>` : ''}
    </div>
    <button class="btn btn-primary" style="width:100%;margin-top:12px;padding:14px;" data-act="apply-receipt">✅ Gunakan Hasil Nota</button>
  `;
}

// --- Smart Bank & E-Wallet Notification Reader Modal ---
let parsedBankNotif = null;
function openBankNotifSheet(prefillText = '') {
  parsedBankNotif = null;
  openModal(`
    <div style="display:flex;align-items:center;gap:12px;margin-bottom:14px;">
      <div class="cat-ico" style="width:40px;height:40px;background:#E0F2FE;color:#0284C7;">🔔</div>
      <div>
        <h3 style="margin:0;font-size:18px;font-weight:900;">Baca Notif Bank & E-Wallet</h3>
        <div style="font-size:12px;color:var(--muted);">BCA, Livin', BRImo, SeaBank, GoPay, OVO, DANA, ShopeePay</div>
      </div>
    </div>
    <label class="field-label" style="margin-top:0;">Coba Contoh Notif Bank Instan</label>
    <div class="chip-row" style="margin-top:4px;margin-bottom:10px;">
      ${BANK_NOTIF_SAMPLES.map((s, idx) => `<button class="chip" style="padding:6px 11px;" data-act="sample-bank-notif" data-val="${idx}">${esc(s.label)}</button>`).join('')}
    </div>
    <textarea id="bank-notif-raw" class="input" rows="3" placeholder="Tempel teks notifikasi bank / e-wallet (OTP & promo otomatis diabaikan)...">${esc(prefillText)}</textarea>
    <div id="bank-notif-preview" style="margin-top:12px;"></div>
    <div class="card" style="margin-top:14px;background:var(--soft);padding:12px;">
      <div style="font-size:12px;font-weight:900;margin-bottom:4px;">📱 Auto-Baca Otomatis di HP</div>
      <div style="font-size:11.5px;color:var(--muted);line-height:1.45;">
        • <b>Android (APK):</b> Otomatis menangkap notifikasi bank langsung di latar belakang (hanya bank yang diizinkan, OTP diabaikan).<br/>
        • <b>iPhone (Apple Shortcuts):</b> Buat Automation Email/SMS Bank → <i>Open URLs</i> ke link Web ini dengan parameter <code>?notif=</code>:
      </div>
      <button class="btn btn-outline" style="width:100%;margin-top:8px;padding:8px 10px;font-size:12px;" data-act="copy-web-shortcut">📋 Salin Link Shortcuts iPhone (?notif=)</button>
    </div>
  `);
  document.getElementById('bank-notif-raw')?.addEventListener('input', updateBankNotifPreview);
  if (prefillText) updateBankNotifPreview();
}

function updateBankNotifPreview() {
  const txt = (document.getElementById('bank-notif-raw')?.value || '').trim();
  const box = document.getElementById('bank-notif-preview');
  if (!box) return;
  if (!txt) { box.innerHTML = ''; parsedBankNotif = null; return; }
  parsedBankNotif = parseBankNotif(txt);
  if (!parsedBankNotif) {
    box.innerHTML = `<div class="err-banner" style="margin:0;">Tidak terdeteksi sebagai transaksi (mungkin kode OTP, promo, atau tidak ada nominal Rp).</div>`;
    return;
  }
  const isInc = parsedBankNotif.type === 'income';
  const cat = findCat(parsedBankNotif.categoryId, parsedBankNotif.type);
  box.innerHTML = `
    <div class="ok-banner" style="padding:14px;background:${isInc ? 'var(--green-soft)' : '#FFF1F2'};border-color:${isInc ? '#A7F3D0' : '#FECDD3'};color:var(--text);">
      <div style="display:flex;justify-content:space-between;align-items:center;gap:8px;margin-bottom:8px;">
        <span style="font-size:11.5px;font-weight:900;color:${isInc ? 'var(--green)' : 'var(--red)'};">${esc(parsedBankNotif.sourceName)} · ${isInc ? 'Uang Masuk' : 'Pengeluaran'}</span>
        <strong style="font-size:16px;color:${isInc ? 'var(--green)' : 'var(--red)'};">${isInc ? '+' : '-'}${fmtRp(parsedBankNotif.amount)}</strong>
      </div>
      <div style="display:flex;justify-content:space-between;font-size:12.5px;margin-bottom:4px;"><span style="color:var(--muted);">Dompet Cocok</span><strong>${esc(walletName(parsedBankNotif.walletId))}</strong></div>
      <div style="display:flex;justify-content:space-between;font-size:12.5px;margin-bottom:4px;"><span style="color:var(--muted);">Kategori</span><strong>${cat.emoji} ${esc(cat.label)}</strong></div>
      ${parsedBankNotif.merchant ? `<div style="display:flex;justify-content:space-between;font-size:12.5px;margin-bottom:4px;"><span style="color:var(--muted);">Merchant / Pihak</span><strong>${esc(parsedBankNotif.merchant)}</strong></div>` : ''}
      <div style="font-size:11.5px;color:var(--muted);margin-top:4px;">Catatan: ${esc(parsedBankNotif.note)}</div>
    </div>
    <div style="display:grid;grid-template-columns:1fr 1fr;gap:8px;margin-top:10px;">
      <button class="btn btn-primary" style="padding:13px;" data-act="save-bank-notif">✅ Simpan Langsung</button>
      <button class="btn btn-outline" style="padding:13px;" data-act="edit-bank-notif">✏️ Ubah Dulu</button>
    </div>
  `;
}

// --- Debt & Savings Modals ---
let debtDraft = null;
function openDebtSheet(id = null) {
  const ex = id ? state.debts.find(d => d.id === id) : null;
  debtDraft = { id: ex?.id || null, personName: ex?.personName || '', type: ex?.type || 'owe', totalAmount: ex?.totalAmount || 0, dueDate: ex?.dueDate ? dateInputValue(new Date(ex.dueDate)) : '', note: ex?.note || '' };
  openModal(`
    <h3 style="margin:0 0 14px;font-size:18px;font-weight:900;">${debtDraft.id ? 'Ubah Catatan Hutang' : 'Catat Hutang / Piutang'}</h3>
    <select id="d-type" class="input">
      <option value="owe" ${debtDraft.type==='owe'?'selected':''}>Hutang Saya (Harus dibayar)</option>
      <option value="owedToMe" ${debtDraft.type==='owedToMe'?'selected':''}>Piutang (Akan diterima)</option>
    </select>
    <label class="field-label">Nama Orang / Pihak</label>
    <input id="d-name" class="input" placeholder="Contoh: Budi, Toko Sebelah" value="${esc(debtDraft.personName)}" />
    <label class="field-label">Total Nominal</label>
    <div class="rp-wrap"><span>Rp</span><input id="d-amt" inputmode="numeric" placeholder="0" value="${debtDraft.totalAmount > 0 ? fmtDots(debtDraft.totalAmount) : ''}" /></div>
    <label class="field-label">Jatuh Tempo (opsional)</label>
    <input id="d-due" class="input" type="date" value="${esc(debtDraft.dueDate)}" />
    <label class="field-label">Catatan (opsional)</label>
    <input id="d-note" class="input" placeholder="Contoh: Patungan acara" value="${esc(debtDraft.note)}" />
    <button class="btn btn-primary" style="width:100%;margin-top:16px;padding:15px;" data-act="submit-debt">Simpan Catatan</button>
  `);
  bindRpInput('d-amt', () => {});
}

function openDebtPaySheet(id) {
  const d = state.debts.find(x => x.id === id);
  if (!d) return;
  const rem = Math.max(0, d.totalAmount - d.paidAmount);
  const isOwe = d.type === 'owe';
  openModal(`
    <h3 style="margin:0 0 6px;font-size:18px;font-weight:900;">${isOwe ? 'Bayar Hutang ke' : 'Terima Piutang dari'} ${esc(d.personName)}</h3>
    <div style="font-size:13px;color:var(--muted);font-weight:600;margin-bottom:14px;">Sisa tagihan: ${fmtRp(rem)}</div>
    <div class="rp-wrap"><span>Rp</span><input id="dp-amt" inputmode="numeric" value="${fmtDots(rem)}" /></div>
    <label class="field-label">Catatan pembayaran (opsional)</label>
    <input id="dp-note" class="input" placeholder="Contoh: Transfer BCA, cicilan ke-2" />
    <label style="display:flex;align-items:center;gap:8px;margin-top:12px;font-size:13.5px;font-weight:600;">
      <input id="dp-sync" type="checkbox" checked /> ${isOwe ? 'Catat otomatis sebagai Pengeluaran harian' : 'Catat otomatis sebagai Pemasukan harian'}
    </label>
    <button class="btn btn-primary" style="width:100%;margin-top:16px;padding:15px;" data-act="submit-debt-pay" data-id="${esc(d.id)}">Konfirmasi Pembayaran</button>
  `);
  bindRpInput('dp-amt', () => {});
}

let goalDraft = null;
function openGoalSheet(id = null) {
  const ex = id ? state.savingsGoals.find(g => g.id === id) : null;
  goalDraft = { id: ex?.id || null, name: ex?.name || '', targetAmount: ex?.targetAmount || 0, iconId: ex?.iconId || 'darurat', targetDate: ex?.targetDate ? dateInputValue(new Date(ex.targetDate)) : '', note: ex?.note || '' };
  renderGoalModal();
}
function renderGoalModal() {
  openModal(`
    <h3 style="margin:0 0 14px;font-size:18px;font-weight:900;">${goalDraft.id ? 'Ubah Target Tabungan' : 'Target Tabungan Baru'}</h3>
    <label class="field-label" style="margin-top:0;">Nama Tabungan</label>
    <input id="g-name" class="input" placeholder="Contoh: Dana Darurat, Liburan" value="${esc(goalDraft.name)}" />
    <label class="field-label">Target Nominal</label>
    <div class="rp-wrap"><span>Rp</span><input id="g-target" inputmode="numeric" placeholder="0" value="${goalDraft.targetAmount > 0 ? fmtDots(goalDraft.targetAmount) : ''}" /></div>
    ${!goalDraft.id ? `<label class="field-label">Saldo Awal (opsional)</label><div class="rp-wrap"><span>Rp</span><input id="g-init" inputmode="numeric" placeholder="0" /></div>` : ''}
    <label class="field-label">Pilih Ikon</label>
    <div class="chip-row" style="margin-top:0;">
      ${SAVINGS_ICONS.map(o => `<button class="chip" style="background:${o.id===goalDraft.iconId?o.color:'var(--soft)'};color:${o.id===goalDraft.iconId?'#fff':'var(--text)'};" data-act="g-ico" data-val="${o.id}">${o.emoji} ${esc(o.label)}</button>`).join('')}
    </div>
    <label class="field-label">Tanggal Target (opsional)</label>
    <input id="g-date" class="input" type="date" value="${esc(goalDraft.targetDate)}" />
    <label class="field-label">Catatan (opsional)</label>
    <input id="g-note" class="input" value="${esc(goalDraft.note)}" />
    <button class="btn btn-primary" style="width:100%;margin-top:16px;padding:15px;" data-act="submit-goal">Simpan Target Tabungan</button>
  `);
  bindRpInput('g-target', v => { goalDraft.targetAmount = v; });
  bindRpInput('g-init', () => {});
  document.getElementById('g-name')?.addEventListener('input', e => { goalDraft.name = e.target.value; });
}

function openGoalAdjustSheet(id, isDeposit) {
  const g = state.savingsGoals.find(x => x.id === id);
  if (!g) return;
  openModal(`
    <h3 style="margin:0 0 6px;font-size:18px;font-weight:900;">${isDeposit ? 'Setor ke' : 'Tarik dari'} ${esc(g.name)}</h3>
    <div style="font-size:13px;color:var(--muted);font-weight:600;margin-bottom:14px;">Terkumpul: ${fmtRp(g.savedAmount)} / ${fmtRp(g.targetAmount)}</div>
    <div class="rp-wrap"><span>Rp</span><input id="ga-amt" inputmode="numeric" placeholder="0" /></div>
    <label class="field-label">Catatan (opsional)</label>
    <input id="ga-note" class="input" placeholder="Contoh: Sisihan gajian" />
    <label style="display:flex;align-items:center;gap:8px;margin-top:12px;font-size:13.5px;font-weight:600;">
      <input id="ga-sync" type="checkbox" checked /> ${isDeposit ? 'Catat juga di Transaksi Harian (Setor Tabungan)' : 'Catat juga di Transaksi Harian (Tarik Tabungan)'}
    </label>
    <button class="btn ${isDeposit ? 'btn-primary' : 'btn-amber'}" style="width:100%;margin-top:16px;padding:15px;" data-act="submit-goal-adj" data-id="${esc(g.id)}" data-dep="${isDeposit ? '1' : '0'}">${isDeposit ? 'Setor Tabungan' : 'Tarik Tabungan'}</button>
  `);
  bindRpInput('ga-amt', () => {});
}

// --- Family Book Modal ---
function openFamilySheet() {
  const u = state.user;
  const active = activeBook();
  openModal(`
    <div style="display:flex;align-items:center;gap:12px;margin-bottom:14px;">
      <div class="cat-ico" style="width:40px;height:40px;background:var(--mint-soft);">👥</div>
      <div>
        <h3 style="margin:0;font-size:18px;font-weight:900;">Buku Keuangan Suami–Istri</h3>
        <div style="font-size:12px;color:var(--muted);">Sinkronisasi real-time lintas iPhone, Android & Web</div>
      </div>
    </div>
    <label class="field-label" style="margin-top:0;">Peran Pencatat di Perangkat Ini</label>
    <div class="seg-control" style="margin-top:4px;">
      ${['Suami','Istri','Pribadi'].map(r => `<button class="seg-btn ${state.familyRole===r?'active':''}" data-act="set-role" data-val="${r}">${r}</button>`).join('')}
    </div>
    ${!u ? `
      <div class="card" style="margin-top:16px;background:var(--soft);">
        <div style="font-weight:900;font-size:14.5px;">Aktifkan 1 Buku Bersama</div>
        <p style="font-size:12.5px;color:var(--muted);line-height:1.5;margin:6px 0 14px;">Masuk dengan Google di perangkat Suami & Istri, lalu undang email Gmail pasangan.</p>
        <button class="btn btn-primary" style="width:100%;" ${state.authLoading ? 'disabled' : ''} data-act="google-signin">${state.authLoading ? 'Menghubungkan...' : 'Masuk dengan Google'}</button>
      </div>
    ` : `
      <div class="ok-banner" style="margin-top:14px;display:flex;align-items:center;justify-content:space-between;gap:10px;">
        <div style="min-width:0;">
          <div style="font-weight:800;font-size:13.5px;color:var(--text);">${esc(u.displayName || 'Pengguna')}</div>
          <div style="font-size:11.5px;color:var(--muted);overflow:hidden;text-overflow:ellipsis;">${esc(u.email || '')}</div>
        </div>
        <button class="btn btn-outline" style="padding:6px 12px;font-size:12px;" data-act="google-signout">Keluar</button>
      </div>
      ${state.invitedBooks.length ? `
        <label class="field-label" style="color:var(--amber);">Undangan Masuk dari Pasangan</label>
        ${state.invitedBooks.map(b => `
          <div class="card" style="background:#FFFBEB;border-color:#FDE68A;display:flex;align-items:center;justify-content:space-between;margin-bottom:8px;">
            <strong>${esc(b.name)}</strong>
            <button class="btn btn-amber" style="padding:8px 14px;font-size:12.5px;" data-act="accept-invite" data-id="${esc(b.id)}">Gabung</button>
          </div>
        `).join('')}
      ` : ''}
      <label class="field-label">Pilih Buku Aktif</label>
      <div class="chip-row" style="margin-top:0;">
        <button class="chip ${!active ? 'teal' : ''}" data-act="select-book" data-id="">Lokal (Offline)</button>
        ${state.memberBooks.map(b => `<button class="chip ${active?.id===b.id?'teal':''}" data-act="select-book" data-id="${esc(b.id)}">${esc(b.name)} (${b.memberIds.length} org)</button>`).join('')}
      </div>
      ${active && active.ownerId === u.uid ? `
        <label class="field-label">Undang Pasangan ke Buku Ini</label>
        <div style="display:flex;gap:8px;">
          <input id="invite-email-input" class="input" type="email" placeholder="email.pasangan@gmail.com" />
          <button class="btn btn-primary" data-act="invite-spouse">Undang</button>
        </div>
        ${active.invitedEmails.length ? `<div style="font-size:11.5px;color:var(--muted);margin-top:6px;">Menunggu bergabung: ${esc(active.invitedEmails.join(', '))}</div>` : ''}
      ` : ''}
      <label class="field-label">Buat Buku Keluarga Baru</label>
      <div style="display:flex;gap:8px;">
        <input id="new-book-input" class="input" value="Keuangan Keluarga" placeholder="Nama buku keluarga" />
        <button class="btn btn-tonal" data-act="create-book">+ Buat</button>
      </div>
    `}
    ${state.syncError ? `<div class="err-banner">${esc(state.syncError)}</div>` : ''}
    ${state.feedback ? `<div class="ok-banner">${esc(state.feedback)}</div>` : ''}
  `);
}

function bindRpInput(id, onValue) {
  document.getElementById(id)?.addEventListener('input', e => {
    const v = parseRp(e.target.value);
    e.target.value = v > 0 ? fmtDots(v) : '';
    onValue(v);
  });
}

// ============================================================================
// Safe Delegated Event Handler (Zero Inline JS String Interpolation!)
// ============================================================================

document.getElementById('fab-btn').addEventListener('click', () => {
  try { navigator.vibrate?.(10); } catch (_) {}
  if (state.tab === 2) openDebtSheet(null);
  else if (state.tab === 3) openGoalSheet(null);
  else openTxSheet(null);
});

document.getElementById('modal-backdrop').addEventListener('click', (e) => {
  if (e.target.id === 'modal-backdrop') closeModal();
});

document.addEventListener('click', async (e) => {
  const target = e.target.closest('[data-act]');
  if (!target) return;
  const act = target.dataset.act;
  const id = target.dataset.id || '';
  const val = target.dataset.val || '';

  if (act === 'del-tx' || act === 'edit-wallet') e.stopPropagation();

  switch (act) {
    case 'tap-mascot': triggerMascotWiggle(target); break;
    case 'set-tab': state.tab = Number(target.dataset.idx); render(); window.scrollTo(0, 0); break;
    case 'set-period': state.period = val; state.anchorDate = new Date(); render(); break;
    case 'step-date': {
      const d = state.anchorDate, delta = Number(target.dataset.delta || 0);
      state.anchorDate = state.period === 'daily'
        ? new Date(d.getFullYear(), d.getMonth(), d.getDate() + delta)
        : new Date(d.getFullYear(), d.getMonth() + delta, 1);
      render(); break;
    }
    case 'clear-search': state.searchQuery = ''; render(); break;
    case 'set-type-filter': state.typeFilter = val || null; render(); break;
    case 'toggle-role-filter': state.roleFilter = state.roleFilter === val ? null : val; render(); break;
    case 'toggle-wallet': state.walletFilter = state.walletFilter === id ? null : id; render(); break;
    case 'set-debt-filter': state.debtFilter = val || null; render(); break;
    case 'toggle-settled': state.showSettledDebts = !state.showSettledDebts; render(); break;
    case 'close-modal': closeModal(); break;

    case 'open-menu': openMenuSheet(); break;
    case 'open-family': openFamilySheet(); break;
    case 'open-receipt': openReceiptSheet(); break;
    case 'open-bank-notif': openBankNotifSheet(); break;
    case 'open-wallet': openWalletSheet(null); break;
    case 'edit-wallet': openWalletSheet(id); break;
    case 'open-transfer': openTxSheet(null); txDraft.type = 'transfer'; renderTxModal(); break;
    case 'open-budgets': openBudgetsSheet(); break;
    case 'open-recurring': openRecurringSheet(); break;
    case 'open-categories': openCustomCategoriesSheet(); break;
    case 'open-export': openExportSheet(); break;
    case 'load-sample': loadSampleData(); break;

    case 'm-family': closeModal(); openFamilySheet(); break;
    case 'm-bank-notif': closeModal(); openBankNotifSheet(); break;
    case 'm-transfer': closeModal(); openTxSheet(null); txDraft.type = 'transfer'; renderTxModal(); break;
    case 'm-budgets': closeModal(); openBudgetsSheet(); break;
    case 'm-recurring': closeModal(); openRecurringSheet(); break;
    case 'm-categories': closeModal(); openCustomCategoriesSheet(); break;
    case 'm-export': closeModal(); openExportSheet(); break;
    case 'm-sample': closeModal(); loadSampleData(); break;
    case 'm-clear':
      closeModal();
      if (confirm('Hapus semua data lokal di browser ini?')) {
        state.transactions = []; state.debts = []; state.savingsGoals = [];
        state.budgets = []; state.recurring = []; state.customCategories = [];
        state.wallets = defaultWallets();
        saveLocal(); render();
      }
      break;

    // Transactions
    case 'edit-tx': openTxSheet(id); break;
    case 'del-tx': if (confirm('Hapus transaksi ini?')) await removeTransaction(id); break;
    case 'tx-type': txDraft.type = val; renderTxModal(); break;
    case 'tx-cat': txDraft.categoryId = id; renderTxModal(); break;
    case 'tx-wallet': txDraft.walletId = id; renderTxModal(); break;
    case 'tx-towallet': txDraft.toWalletId = id; renderTxModal(); break;
    case 'tx-qamt': {
      txDraft.amount = Number(val);
      const inp = document.getElementById('tx-amt-input');
      if (inp) inp.value = fmtDots(txDraft.amount);
      break;
    }
    case 'submit-tx': {
      const errEl = document.getElementById('tx-err');
      if (!txDraft.amount || txDraft.amount <= 0) {
        errEl.textContent = 'Masukkan nominal lebih dari Rp 0'; errEl.style.display = 'block'; return;
      }
      if (txDraft.type === 'transfer' && txDraft.walletId === txDraft.toWalletId) {
        errEl.textContent = 'Pilih dompet asal dan tujuan yang berbeda'; errEl.style.display = 'block'; return;
      }
      if (txDraft.type === 'transfer' && !txDraft.note.trim()) {
        txDraft.note = `${walletName(txDraft.walletId)} → ${walletName(txDraft.toWalletId)}`;
      }
      await saveTransaction(txDraft);
      closeModal(); break;
    }

    // Wallets
    case 'w-kind': walletDraft.kind = val; renderWalletModal(); break;
    case 'w-col': walletDraft.colorHex = val; renderWalletModal(); break;
    case 'submit-wallet':
      if (!walletDraft.name.trim()) { alert('Isi nama dompet / rekening'); return; }
      await saveWallet(walletDraft); closeModal(); break;
    case 'del-wallet':
      if (confirm('Hapus dompet ini?')) { await removeWallet(id); closeModal(); } break;

    // Budgets
    case 'bdg-cat': budgetDraftCat = id; openBudgetsSheet(); break;
    case 'submit-budget': {
      const lim = parseRp(document.getElementById('bdg-limit')?.value || '');
      if (lim <= 0) { alert('Masukkan batas anggaran > Rp 0'); return; }
      await saveBudget({ categoryId: budgetDraftCat, monthlyLimit: lim });
      openBudgetsSheet(); break;
    }
    case 'del-budget': await removeBudget(id); openBudgetsSheet(); break;

    // Recurring
    case 'rec-toggle-form': recFormOpen = !recFormOpen; openRecurringSheet(); break;
    case 'rec-type': recType = val; openRecurringSheet(); break;
    case 'submit-rec': {
      const title = (document.getElementById('rec-title')?.value || '').trim();
      const amount = parseRp(document.getElementById('rec-amt')?.value || '');
      const dayOfMonth = Number(document.getElementById('rec-day')?.value || 1);
      const categoryId = document.getElementById('rec-cat')?.value || 'tagihan';
      if (!title || amount <= 0) { alert('Isi nama dan nominal > Rp 0'); return; }
      await saveRecurring({ title, type: recType, amount, categoryId, walletId: defaultWalletId(), dayOfMonth, note: '' });
      recFormOpen = false; openRecurringSheet(); break;
    }
    case 'pay-rec':
      await payRecurringNow(id);
      if (document.getElementById('modal-backdrop').classList.contains('open')) openRecurringSheet();
      break;
    case 'del-rec': await removeRecurring(id); openRecurringSheet(); break;

    // Custom Categories
    case 'cc-type': catDraft.type = val; openCustomCategoriesSheet(); break;
    case 'cc-ico': catDraft.iconId = val; openCustomCategoriesSheet(); break;
    case 'cc-col': catDraft.colorHex = val; openCustomCategoriesSheet(); break;
    case 'submit-cc': {
      const label = (document.getElementById('cc-label')?.value || '').trim();
      if (!label) { alert('Isi nama kategori'); return; }
      await saveCustomCategory({ label, ...catDraft });
      openCustomCategoriesSheet(); break;
    }
    case 'del-cc': await removeCustomCategory(id); openCustomCategoriesSheet(); break;

    // Export
    case 'dl-csv': {
      const items = state.tab === 0 ? filteredHomeTx() : periodTx();
      const csv = buildCsvText(items, periodLabelText());
      const blob = new Blob([csv], { type: 'text/csv;charset=utf-8;' });
      const url = URL.createObjectURL(blob);
      const a = document.createElement('a');
      a.href = url; a.download = `CatatUang-${dateInputValue(new Date())}.csv`;
      document.body.appendChild(a); a.click(); a.remove();
      URL.revokeObjectURL(url);
      break;
    }
    case 'print-pdf': closeModal(); setTimeout(() => window.print(), 180); break;
    case 'copy-summary': {
      const items = state.tab === 0 ? filteredHomeTx() : periodTx();
      await navigator.clipboard?.writeText(buildReadableSummary(items, periodLabelText()));
      alert('Ringkasan laporan berhasil disalin!'); break;
    }

    // Receipt
    case 'sample-receipt':
      document.getElementById('receipt-raw').value = SAMPLE_RECEIPT;
      updateReceiptPreview(); break;
    case 'apply-receipt': if (parsedReceipt) openTxSheet(null, parsedReceipt); break;

    // Bank & E-Wallet Notif Reader
    case 'sample-bank-notif': {
      const sample = BANK_NOTIF_SAMPLES[Number(val)];
      const ta = document.getElementById('bank-notif-raw');
      if (sample && ta) {
        ta.value = sample.text;
        updateBankNotifPreview();
      }
      break;
    }
    case 'save-bank-notif': {
      if (!parsedBankNotif) break;
      await saveTransaction({
        id: null,
        type: parsedBankNotif.type,
        amount: parsedBankNotif.amount,
        categoryId: parsedBankNotif.categoryId,
        date: parsedBankNotif.date,
        note: parsedBankNotif.note,
        merchant: parsedBankNotif.merchant,
        walletId: parsedBankNotif.walletId,
        toWalletId: '',
      });
      closeModal();
      break;
    }
    case 'edit-bank-notif':
      if (parsedBankNotif) openTxSheet(null, parsedBankNotif);
      break;
    case 'copy-web-shortcut': {
      const url = `${location.origin}/?notif=`;
      try { await navigator.clipboard?.writeText(url); } catch (_) {}
      alert(`Link Shortcuts disalin!\n${url}`);
      break;
    }

    // Debts
    case 'edit-debt': openDebtSheet(id); break;
    case 'pay-debt': openDebtPaySheet(id); break;
    case 'del-debt': if (confirm('Hapus catatan hutang ini?')) await removeDebt(id); break;
    case 'submit-debt': {
      const personName = document.getElementById('d-name').value.trim();
      const totalAmount = parseRp(document.getElementById('d-amt').value);
      if (!personName || totalAmount <= 0) { alert('Isi nama pihak dan nominal > Rp 0'); return; }
      const dueRaw = document.getElementById('d-due').value;
      await saveDebt({ id: debtDraft.id, personName, type: document.getElementById('d-type').value, totalAmount, dueDate: dueRaw ? new Date(dueRaw + 'T12:00:00').toISOString() : '', note: document.getElementById('d-note').value });
      closeModal(); break;
    }
    case 'submit-debt-pay': {
      const amt = parseRp(document.getElementById('dp-amt').value);
      if (amt <= 0) return;
      await payDebt({ debtId: id, amount: amt, note: document.getElementById('dp-note').value, alsoAddTx: document.getElementById('dp-sync').checked });
      closeModal(); break;
    }

    // Savings
    case 'edit-goal': openGoalSheet(id); break;
    case 'goal-dep': openGoalAdjustSheet(id, true); break;
    case 'goal-wdr': openGoalAdjustSheet(id, false); break;
    case 'del-goal': if (confirm('Hapus target tabungan ini?')) await removeGoal(id); break;
    case 'g-ico':
      goalDraft.name = document.getElementById('g-name')?.value || goalDraft.name;
      goalDraft.targetAmount = parseRp(document.getElementById('g-target')?.value || '');
      goalDraft.targetDate = document.getElementById('g-date')?.value || '';
      goalDraft.note = document.getElementById('g-note')?.value || '';
      goalDraft.iconId = val; renderGoalModal(); break;
    case 'submit-goal': {
      const name = document.getElementById('g-name').value.trim();
      const targetAmount = parseRp(document.getElementById('g-target').value);
      const initialSaved = goalDraft.id ? 0 : parseRp(document.getElementById('g-init')?.value || '');
      if (!name || targetAmount <= 0) { alert('Isi nama tabungan dan target > Rp 0'); return; }
      const dRaw = document.getElementById('g-date').value;
      await saveGoal({ id: goalDraft.id, name, targetAmount, initialSaved, iconId: goalDraft.iconId, targetDate: dRaw ? new Date(dRaw + 'T12:00:00').toISOString() : '', note: document.getElementById('g-note').value });
      closeModal(); break;
    }
    case 'submit-goal-adj': {
      const amt = parseRp(document.getElementById('ga-amt').value);
      if (amt <= 0) return;
      await adjustGoal({ goalId: id, amount: amt, isDeposit: target.dataset.dep === '1', note: document.getElementById('ga-note').value, alsoAddTx: document.getElementById('ga-sync').checked });
      closeModal(); break;
    }

    // Family Book & Google Auth
    case 'set-role': {
      state.familyRole = val; saveLocal();
      if (state.user && db) {
        try {
          await setDoc(doc(db, 'users', state.user.uid), {
            uid: state.user.uid, displayName: trimmedName(state.user.displayName),
            familyRole: val, activeBookId: state.activeBookId || '', updatedAt: Timestamp.now(),
          });
        } catch (err) { handleFirestoreError(err, 'update', `users/${state.user.uid}`); }
      }
      render(); openFamilySheet(); break;
    }
    case 'google-signin': {
      state.authLoading = true; state.syncError = null; state.feedback = null; openFamilySheet();
      try { await signInWithPopup(auth, provider); }
      catch (err) {
        if (err?.code === 'auth/popup-blocked' || err?.code === 'auth/operation-not-supported-in-this-environment') {
          await signInWithRedirect(auth, provider); return;
        }
        state.syncError = err?.message || String(err);
      }
      state.authLoading = false; openFamilySheet(); break;
    }
    case 'google-signout':
      detachBookListeners();
      unsubs.forEach(u => { try { u(); } catch (_) {} }); unsubs = [];
      await signOut(auth);
      state.activeBookId = null; state.memberBooks = []; state.invitedBooks = [];
      loadLocal(); render(); openFamilySheet(); break;
    case 'select-book': {
      const nextBook = id || null;
      state.activeBookId = nextBook; saveLocal();
      if (nextBook) attachBookListeners(nextBook);
      else { detachBookListeners(); loadLocal(); }
      if (state.user && db) {
        try {
          await setDoc(doc(db, 'users', state.user.uid), {
            uid: state.user.uid, displayName: trimmedName(state.user.displayName),
            familyRole: state.familyRole, activeBookId: nextBook || '', updatedAt: Timestamp.now(),
          });
        } catch (_) {}
      }
      render(); openFamilySheet(); break;
    }
    case 'create-book': {
      const name = (document.getElementById('new-book-input')?.value || '').trim();
      if (!name || !state.user) return;
      state.syncError = null;
      try {
        const now = Timestamp.now();
        const ref = doc(collection(db, 'books'));
        await setDoc(ref, {
          name: trimmedName(name, 'Keuangan Keluarga', 80), ownerId: state.user.uid,
          memberIds: [state.user.uid], invitedEmails: [], createdAt: now, updatedAt: now,
        });
        state.activeBookId = ref.id; saveLocal(); attachBookListeners(ref.id);
        state.feedback = `Buku "${name}" berhasil dibuat dan aktif!`; openFamilySheet();
      } catch (err) { handleFirestoreError(err, 'create', 'books'); openFamilySheet(); }
      break;
    }
    case 'invite-spouse': {
      const email = (document.getElementById('invite-email-input')?.value || '').trim().toLowerCase();
      const b = activeBook();
      if (!email || !b) return;
      state.syncError = null;
      try {
        await updateDoc(doc(db, 'books', b.id), { invitedEmails: arrayUnion(email), updatedAt: Timestamp.now() });
        state.feedback = `Undangan dikirim ke ${email}. Minta pasangan masuk Google lalu tap Gabung.`;
        openFamilySheet();
      } catch (err) { handleFirestoreError(err, 'update', `books/${b.id}`); openFamilySheet(); }
      break;
    }
    case 'accept-invite': {
      if (!state.user?.email) return;
      state.syncError = null;
      try {
        await updateDoc(doc(db, 'books', id), {
          memberIds: arrayUnion(state.user.uid),
          invitedEmails: arrayRemove(state.user.email.toLowerCase()),
          updatedAt: Timestamp.now(),
        });
        state.activeBookId = id; saveLocal(); attachBookListeners(id);
        state.feedback = 'Berhasil bergabung ke Buku Keluarga!'; openFamilySheet();
      } catch (err) { handleFirestoreError(err, 'update', `books/${id}`); openFamilySheet(); }
      break;
    }
  }
});

// ============================================================================
// Bootstrap
// ============================================================================

loadLocal();
render();

const incomingNotif = new URLSearchParams(location.search).get('notif');
if (incomingNotif && incomingNotif.trim()) {
  openBankNotifSheet(incomingNotif.trim());
  try { history.replaceState(null, '', location.pathname); } catch (_) {}
}

const cfg = await fetch('/firebase-config.json').then(r => r.json());
const app = initializeApp(cfg);
auth = getAuth(app);
db = getFirestore(app, cfg.firestoreDatabaseId);
provider = new GoogleAuthProvider();
provider.setCustomParameters({ prompt: 'select_account' });
getRedirectResult(auth).catch(() => {});

onAuthStateChanged(auth, async (user) => {
  state.user = user;
  state.authLoading = false;
  unsubs.forEach(u => { try { u(); } catch (_) {} }); unsubs = [];
  detachBookListeners();

  if (!user) {
    state.memberBooks = []; state.invitedBooks = [];
    render(); return;
  }

  try {
    const uRef = doc(db, 'users', user.uid);
    const uSnap = await getDoc(uRef);
    if (uSnap.exists()) {
      const d = uSnap.data();
      if (d.familyRole) state.familyRole = d.familyRole;
      if (d.activeBookId) state.activeBookId = d.activeBookId;
    } else {
      await setDoc(uRef, {
        uid: user.uid, displayName: trimmedName(user.displayName),
        familyRole: state.familyRole, activeBookId: '', updatedAt: Timestamp.now(),
      });
    }
  } catch (err) { handleFirestoreError(err, 'get', `users/${user.uid}`); }

  const uMember = onSnapshot(
    query(collection(db, 'books'), where('memberIds', 'array-contains', user.uid)),
    snap => {
      state.memberBooks = snap.docs.map(d => ({ id: d.id, ...d.data() }));
      if (!activeBook() && state.memberBooks.length > 0) {
        state.activeBookId = state.memberBooks[0].id; saveLocal();
      }
      if (activeBook()) attachBookListeners(state.activeBookId);
      render();
      if (document.getElementById('modal-backdrop').classList.contains('open') && document.getElementById('new-book-input')) {
        openFamilySheet();
      }
    },
    err => handleFirestoreError(err, 'list', 'books(memberIds)')
  );
  unsubs.push(uMember);

  if (user.email) {
    const uInv = onSnapshot(
      query(collection(db, 'books'), where('invitedEmails', 'array-contains', user.email.toLowerCase())),
      snap => { state.invitedBooks = snap.docs.map(d => ({ id: d.id, ...d.data() })); render(); },
      err => handleFirestoreError(err, 'list', 'books(invitedEmails)')
    );
    unsubs.push(uInv);
  }
  render();
});
