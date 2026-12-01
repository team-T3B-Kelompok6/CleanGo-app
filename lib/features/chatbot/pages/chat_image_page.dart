import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../data/chat_image_cache.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/photo_preview.dart';
import '../data/chatbot_repository.dart';
import '../models/image_analysis.dart';

const _invalidPhoto = 'Foto harus JPEG, PNG, atau WebP dan maksimal 5 MB.';

/// Photo state stays on this route, never in chat history or text context.
class ChatImagePage extends StatefulWidget {
  const ChatImagePage({super.key, this.repository, this.pickImage});

  final ImageAnalysisGateway? repository;
  final Future<Uint8List?> Function(ImageSource source)? pickImage;

  @override
  State<ChatImagePage> createState() => _ChatImagePageState();
}

class _ChatImagePageState extends State<ChatImagePage> {
  late final ImageAnalysisGateway _repository =
      widget.repository ?? ChatbotRepository();
  Uint8List? _bytes;
  bool _busy = false;
  String? _error;
  ImageAnalysis? _result;

  void _clearPhoto() {
    final bytes = _bytes;
    _bytes = null;
    if (bytes != null) {
      unawaited(MemoryImage(bytes).evict());
      bytes.fillRange(0, bytes.length, 0);
    }
  }

  @override
  void dispose() {
    _clearPhoto();
    if (widget.repository == null) _repository.close();
    super.dispose();
  }

