import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

const kNavy = Color(0xFF0E1A36);
const kNavyCard = Color(0xFF16254A);
const kIvory = Color(0xFFF6F1E7);
const kSand = Color(0xFFECE2D0);
const kSurface = Color(0xFFFFFCF7);
const kInk = Color(0xFF151F38);
const kSubtle = Color(0xFF6F788E);
const kBorder = Color(0xFFE2D9C8);
const kGold = Color(0xFFB3843E);
const kEmerald = Color(0xFF257A60);
const kCrimson = Color(0xFFA94852);

void main() {
  runApp(const TextVaultApp());
}

class TextVaultApp extends StatelessWidget {
  const TextVaultApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Text Vault',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: kIvory,
        colorScheme: ColorScheme.fromSeed(seedColor: kNavy),
      ),
      home: const VaultMainScreen(),
    );
  }
}

class VaultMainScreen extends StatefulWidget {
  const VaultMainScreen({super.key});

  @override
  State<VaultMainScreen> createState() => _VaultMainScreenState();
}

class _VaultMainScreenState extends State<VaultMainScreen> {
  final TextEditingController _encryptKeyController = TextEditingController();
  final TextEditingController _restoreKeyController = TextEditingController();

  int _tabIndex = 0;
  bool _busy = false;
  bool _hideEncryptKey = true;
  bool _hideRestoreKey = true;

  String? _plainFileName;
  String? _plainContent;
  String? _cipherOutput;

  String? _encryptedFileName;
  String? _cipherInput;
  String? _restoredOutput;

  String _statusText = 'جاهز للعمل';
  bool _isError = false;

  @override
  void dispose() {
    _encryptKeyController.dispose();
    _restoreKeyController.dispose();
    super.dispose();
  }

  void _setStatus(String text, {bool error = false}) {
    setState(() {
      _statusText = text;
      _isError = error;
    });
  }

  Future<String> _readPickedFileAsString(PlatformFile file) async {
    if (file.bytes != null) {
      return utf8.decode(file.bytes!, allowMalformed: false);
    }
    if (file.path != null) {
      return File(file.path!).readAsString();
    }
    throw const FormatException('لا يمكن الوصول إلى محتوى الملف');
  }

