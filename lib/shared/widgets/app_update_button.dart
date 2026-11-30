import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const _updateChannel = MethodChannel('com.cleango.app/update');

class InstalledAppVersion extends StatefulWidget {
  const InstalledAppVersion({super.key});

  @override
  State<InstalledAppVersion> createState() => _InstalledAppVersionState();
}

class _InstalledAppVersionState extends State<InstalledAppVersion> {
  late final _version = _updateChannel.invokeMethod<String>(
    'installedVersionName',
  );

  @override
  Widget build(BuildContext context) {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return const SizedBox.shrink();
    }
    return FutureBuilder<String?>(
      future: _version,
      builder: (context, snapshot) {
        final version = snapshot.data?.trim();
        if (version == null || version.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(
            'Versi $version',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        );
      },
    );
  }
}

class AppUpdateButton extends StatefulWidget {
  const AppUpdateButton({super.key});

  @override
  State<AppUpdateButton> createState() => _AppUpdateButtonState();
}

class _AppUpdateButtonState extends State<AppUpdateButton> {
  bool _busy = false;

  void _notice(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _check() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final release = await _updateChannel.invokeMapMethod<String, Object?>(
        'check',
      );
      if (!mounted) return;
      if (release?['available'] != true) {
        _notice('CleanGo sudah versi terbaru.');
        return;
      }
      final version = release!['version'] as int;
      final size = (release['size'] as int) / 1000000;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Pembaruan CleanGo tersedia'),
          content: Text(
            'Unduh sekitar ${size.toStringAsFixed(0)} MB. Lihat progres di notifikasi Android. Ketuk notifikasi saat unduhan siap dipasang.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Perbarui'),
            ),
          ],
        ),
      );
      if (mounted && confirmed == true) {
        await _updateChannel.invokeMethod<void>('install', {
          'version': version,
        });
        _notice('Lihat progres dan pemasangan di notifikasi Android.');
      }
    } on PlatformException catch (error) {
      _notice(error.message ?? 'Pembaruan belum bisa diperiksa.');
    } catch (_) {
      _notice('Pembaruan belum bisa diperiksa.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return const SizedBox.shrink();
    }
    return TextButton.icon(
      onPressed: _busy ? null : _check,
      icon: _busy
          ? const SizedBox.square(
              dimension: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.system_update_outlined, size: 20),
      label: Text(_busy ? 'Memproses pembaruan…' : 'Cek pembaruan aplikasi'),
    );
  }
}
