import 'package:flutter/material.dart';

class TutorialScreen extends StatelessWidget {
  const TutorialScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tutorial & Help'), backgroundColor: Colors.transparent, elevation: 0),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(colors: [Color(0xFF0B1020), Color(0xFF0F1724)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Quick Start', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              Text('1) Create a new project: Tap "New Project" to open a blank workspace.\n\n'
                  '2) Import assets: Use "Open from Device" to import models and textures from your phone.\n\n'
                  '3) Canvas & snapping: Use the Canvas settings to toggle grid, snapping and rulers for precision.\n\n'
                  '4) Export: Use "Gallery" to find your saved projects and export them in available formats.\n\n'
                  '5) Account: Open the side menu (tap your profile avatar) to edit your profile, switch accounts, or logout.\n\n'
                  'Tips & Tricks\n'
                  '- Use Snap to Grid and Snap to Centers for fast alignment.\n'
                  '- Save projects frequently and use cloud sync to avoid data loss.\n'
                  '- For advanced exports, check the import/export settings in Settings.\n\n'
                  'If you need more help, contact support@zynk.app.',
                  style: TextStyle(color: Colors.white.withOpacity(.9), height: 1.45)),
              const SizedBox(height: 24),
              ElevatedButton(onPressed: () => Navigator.pop(context), child: const Text('Done')),
            ]),
          ),
        ),
      ),
    );
  }
}