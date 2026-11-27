import 'package:flutter/material.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('About & Developer Info', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: const Color(0xFF1E1B4B), // Deep Indigo
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          children: [
            // App Branding Hero with Xerse Logo & Icon
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF1E1B4B), Color(0xFF312E81), Color(0xFF4338CA)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF4338CA).withValues(alpha: 0.35),
                    blurRadius: 16,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                children: [
                  const SizedBox(height: 8),
                  // Only no-background Xerse logo
                  Image.asset(
                    'assets/images/xerse_logo.png',
                    height: 42,
                    color: Colors.white,
                    fit: BoxFit.contain,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Bank Manager',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.2,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'v2.0.0 • In-App Spreadsheet & Local Export',
                      style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(height: 6),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Developer Card
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF4338CA), Color(0xFF6366F1)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF4338CA).withValues(alpha: 0.3),
                                blurRadius: 8,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: const Center(
                            child: Text(
                              'TY',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 20,
                                letterSpacing: 1,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Flexible(
                                    child: Text(
                                      'Tauseef Yusufzai',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 18,
                                        color: Color(0xFF1E1B4B),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Icon(Icons.verified, color: Colors.blue.shade600, size: 18),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Creator & Lead Developer',
                                style: TextStyle(
                                  color: Colors.grey.shade600,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 28),
                    const Text(
                      'About the Application',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF1E1B4B)),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Xerse Bank Manager was designed and developed by Tauseef Yusufzai to provide automated, private, and instantaneous expense tracking directly on your Android phone.\n\nUnlike traditional trackers that require tedious Google Drive setup or complex cloud permissions, Xerse generates full spreadsheets locally on your device with one-tap export (.CSV) so anyone can use it immediately without setup.',
                      style: TextStyle(color: Colors.grey.shade700, fontSize: 13, height: 1.5),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _buildTag('Local Spreadsheet'),
                        _buildTag('CSV / Excel Export'),
                        _buildTag('Zero Setup Needed'),
                        _buildTag('Real-Time SMS Alert'),
                        _buildTag('100% On-Device Privacy'),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Feature Highlights
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Key Architecture Features',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF1E1B4B)),
                    ),
                    const SizedBox(height: 16),
                    _buildFeatureRow(
                      icon: Icons.table_chart_rounded,
                      color: const Color(0xFF10B981),
                      title: 'Built-In Spreadsheet Engine',
                      subtitle: 'View your complete transaction ledger as a spreadsheet grid directly inside the app.',
                    ),
                    const SizedBox(height: 14),
                    _buildFeatureRow(
                      icon: Icons.file_upload_outlined,
                      color: const Color(0xFF3B82F6),
                      title: 'One-Tap CSV / Excel Export',
                      subtitle: 'Export and share spreadsheets to WhatsApp, Email, Drive, or local storage.',
                    ),
                    const SizedBox(height: 14),
                    _buildFeatureRow(
                      icon: Icons.flash_on_rounded,
                      color: Colors.amber.shade700,
                      title: 'Automatic SMS Detection',
                      subtitle: 'Interprets bank SMS instantly when money is debited or credited.',
                    ),
                    const SizedBox(height: 14),
                    _buildFeatureRow(
                      icon: Icons.account_balance_rounded,
                      color: Colors.indigo,
                      title: 'Multi-Bank Isolation',
                      subtitle: 'Tracks Axis Bank, ICICI Bank, Punjab National Bank, HDFC, SBI separately.',
                    ),
                    const SizedBox(height: 14),
                    _buildFeatureRow(
                      icon: Icons.offline_pin_rounded,
                      color: Colors.teal,
                      title: '100% Offline & Private',
                      subtitle: 'Zero cloud dependencies. Everything runs locally on your device without Google Drive setup.',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Footer
            const Text(
              'Xerse Bank Manager • Crafted with precision by Tauseef Yusufzai',
              style: TextStyle(fontSize: 11, color: Color(0xFF94A3B8), fontWeight: FontWeight.w500),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildTag(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFEEF2FF),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Color(0xFF4338CA),
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildFeatureRow({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF1E1B4B)),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(color: Colors.grey.shade600, fontSize: 12, height: 1.3),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
