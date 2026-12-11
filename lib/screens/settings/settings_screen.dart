import 'dart:io';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/app_config.dart';
import '../../core/identity/product_identity.dart';
import '../../core/platform/platform_ids.dart';
import '../../core/privacy/privacy_audit.dart';
import '../../services/photos_permission_service.dart';
import '../../services/recording_preference_service.dart';
import '../../services/replaykit_service.dart';
import '../../theme/app_design.dart';
import '../../theme/context_extensions.dart';
import '../../widgets/appearance_sheet.dart';
import '../../widgets/recording_help_dialog.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final ReplayKitService _replayKit = ReplayKitService();
  bool _isSimulator = false;
  int _countdownSeconds = 3;
  bool _privacyPrompt = true;

  @override
  void initState() {
    super.initState();
    _loadSimulatorFlag();
    _loadRecordingPrefs();
  }

  Future<void> _loadSimulatorFlag() async {
    if (!Platform.isIOS) return;
    final isSimulator = await _replayKit.isSimulator();
    if (mounted) setState(() => _isSimulator = isSimulator);
  }

  Future<void> _loadRecordingPrefs() async {
    final countdown = await RecordingPreferenceService.loadCountdownSeconds();
    final privacy =
        await RecordingPreferenceService.loadPostRecordPrivacyPrompt();
    if (!mounted) return;
    setState(() {
      _countdownSeconds = countdown;
      _privacyPrompt = privacy;
    });
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.parse(url);
    if (!await canLaunchUrl(uri)) {
      if (!mounted) return;
      _showMessage('Could not open link.');
      return;
    }
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  void _showMessage(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  void _showPrivacyPolicy() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Privacy Policy'),
        content: const SingleChildScrollView(
          child: Text(ProductCopy.privacySummary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _openUrl(AppConfig.privacyPolicyUrl);
            },
            child: const Text('Open website'),
          ),
        ],
      ),
    );
  }

  void _showPrivacyAudit() {
    final partners = PrivacyAudit.advertisingPartnersWhenEnabled.join(', ');
    final collected = PrivacyAudit.collectedWhenAdsEnabled.join(', ');
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Data & ads'),
        content: SingleChildScrollView(
          child: Text(
            '${PrivacyAudit.summary.trim()}\n\n'
            'Advertising partners when enabled: $partners.\n'
            'Possible data categories: $collected.\n\n'
            'Signing profile: ${PlatformIds.appBundleId}\n'
            'Independent target ready: ${TargetPlatformIds.appBundleId}',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _pickCountdown() async {
    final selected = await showModalBottomSheet<int>(
      context: context,
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: const Text('Off'),
                trailing: _countdownSeconds == 0
                    ? const Icon(Icons.check)
                    : null,
                onTap: () => Navigator.pop(context, 0),
              ),
              ListTile(
                title: const Text('3 seconds'),
                trailing: _countdownSeconds == 3
                    ? const Icon(Icons.check)
                    : null,
                onTap: () => Navigator.pop(context, 3),
              ),
              ListTile(
                title: const Text('5 seconds'),
                trailing: _countdownSeconds == 5
                    ? const Icon(Icons.check)
                    : null,
                onTap: () => Navigator.pop(context, 5),
              ),
            ],
          ),
        );
      },
    );
    if (selected == null) return;
    await RecordingPreferenceService.saveCountdownSeconds(selected);
    if (mounted) setState(() => _countdownSeconds = selected);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final topInset = MediaQuery.paddingOf(context).top;
    final countdownLabel = switch (_countdownSeconds) {
      0 => 'Off',
      3 => '3 seconds',
      5 => '5 seconds',
      _ => '$_countdownSeconds seconds',
    };
    return ColoredBox(
      color: palette.background,
      child: ListView(
        padding: EdgeInsets.fromLTRB(20, topInset + 10, 20, 40),
        children: [
          Text('DESK', style: AppDesign.sectionLabel(palette.accent)),
          const SizedBox(height: 2),
          Text(
            'More',
            style: AppDesign.displayTitle(palette.textPrimary)
                .copyWith(fontSize: 28),
          ),
          const SizedBox(height: 4),
          Text(
            'Preferences, privacy, and support',
            style: AppDesign.subtitle(palette.textSecondary),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: palette.divider),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [palette.card, palette.elevated],
              ),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.asset(
                    'assets/images/app_icon.png',
                    width: 52,
                    height: 52,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppConfig.appDisplayName,
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'v${AppConfig.appVersion} · Screen studio',
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          Text('CAPTURE', style: AppDesign.sectionLabel(palette.textMuted)),
          const SizedBox(height: 10),
          _SettingsGroup(
            children: [
              _SettingsRow(
                icon: Icons.timer_outlined,
                title: 'Countdown',
                value: countdownLabel,
                onTap: _pickCountdown,
              ),
              _SettingsDivider(),
              _SettingsSwitchRow(
                icon: Icons.visibility_outlined,
                title: 'Privacy prompt',
                subtitle: 'Optional review after save',
                value: _privacyPrompt,
                onChanged: (value) async {
                  setState(() => _privacyPrompt = value);
                  await RecordingPreferenceService.savePostRecordPrivacyPrompt(
                    value,
                  );
                },
              ),
              _SettingsDivider(),
              _SettingsRow(
                icon: Icons.dark_mode_outlined,
                title: 'Appearance',
                value: 'Theme',
                onTap: () => showAppearanceSheet(context),
              ),
              _SettingsDivider(),
              _SettingsRow(
                icon: Icons.help_outline_rounded,
                title: 'Recording guide',
                onTap: () => showRecordingHelpDialog(
                  context,
                  isSimulator: _isSimulator,
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Text('ACCESS', style: AppDesign.sectionLabel(palette.textMuted)),
          const SizedBox(height: 10),
          _SettingsGroup(
            children: [
              _SettingsRow(
                icon: Icons.photo_library_outlined,
                title: 'Photos access',
                value: 'Required to save',
                onTap: () async {
                  final access = await PhotosPermissionService.ensureAccess();
                  if (!mounted) return;
                  if (access.hasAccess) {
                    _showMessage(
                      access == PhotosAccess.limited
                          ? 'Photos access is limited. You can expand the selection in Settings.'
                          : 'Photos access is allowed.',
                    );
                    if (access == PhotosAccess.limited) {
                      await PhotosPermissionService.presentLimitedLibraryPicker();
                    }
                  } else {
                    _showMessage(
                      'Photos access is off. Open Settings to allow it.',
                    );
                    await PhotosPermissionService.openSystemSettings();
                  }
                },
              ),
              _SettingsDivider(),
              _SettingsRow(
                icon: Icons.mic_none_rounded,
                title: 'Microphone access',
                value: 'For in-app voice',
                onTap: () async {
                  final granted =
                      await _replayKit.requestMicrophonePermission();
                  if (!mounted) return;
                  _showMessage(
                    granted
                        ? 'Microphone access is allowed.'
                        : 'Microphone access is off. Open Settings to allow it.',
                  );
                  if (!granted) {
                    await PhotosPermissionService.openSystemSettings();
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 22),
          Text('PRIVACY', style: AppDesign.sectionLabel(palette.textMuted)),
          const SizedBox(height: 10),
          _SettingsGroup(
            children: [
              _SettingsRow(
                icon: Icons.privacy_tip_outlined,
                title: 'Privacy policy',
                onTap: _showPrivacyPolicy,
              ),
              _SettingsDivider(),
              _SettingsRow(
                icon: Icons.verified_user_outlined,
                title: 'Data & ads',
                value: PrivacyAudit.tracksUsers ? 'Tracking' : 'No tracking',
                onTap: _showPrivacyAudit,
              ),
            ],
          ),
          const SizedBox(height: 22),
          Text('SUPPORT', style: AppDesign.sectionLabel(palette.textMuted)),
          const SizedBox(height: 10),
          _SettingsGroup(
            children: [
              if (AppConfig.showRateApp) ...[
                _SettingsRow(
                  icon: Icons.star_outline_rounded,
                  title: 'Rate on the App Store',
                  onTap: () => _openUrl(AppConfig.appStoreReviewUrl!),
                ),
                _SettingsDivider(),
              ],
              _SettingsRow(
                icon: Icons.mail_outline_rounded,
                title: 'Contact support',
                value: AppConfig.supportEmail,
                onTap: () => _openUrl(AppConfig.supportEmailUrl),
              ),
              _SettingsDivider(),
              _SettingsRow(
                icon: Icons.language_outlined,
                title: 'Help center',
                onTap: () => _openUrl(AppConfig.supportUrl),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            ProductCopy.settingsFooter,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, height: 1.4, color: palette.textMuted),
          ),
        ],
      ),
    );
  }
}

class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: palette.divider),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }
}

class _SettingsDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 1,
      thickness: 1,
      indent: 56,
      color: context.palette.divider,
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.title,
    this.value,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String? value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: palette.accentSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 18, color: palette.accent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: palette.textPrimary,
                ),
              ),
            ),
            if (value != null) ...[
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  value!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontSize: 13,
                    color: palette.textSecondary,
                  ),
                ),
              ),
            ],
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, color: palette.textMuted),
          ],
        ),
      ),
    );
  }
}

class _SettingsSwitchRow extends StatelessWidget {
  const _SettingsSwitchRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: palette.accentSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 18, color: palette.accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Switch.adaptive(
            value: value,
            activeThumbColor: palette.accent,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
