import 'package:flutter/material.dart';
class PlaceholderPage extends StatelessWidget {
  final String title;
  const PlaceholderPage(this.title, {super.key});
  @override
  Widget build(BuildContext context) => Center(child: Text('$title — coming in Phase 3–5',
      style: Theme.of(context).textTheme.titleMedium));
}
