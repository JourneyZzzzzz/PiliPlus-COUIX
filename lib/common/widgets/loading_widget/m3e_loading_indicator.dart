import 'package:PiliPlus/glasmio/glasmio.dart';
import 'package:material_ui/material_ui.dart';

class M3ELoadingIndicator extends StatelessWidget {
  const M3ELoadingIndicator({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.all(14.0),
      child: GlasmioActivityIndicator(radius: 13.0),
    );
  }
}
