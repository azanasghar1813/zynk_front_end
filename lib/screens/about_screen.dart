import 'package:flutter/material.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('About Zynk'), backgroundColor: Colors.transparent, elevation: 0),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(colors: [Color(0xFF0B1020), Color(0xFF0F1724)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Center(child: Image.asset('assets/images/logo.png', height: 96, errorBuilder: (c, _, __) => const Icon(Icons.adb_rounded, size: 96, color: Colors.white24))),
                const SizedBox(height: 14),
                Text('Zynk — A creative 3D design studio', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                Text(
                  'Zynk is a modern 3D editor designed for creators, artists and professionals. Built with a focus on performance, collaboration and export flexibility, Zynk helps you bring ideas to life quickly and beautifully.\n\n'
                      'Features\n'
                      '- Intuitive workspace and snapping\n'
                      '- Import/Export to common 3D formats\n'
                      '- Cloud sync, project management and profiles\n'
                      '- Extensible tools and templates\n\n'
                      'Developer Info\n'
                      'Zynk Team\n\n'

                      'Members:\n'
                      'Azan Asghar\n'
                      'Muhammad Arqam\n'
                      'Abdul Quddos\n\n'

                      'License\n'
                      'Copyright © Zynk App 2025\n\n'
                      'Contact\n'
                      'zynk3d@gmail.com\n\n'
                      'Thank you for using Zynk — if you have feedback, feature requests or bugs to report, please contact support.',
                  style: TextStyle(color: Colors.white.withOpacity(.85), height: 1.4),
                ),
                const SizedBox(height: 24),
                ElevatedButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}