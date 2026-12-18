import 'package:material_ui/material_ui.dart';

/// Membingkai konten layar dengan lebar maksimum yang bersih & terpusat
/// agar tampilan di iPad/Tablet/Desktop tetap proporsional seperti aplikasi iOS/iPadOS.
class IosContentFrame extends StatelessWidget {
  const IosContentFrame({
    super.key,
    required this.child,
    this.maxWidth = 920,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}
