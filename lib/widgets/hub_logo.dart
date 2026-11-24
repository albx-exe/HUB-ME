import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';

/// Simbolo di Hub-ME: una bussola su un segnaposto.
class HubLogo extends StatelessWidget {
  const HubLogo({super.key, this.size = 88});

  final double size;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(size * 0.28),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Icon(Icons.explore, size: size * 0.62, color: AppColors.strait),
            Positioned(
              right: size * 0.14,
              top: size * 0.14,
              child: CircleAvatar(
                radius: size * 0.08,
                backgroundColor: AppColors.citrus,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
