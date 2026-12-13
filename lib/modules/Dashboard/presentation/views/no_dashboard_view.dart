import 'package:flutter/material.dart';
import 'package:ocurithm/core/widgets/scaffold_style.dart';

/// For a user who may open none of the three dashboards (cycle 7).
class NoDashboardView extends StatelessWidget {
  const NoDashboardView({super.key});

  @override
  Widget build(BuildContext context) => CustomScaffold(
        title: 'Home',
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(32),
            child: Text('You have no dashboard. Use the menu to open a page.',
                textAlign: TextAlign.center),
          ),
        ),
      );
}
