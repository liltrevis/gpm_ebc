import 'package:flutter/material.dart';

/// Écran de confirmation des délais écoulés.
class DelayConfirmationScreen extends StatefulWidget {
  const DelayConfirmationScreen({super.key});

  @override
  State<DelayConfirmationScreen> createState() => _DelayConfirmationScreenState();
}

class _DelayConfirmationScreenState extends State<DelayConfirmationScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Confirmation des délais'),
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
            const Text('Confirmation des délais écoulés'),
          ],
        ),
      ),
    );
  }
}