  Future<Uint8List?> _pickTemporary(ImageSource source) async {
    final picker = ImagePicker();
    XFile? file;
    await markBooPicker(true);
    try {
      file = await picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 80,
        requestFullMetadata: false,
      );
      if (file == null) return null;
      if (await file.length() > 5 * 1024 * 1024) {
        throw const ApiException.simple(_invalidPhoto);
      }
      return await file.readAsBytes();
    } finally {
      try {
        if (file != null) await deleteChatPickerCopy(file.path);
        await markBooPicker(false);
      } catch (_) {
        // Keep marker for startup retry if native cleanup fails.
      }
    }
  }

  String? _contentType(Uint8List bytes) {
    if (bytes.length >= 3 &&
        bytes[0] == 0xff &&
        bytes[1] == 0xd8 &&
        bytes[2] == 0xff) {
      return 'image/jpeg';
    }
    if (bytes.length >= 8 &&
        const [
          137,
          80,
          78,
          71,
          13,
          10,
          26,
          10,
        ].asMap().entries.every((entry) => bytes[entry.key] == entry.value)) {
      return 'image/png';
    }
    if (bytes.length >= 12 &&
        String.fromCharCodes(bytes.take(4)) == 'RIFF' &&
        String.fromCharCodes(bytes.skip(8).take(4)) == 'WEBP') {
      return 'image/webp';
    }
    return null;
  }

  Future<void> _pick(ImageSource source) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _result = null;
      _clearPhoto();
    });
    Uint8List? picked;
    try {
      picked = await (widget.pickImage ?? _pickTemporary)(source);
      if (!mounted) return;
      if (picked == null) return;
      if (picked.isEmpty ||
          picked.length > 5 * 1024 * 1024 ||
          _contentType(picked) == null) {
        throw const ApiException.simple(_invalidPhoto);
      }
      _bytes = picked;
      picked = null;
    } on PlatformException {
      if (mounted) _error = 'Tidak dapat membuka kamera atau galeri. Periksa izin di pengaturan perangkat.';
    } on ApiException catch (error) {
      if (mounted) _error = error.message;
    } catch (_) {
      if (mounted) _error = 'Foto tidak dapat dibuka. Silakan pilih foto lain.';
    } finally {
      picked?.fillRange(0, picked.length, 0);
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _analyze() async {
    if (_busy || _bytes == null) return;
    setState(() {
      _busy = true;
      _error = null;
      _result = null;
    });
    try {
      final result = await _repository.analyzeImage(
        _bytes!,
        _contentType(_bytes!)!,
      );
      if (mounted) _result = result;
    } on ApiException catch (error) {
      if (mounted) _error = error.message;
    } catch (_) {
      if (mounted) {
        _error = 'Analisis foto gagal. Pilih foto lagi untuk mencoba ulang.';
      }
    } finally {
      if (_result == null) _clearPhoto();
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _photoPreview(Uint8List bytes, String label) => ClipRRect(
    borderRadius: BorderRadius.circular(12),
    child: Image.memory(
      bytes,
      width: double.infinity,
      height: 220,
      fit: BoxFit.contain,
      semanticLabel: label,
      errorBuilder: (_, _, _) =>
          const Text('Pratinjau foto tidak dapat ditampilkan.'),
    ),
  );

  String _grade(ImageAnalysis result) => result.needsClarification
      ? 'Belum dapat dinilai'
      : switch (result.analysis['cleanliness']) {
          'light' => 'Kotor ringan',
          'moderate' => 'Kotor sedang',
          'heavy' => 'Kotor berat',
          _ => 'Belum dapat dinilai',
        };

  Widget _assessmentCard({
    required String title,
    required String grade,
    required String reason,
  }) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.primaryBorder),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Text(
          grade,
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(color: AppColors.primary),
        ),
        const SizedBox(height: 8),
        Text(reason, style: const TextStyle(height: 1.5)),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final result = _result;
    final bytes = _bytes;
    return Scaffold(
      backgroundColor: AppColors.screenBackground,
      appBar: AppBar(title: const Text('Analisis foto')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  'Seberapa kotor yang terlihat?',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Boo membantu menilai tingkat kekotoran dari satu foto. Ambil foto yang terang dan fokus.',
                ),
                const SizedBox(height: 20),
                Wrap(
                  spacing: 12,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _busy ? null : () => _pick(ImageSource.camera),
                      icon: const Icon(Icons.camera_alt_outlined),
                      label: const Text('Kamera'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _busy
                          ? null
                          : () => _pick(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_outlined),
                      label: const Text('Galeri'),
                    ),
                  ],
                ),
                if (bytes != null && !_busy && result == null) ...[
                  const SizedBox(height: 16),
                  _photoPreview(bytes, 'Pratinjau foto untuk Boo'),
                  const SizedBox(height: 16),
                  const Text(
                    'Dengan mengetuk Kirim dan analisis, Anda setuju foto dikirim ke layanan analisis eksternal. Hindari wajah, dokumen, dan informasi pribadi.',
                    style: TextStyle(height: 1.5),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'CleanGo tidak menyimpan foto di akun atau riwayat chat. Penyimpanan oleh penyedia mengikuti kebijakannya.',
                    style: TextStyle(height: 1.5),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _analyze,
                    child: const Text('Kirim dan analisis'),
                  ),
                  TextButton(
                    onPressed: () => setState(_clearPhoto),
                    child: const Text('Batal'),
                  ),
                ],
                if (_busy)
                  const Padding(
                    padding: EdgeInsets.all(20),
                    child: Column(
                      children: [
                        CircularProgressIndicator(),
                        SizedBox(height: 12),
                        Text('Boo sedang menganalisis foto…'),
                      ],
                    ),
                  ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  ),
                if (result != null) ...[
                  const SizedBox(height: 20),
                  Semantics(
                    liveRegion: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Hasil analisis',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        if (result.isTentative) ...[
                          const SizedBox(height: 4),
                          const Text('Perkiraan'),
                        ],
                        const SizedBox(height: 12),
                        _assessmentCard(
                          title: 'Kekotoran yang terlihat',
                          grade: _grade(result),
                          reason: result.cleanlinessReasonText,
                        ),
                        const SizedBox(height: 12),
                        _assessmentCard(
                          title: 'Kerapian',
                          grade: result.isTidinessUnknown
                              ? 'Belum dapat dinilai'
                              : switch (result.analysis['tidiness']) {
                                  'tidy' => 'Rapi',
                                  'moderate' => 'Cukup tertata',
                                  'cluttered' => 'Berantakan',
                                  _ => 'Belum dapat dinilai',
                                },
                          reason: result.tidinessReasonText,
                        ),
                        const SizedBox(height: 16),
                        Text(result.reply, style: const TextStyle(height: 1.5)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text('Hasil dapat keliru dan tidak menentukan harga.'),
                  if (bytes != null) ...[
                    const SizedBox(height: 20),
                    Text(
                      'Foto yang dianalisis',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    PhotoPreview.memory(
                      bytes: bytes,
                      label: 'foto yang dianalisis',
                      child: _photoPreview(
                        bytes,
                        'Foto yang dianalisis oleh Boo',
                      ),
                    ),
                  ],
                ],
                const SizedBox(height: 16),
                const Text(
                  'Foto dan hasil hanya tersedia selama halaman ini terbuka. Foto asli tetap ada di galeri.',
                  style: TextStyle(height: 1.5),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Salinan sementara bisa tertinggal di perangkat jika aplikasi berhenti mendadak.',
                  style: TextStyle(height: 1.5),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
