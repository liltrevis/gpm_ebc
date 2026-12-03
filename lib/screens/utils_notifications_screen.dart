import 'package:flutter/material.dart';

/// Écran des autres notifications utiles.
class UtilsNotificationsScreen extends StatefulWidget {
  const UtilsNotificationsScreen({super.key});

  @override
  State<UtilsNotificationsScreen> createState() => _UtilsNotificationsScreenState();
}

class _UtilsNotificationsScreenState extends State<UtilsNotificationsScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Autres notifications'),
        automaticallyImplyLeading: true,
        leading: BackButton(onPressed: () => Navigator.maybePop(context)),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => Navigator.maybePop(context),
                icon: const Icon(Icons.arrow_back),
                label: const Text('Retour'),
              ),
            ),
            const SizedBox(height: 8),
            const Text('Autres notifications utiles'),
          ],
        ),
      ),
    );
  }
}
