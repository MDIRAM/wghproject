import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../services/auth_service.dart';
import '../services/graphql_service.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key, required this.auth});
  final AuthService auth;

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late final _user = widget.auth.currentUser!;
  late final _name = TextEditingController(text: _user.name);
  Uint8List? _photo;
  bool _reset = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _choose() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 384,
        maxHeight: 384,
        imageQuality: 80,
        requestFullMetadata: false,
      );
      if (file == null) return;
      if (await file.length() > 180 * 1024) {
        throw const ApiException(
          'Foto terlalu besar. Pilih foto lain atau potong lebih kecil.',
        );
      }
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        _photo = bytes;
        _reset = false;
      });
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is ApiException
              ? error.message
              : 'Foto gagal dibuka. Pilih foto lain.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await GraphQLService(widget.auth).execute(
        r'''
        mutation EditProfile($name: String!, $photo: String, $reset: Boolean!) {
          updateProfile(name: $name, photo: $photo, reset: $reset) {
            id username avatarUrl
          }
        }
      ''',
        variables: {
          'name': _name.text.trim(),
          'photo': _photo == null ? null : base64Encode(_photo!),
          'reset': _reset,
        },
      );
      await widget.auth.applyProfile(
        result['updateProfile'] as Map<String, dynamic>,
      );
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = widget.auth.currentUser == null
              ? 'Sesi berakhir. Silakan masuk lagi.'
              : error is ApiException
              ? error.message
              : 'Gagal menyimpan profil. Coba lagi.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ImageProvider? image = _photo != null
        ? MemoryImage(_photo!)
        : _reset || _user.avatarUrl == null
        ? null
        : NetworkImage(_user.avatarUrl!);
    return Scaffold(
      appBar: AppBar(title: const Text('Edit Profil')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Center(
              child: CircleAvatar(
                radius: 54,
                foregroundImage: image,
                child: const Icon(Icons.person, size: 48),
              ),
            ),
            TextButton.icon(
              onPressed: _busy ? null : _choose,
              icon: const Icon(Icons.photo_library_outlined),
              label: const Text('Pilih foto'),
            ),
            if (_reset)
              const Text(
                'Foto Google akan dipakai setelah disimpan.',
                textAlign: TextAlign.center,
              )
            else
              TextButton(
                onPressed: _busy
                    ? null
                    : () => setState(() {
                        _photo = null;
                        _reset = true;
                        _error = null;
                      }),
                child: const Text('Kembali ke foto Google'),
              ),
            const SizedBox(height: 24),
            TextField(
              controller: _name,
              enabled: !_busy,
              maxLength: 80,
              onChanged: (_) => setState(() => _error = null),
              decoration: const InputDecoration(
                labelText: 'Nama tampilan',
                border: OutlineInputBorder(),
                helperText: 'Terlihat di komentar dan balasan.',
              ),
            ),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _busy || _name.text.trim().isEmpty ? null : _save,
              child: const Text('Simpan perubahan'),
            ),
            if (_busy) const LinearProgressIndicator(),
          ],
        ),
      ),
    );
  }
}