  Future<void> _pickPlainFile() async {
    setState(() => _busy = true);
    try {
      final res = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['txt', 'md', 'csv', 'json', 'log', 'xml', 'html'],
        withData: true,
      );
      if (res == null || res.files.isEmpty) return;
      final file = res.files.single;
      final content = await _readPickedFileAsString(file);
      setState(() {
        _plainFileName = file.name;
        _plainContent = content;
        _cipherOutput = null;
        _statusText = 'تم تحميل الملف: ${file.name}';
        _isError = false;
      });
    } catch (_) {
      _setStatus('تعذر قراءة الملف النصي', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickEncryptedFile() async {
    setState(() => _busy = true);
    try {
      final res = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['txt', 'json'],
        withData: true,
      );
      if (res == null || res.files.isEmpty) return;
      final file = res.files.single;
      final content = await _readPickedFileAsString(file);
      setState(() {
        _encryptedFileName = file.name;
        _cipherInput = content;
        _restoredOutput = null;
        _restoreKeyController.clear();
        _statusText = 'أدخل مفتاح الاسترجاع لفك التشفير';
        _isError = false;
      });
    } catch (_) {
      _setStatus('تعذر قراءة الملف المشفر', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String> _encrypt(String text, String secret, String? name) async {
    final algo = AesGcm.with256bits();
    final key = SecretKey(sha256.convert(utf8.encode(secret)).bytes);
    final nonce = List<int>.generate(12, (_) => Random.secure().nextInt(256));
    final box = await algo.encrypt(utf8.encode(text), secretKey: key, nonce: nonce);
    return jsonEncode({
      'format': 'TEXT_VAULT_AES_GCM',
      'version': 1,
      'fileName': name,
      'nonce': base64Encode(box.nonce),
      'cipherText': base64Encode(box.cipherText),
      'mac': base64Encode(box.mac.bytes),
    });
  }

  Future<String> _decrypt(String payload, String secret) async {
    final decoded = jsonDecode(payload);
    if (decoded is! Map<String, dynamic> || decoded['format'] != 'TEXT_VAULT_AES_GCM') {
      throw const FormatException('صيغة الملف المشفر غير مدعومة');
    }
    final algo = AesGcm.with256bits();
    final key = SecretKey(sha256.convert(utf8.encode(secret)).bytes);
    final box = SecretBox(
      base64Decode(decoded['cipherText'] as String),
      nonce: base64Decode(decoded['nonce'] as String),
      mac: Mac(base64Decode(decoded['mac'] as String)),
    );
    try {
      final clear = await algo.decrypt(box, secretKey: key);
      return utf8.decode(clear);
    } on SecretBoxAuthenticationError {
      throw const FormatException('مفتاح الاسترجاع غير صحيح');
    }
  }

  Future<void> _runEncrypt() async {
    final secret = _encryptKeyController.text.trim();
    if (_plainContent == null) {
      _setStatus('اختر ملفاً نصياً أولاً', error: true);
      return;
    }
    if (secret.length < 4) {
      _setStatus('أدخل مفتاح تشفير من 4 أحرف على الأقل', error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final result = await _encrypt(_plainContent!, secret, _plainFileName);
      setState(() {
        _cipherOutput = result;
        _statusText = 'تم تشفير الملف بنجاح';
        _isError = false;
      });
    } catch (_) {
      _setStatus('حدث خطأ أثناء التشفير', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _runRestore() async {
    final payload = _cipherInput ?? _cipherOutput;
    final secret = _restoreKeyController.text.trim();

    if (payload == null) {
      _setStatus('اختر ملفاً مشفراً أولاً', error: true);
      return;
    }
    if (secret.length < 4) {
      _setStatus('أدخل مفتاح الاسترجاع من جديد', error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final clear = await _decrypt(payload, secret);
      setState(() {
        _restoredOutput = clear;
        _cipherInput = payload;
        _statusText = 'تمت استعادة الملف بنجاح';
        _isError = false;
      });
    } on FormatException catch (e) {
      setState(() {
        _restoredOutput = null;
        _statusText = e.message;
        _isError = true;
      });
    } catch (_) {
      _setStatus('تعذر فك تشفير الملف', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveText(String content, String fileName) async {
    try {
      final path = await FilePicker.platform.saveFile(
        fileName: fileName,
        bytes: utf8.encode(content),
      );
      if (!mounted) return;
      if (path != null && path.isNotEmpty) {
        _setStatus('تم حفظ الملف: $fileName');
      } else {
        _setStatus('تم إلغاء حفظ الملف');
      }
    } catch (_) {
      if (mounted) {
        _setStatus('تعذر حفظ الملف على الجهاز', error: true);
      }
    }
  }

  void _resetAll() {
    setState(() {
      _plainFileName = null;
      _plainContent = null;
      _cipherOutput = null;
      _encryptedFileName = null;
      _cipherInput = null;
      _restoredOutput = null;
      _encryptKeyController.clear();
      _restoreKeyController.clear();
      _statusText = 'تم تفريغ البيانات';
      _isError = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: kIvory,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _header(),
                    const SizedBox(height: 16),
                    Expanded(
                      child: SingleChildScrollView(
                        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                        child: _tabIndex == 0
                            ? _encryptView()
                            : _tabIndex == 1
                                ? _restoreView()
                                : _vaultView(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    _statusBar(),
                  ],
                ),
              ),
            ),
          ),
        ),
        bottomNavigationBar: Directionality(
          textDirection: TextDirection.rtl,
          child: NavigationBar(
            height: 68,
            selectedIndex: _tabIndex,
            backgroundColor: kSurface,
            indicatorColor: kSand,
            onDestinationSelected: (i) => setState(() => _tabIndex = i),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.lock_outline),
                selectedIcon: Icon(Icons.lock),
                label: 'التشفير',
              ),
              NavigationDestination(
                icon: Icon(Icons.lock_open_outlined),
                selectedIcon: Icon(Icons.lock_open),
                label: 'الاسترجاع',
              ),
              NavigationDestination(
                icon: Icon(Icons.inventory_2_outlined),
                selectedIcon: Icon(Icons.inventory_2),
                label: 'الخزنة',
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header() {
    final titles = ['التشفير', 'الاسترجاع', 'الخزنة'];
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'TEXT VAULT',
              style: TextStyle(
                color: kGold,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 2.2,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              titles[_tabIndex],
              style: const TextStyle(
                color: kNavy,
                fontSize: 28,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: kNavy,
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(Icons.shield_outlined, color: kIvory, size: 22),
        ),
      ],
    );
  }

  Widget _encryptView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _bannerCard(
          heading: 'تشفير محلي آمن',
          sub: 'اختر ملفك النصي وحدد مفتاح التشفير لإنشاء نسخة مشفرة.',
        ),
        const SizedBox(height: 18),
        _pickerRow(
          title: _plainFileName ?? 'اختيار ملف نصي',
          actionLabel: _plainFileName == null ? 'اختيار' : 'تغيير',
          active: _plainFileName != null,
          onTap: _busy ? null : _pickPlainFile,
        ),
        const SizedBox(height: 14),
        _keyBox(
          controller: _encryptKeyController,
          obscure: _hideEncryptKey,
          hint: 'مفتاح التشفير',
          onToggle: () => setState(() => _hideEncryptKey = !_hideEncryptKey),
        ),
        const SizedBox(height: 18),
        _primaryButton(
          label: 'تشفير الملف',
          icon: Icons.lock_outline,
          onPressed: _busy ? null : _runEncrypt,
        ),
        if (_cipherOutput != null) ...[
          const SizedBox(height: 18),
          _resultPanel(
            title: 'النسخة المشفرة',
            content: _cipherOutput!,
            buttonLabel: 'حفظ الملف المشفر',
            onSave: () => _saveText(_cipherOutput!, '${_plainFileName ?? 'file'}.vault.txt'),
            extraButtonLabel: 'الذهاب للاسترجاع',
            onExtra: () {
              setState(() {
                _encryptedFileName = '${_plainFileName ?? 'file'}.vault.txt';
                _cipherInput = _cipherOutput;
                _restoredOutput = null;
                _restoreKeyController.clear();
                _tabIndex = 1;
                _statusText = 'أدخل مفتاح الاسترجاع من جديد';
                _isError = false;
              });
            },
          ),
        ],
      ],
    );
  }

  Widget _restoreView() {
    final hasFile = (_cipherInput ?? _cipherOutput) != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _bannerCard(
          heading: 'استرجاع الملف المشفر',
          sub: 'أدخل مفتاح الاسترجاع من جديد في حقل مستقل لفك التشفير.',
        ),
        const SizedBox(height: 18),
        _pickerRow(
          title: _encryptedFileName ?? (hasFile ? 'ملف مشفر جاهز' : 'اختيار ملف مشفر'),
          actionLabel: 'اختيار',
          active: hasFile,
          onTap: _busy ? null : _pickEncryptedFile,
        ),
        const SizedBox(height: 14),
        _keyBox(
          controller: _restoreKeyController,
          obscure: _hideRestoreKey,
          hint: 'أدخل مفتاح الاسترجاع مرة أخرى',
          onToggle: () => setState(() => _hideRestoreKey = !_hideRestoreKey),
        ),
        const SizedBox(height: 18),
        _primaryButton(
          label: 'استعادة الملف',
          icon: Icons.lock_open_outlined,
          onPressed: _busy ? null : _runRestore,
        ),
        if (_restoredOutput != null) ...[
          const SizedBox(height: 18),
          _resultPanel(
            title: 'المحتوى المستعاد',
            content: _restoredOutput!,
            buttonLabel: 'حفظ الملف المستعاد',
            onSave: () => _saveText(_restoredOutput!, 'restored-${_encryptedFileName ?? 'text.txt'}'),
          ),
        ],
      ],
    );
  }

  Widget _vaultView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _bannerCard(
          heading: 'ملخص الخزنة',
          sub: 'حالة الملفات والعمليات الحالية داخل الجلسة.',
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: kSurface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: kBorder),
          ),
          child: Column(
            children: [
              _summaryItem('ملف التشفير', _plainFileName ?? 'غير محدد'),
              const Divider(height: 22, color: kBorder),
              _summaryItem(
                'ملف الاسترجاع',
                _encryptedFileName ?? ((_cipherInput ?? _cipherOutput) != null ? 'نسخة مشفرة' : 'غير محدد'),
              ),
              const Divider(height: 22, color: kBorder),
              _summaryItem('النسخة المشفرة', _cipherOutput != null ? 'جاهزة' : 'لا توجد'),
              const Divider(height: 22, color: kBorder),
              _summaryItem('النص المستعاد', _restoredOutput != null ? 'تمت الاستعادة' : 'لم يُستعد'),
            ],
          ),
        ),
        const SizedBox(height: 18),
        OutlinedButton.icon(
          onPressed: _resetAll,
          style: OutlinedButton.styleFrom(
            foregroundColor: kCrimson,
            side: const BorderSide(color: kCrimson),
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          icon: const Icon(Icons.delete_outline),
          label: const Text('تفريغ الجلسة', style: TextStyle(fontWeight: FontWeight.w800)),
        ),
      ],
    );
  }

  Widget _bannerCard({required String heading, required String sub}) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: kNavy,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            heading,
            style: const TextStyle(color: kIvory, fontSize: 22, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 6),
          Text(
            sub,
            style: const TextStyle(color: Color(0xFFC6D0E3), fontSize: 13.5, height: 1.55),
          ),
        ],
      ),
    );
  }

  Widget _pickerRow({
    required String title,
    required String actionLabel,
    required bool active,
    required VoidCallback? onTap,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: kSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: active ? kNavy : kBorder),
      ),
      child: Row(
        children: [
          Icon(
            active ? Icons.description : Icons.upload_file_outlined,
            color: active ? kNavy : kGold,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: kInk, fontWeight: FontWeight.w800, fontSize: 14),
            ),
          ),
          TextButton(
            onPressed: onTap,
            child: Text(actionLabel, style: const TextStyle(color: kNavy, fontWeight: FontWeight.w900)),
          ),
        ],
      ),
    );
  }

  Widget _keyBox({
    required TextEditingController controller,
    required bool obscure,
    required String hint,
    required VoidCallback onToggle,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: kSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: kBorder),
      ),
      child: Row(
        children: [
          const Icon(Icons.key_outlined, color: kGold),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: controller,
              obscureText: obscure,
              autocorrect: false,
              style: const TextStyle(color: kInk, fontWeight: FontWeight.w700),
              decoration: InputDecoration(
                border: InputBorder.none,
                hintText: hint,
                hintStyle: const TextStyle(color: kSubtle),
              ),
            ),
          ),
          IconButton(
            onPressed: onToggle,
            icon: Icon(obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined, color: kSubtle),
          ),
        ],
      ),
    );
  }

  Widget _primaryButton({
    required String label,
    required IconData icon,
    required VoidCallback? onPressed,
  }) {
    return SizedBox(
      height: 54,
      child: FilledButton.icon(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: kNavy,
          foregroundColor: kIvory,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        icon: _busy
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2, color: kIvory),
              )
            : Icon(icon),
        label: Text(label, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
      ),
    );
  }

  Widget _resultPanel({
    required String title,
    required String content,
    required String buttonLabel,
    required VoidCallback onSave,
    String? extraButtonLabel,
    VoidCallback? onExtra,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: kNavyCard,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: const TextStyle(color: kIvory, fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0x33000000),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              content,
              maxLines: 5,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Color(0xFFD9E1F1), fontSize: 12, fontFamily: 'monospace'),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: onSave,
            style: FilledButton.styleFrom(
              backgroundColor: kIvory,
              foregroundColor: kNavy,
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            icon: const Icon(Icons.download_outlined, size: 18),
            label: Text(buttonLabel, style: const TextStyle(fontWeight: FontWeight.w900)),
          ),
          if (extraButtonLabel != null && onExtra != null) ...[
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: onExtra,
              style: OutlinedButton.styleFrom(
                foregroundColor: kIvory,
                side: const BorderSide(color: Color(0x66F6F1E7)),
                padding: const EdgeInsets.symmetric(vertical: 11),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: Text(extraButtonLabel, style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _summaryItem(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(color: kSubtle, fontWeight: FontWeight.w700)),
        Flexible(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: kInk, fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }

  Widget _statusBar() {
    final tone = _isError ? kCrimson : kEmerald;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: kSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tone.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(Icons.circle, size: 8, color: tone),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _statusText,
              style: TextStyle(color: tone, fontSize: 12.5, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}