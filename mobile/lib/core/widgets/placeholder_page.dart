import 'package:flutter/material.dart';

/// Penanda rute yang layarnya belum dibangun.
class PlaceholderPage extends StatelessWidget {
  const PlaceholderPage(this.title, {super.key});
  final String title;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: const Center(child: Text('Segera hadir')),
  );
}
