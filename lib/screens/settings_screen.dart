import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_localizations.dart';
import '../services/app_settings.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const _customStoragePathKey = 'custom_storage_path';

  String? _customStoragePath;
  bool _storagePathLoaded = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadCustomStoragePath());
  }

  Future<void> _loadCustomStoragePath() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final savedPath = preferences.getString(_customStoragePathKey);
      if (!mounted) return;
      setState(() {
        _customStoragePath = savedPath?.trim().isEmpty == true
            ? null
            : savedPath;
        _storagePathLoaded = true;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _storagePathLoaded = true);
      _showStorageError(error);
    }
  }

  Future<void> _chooseStoragePath() async {
    final l10n = AppLocalizations.of(context)!;
    try {
      final selectedDirectory = await FilePicker.pickDirectory(
        dialogTitle: l10n.chooseStorageLocation,
      );
      if (selectedDirectory == null || !mounted) return;
      final path = selectedDirectory.toFilePath();
      final preferences = await SharedPreferences.getInstance();
      final saved = await preferences.setString(_customStoragePathKey, path);
      if (!saved) throw StateError('The storage path could not be saved.');
      if (!mounted) return;
      setState(() => _customStoragePath = path);
    } catch (error) {
      if (!mounted) return;
      _showStorageError(error);
    }
  }

  void _showStorageError(Object error) {
    final l10n = AppLocalizations.of(context)!;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(l10n.settingsSaveError('$error'))));
  }

  Future<void> _changeLanguage(
    BuildContext context,
    AppSettings settings,
    AppLanguage language,
  ) async {
    try {
      await settings.setLanguage(language);
    } catch (error) {
      if (!context.mounted) return;
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.settingsSaveError('$error'))));
    }
  }

  Future<void> _changeTheme(
    BuildContext context,
    AppSettings settings,
    AppTheme theme,
  ) async {
    try {
      await settings.setTheme(theme);
    } catch (error) {
      if (!context.mounted) return;
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.settingsSaveError('$error'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettings>();
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Text(
                  l10n.settingsSubtitle,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                const SizedBox(height: 24),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          l10n.language,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<AppLanguage>(
                          initialValue: settings.language,
                          decoration: InputDecoration(
                            labelText: l10n.language,
                            border: const OutlineInputBorder(),
                          ),
                          items: [
                            DropdownMenuItem(
                              value: AppLanguage.english,
                              child: Text(l10n.english),
                            ),
                            DropdownMenuItem(
                              value: AppLanguage.persian,
                              child: Text(l10n.persian),
                            ),
                            DropdownMenuItem(
                              value: AppLanguage.system,
                              child: Text(l10n.systemDefault),
                            ),
                          ],
                          onChanged: (value) {
                            if (value != null) {
                              _changeLanguage(context, settings, value);
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          l10n.theme,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<AppTheme>(
                          initialValue: settings.theme,
                          decoration: InputDecoration(
                            labelText: l10n.theme,
                            border: const OutlineInputBorder(),
                          ),
                          items: [
                            DropdownMenuItem(
                              value: AppTheme.light,
                              child: Text(l10n.light),
                            ),
                            DropdownMenuItem(
                              value: AppTheme.dark,
                              child: Text(l10n.dark),
                            ),
                            DropdownMenuItem(
                              value: AppTheme.system,
                              child: Text(l10n.systemDefault),
                            ),
                          ],
                          onChanged: (value) {
                            if (value != null) {
                              _changeTheme(context, settings, value);
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                if (Platform.isWindows) ...[
                  const SizedBox(height: 16),
                  Card(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                          child: Text(
                            l10n.storage,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                        ListTile(
                          leading: const Icon(Icons.folder_open_outlined),
                          title: Text(l10n.storageLocation),
                          subtitle: Text(
                            !_storagePathLoaded
                                ? l10n.loading
                                : _customStoragePath ?? l10n.defaultDocuments,
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: _chooseStoragePath,
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
