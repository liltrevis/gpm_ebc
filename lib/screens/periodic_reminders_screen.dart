import 'package:flutter/material.dart';

/// Écran des rappels activités et délais.
class PeriodicRemindersScreen extends StatefulWidget {
  const PeriodicRemindersScreen({super.key});

  @override
  State<PeriodicRemindersScreen> createState() => _PeriodicRemindersScreenState();
}

class _PeriodicRemindersScreenState extends State<PeriodicRemindersScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Rappels activités'),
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
            const Text('Rappels activités et délais'),
          ],
        ),
      ),
    );
  }
}
