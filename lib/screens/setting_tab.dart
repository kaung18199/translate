import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class SettingsTab extends StatefulWidget {
  const SettingsTab({super.key});

  @override
  State<SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<SettingsTab> {
  String _selectedLanguage = 'English';
  bool _autoTranslate = true;
  bool _saveHistory = true;
  bool _soundEnabled = false;
  bool _vibrationEnabled = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Text(
                'Settings',
                style: GoogleFonts.poppins(
                  fontSize: 32,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Customize your experience',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                  color: Colors.white.withOpacity(0.5),
                  letterSpacing: 0.2,
                ),
              ),

              const SizedBox(height: 32),

              // Language Section
              _buildSectionHeader('Language'),
              const SizedBox(height: 12),
              _buildSettingCard(
                child: Column(
                  children: [
                    _buildLanguageOption('English', '🇺🇸'),
                    _buildDivider(),
                    _buildLanguageOption('မြန်မာ', '🇲🇲'),
                    _buildDivider(),
                    _buildLanguageOption('中文', '🇨🇳'),
                    _buildDivider(),
                    _buildLanguageOption('日本語', '🇯🇵'),
                    _buildDivider(),
                    _buildLanguageOption('한국어', '🇰🇷'),
                  ],
                ),
              ),

              const SizedBox(height: 32),

              // Translation Settings
              _buildSectionHeader('Translation'),
              const SizedBox(height: 12),
              _buildSettingCard(
                child: Column(
                  children: [
                    _buildToggleSetting(
                      icon: Icons.translate,
                      title: 'Auto Translate',
                      subtitle: 'Translate immediately after capture',
                      value: _autoTranslate,
                      onChanged: (value) {
                        setState(() => _autoTranslate = value);
                      },
                    ),
                    _buildDivider(),
                    _buildToggleSetting(
                      icon: Icons.history,
                      title: 'Save History',
                      subtitle: 'Keep translation history',
                      value: _saveHistory,
                      onChanged: (value) {
                        setState(() => _saveHistory = value);
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 32),

              // Notifications & Feedback
              _buildSectionHeader('Notifications & Feedback'),
              const SizedBox(height: 12),
              _buildSettingCard(
                child: Column(
                  children: [
                    _buildToggleSetting(
                      icon: Icons.volume_up_outlined,
                      title: 'Sound',
                      subtitle: 'Play sound on actions',
                      value: _soundEnabled,
                      onChanged: (value) {
                        setState(() => _soundEnabled = value);
                      },
                    ),
                    _buildDivider(),
                    _buildToggleSetting(
                      icon: Icons.vibration,
                      title: 'Vibration',
                      subtitle: 'Vibrate on actions',
                      value: _vibrationEnabled,
                      onChanged: (value) {
                        setState(() => _vibrationEnabled = value);
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 32),

              // About
              _buildSectionHeader('About'),
              const SizedBox(height: 12),
              _buildSettingCard(
                child: Column(
                  children: [
                    _buildNavigationSetting(
                      icon: Icons.info_outline,
                      title: 'About MTrans',
                      onTap: () {},
                    ),
                    _buildDivider(),
                    _buildNavigationSetting(
                      icon: Icons.privacy_tip_outlined,
                      title: 'Privacy Policy',
                      onTap: () {},
                    ),
                    _buildDivider(),
                    _buildNavigationSetting(
                      icon: Icons.description_outlined,
                      title: 'Terms of Service',
                      onTap: () {},
                    ),
                    _buildDivider(),
                    _buildNavigationSetting(
                      icon: Icons.star_outline,
                      title: 'Rate Us',
                      onTap: () {},
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 32),

              // Version
              Center(
                child: Column(
                  children: [
                    Text(
                      'Version 1.0.0',
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                        color: Colors.white.withOpacity(0.4),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '© 2024 MTrans. All rights reserved.',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                        color: Colors.white.withOpacity(0.3),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: GoogleFonts.poppins(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: Colors.white,
        letterSpacing: -0.3,
      ),
    );
  }

  Widget _buildSettingCard({required Widget child}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.white.withOpacity(0.1),
        ),
      ),
      child: child,
    );
  }

  Widget _buildLanguageOption(String language, String flag) {
    final isSelected = _selectedLanguage == language;

    return InkWell(
      onTap: () {
        setState(() => _selectedLanguage = language);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Row(
          children: [
            Text(
              flag,
              style: const TextStyle(fontSize: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                language,
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: Colors.white,
                ),
              ),
            ),
            if (isSelected)
              const Icon(
                Icons.check_circle,
                color: Colors.white,
                size: 22,
              )
            else
              Icon(
                Icons.circle_outlined,
                color: Colors.white.withOpacity(0.3),
                size: 22,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildToggleSetting({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              icon,
              color: Colors.white,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                    color: Colors.white.withOpacity(0.5),
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeColor: Colors.white,
            activeTrackColor: Colors.white.withOpacity(0.3),
            inactiveThumbColor: Colors.white.withOpacity(0.5),
            inactiveTrackColor: Colors.white.withOpacity(0.1),
          ),
        ],
      ),
    );
  }

  Widget _buildNavigationSetting({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Row(
          children: [
            Icon(
              icon,
              color: Colors.white.withOpacity(0.7),
              size: 22,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: Colors.white,
                ),
              ),
            ),
            Icon(
              Icons.chevron_right,
              color: Colors.white.withOpacity(0.3),
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDivider() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        height: 1,
        color: Colors.white.withOpacity(0.05),
      ),
    );
  }
}
