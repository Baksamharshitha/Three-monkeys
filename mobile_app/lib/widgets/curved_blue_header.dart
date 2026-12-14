import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Shared quadratic-bezier bottom clipper for Royal Navy -> Royal Blue headers.
class TopBlueCurveClipper extends CustomClipper<Path> {
  final double curveDepthFactor;

  const TopBlueCurveClipper({this.curveDepthFactor = 0.76});

  @override
  Path getClip(Size size) {
    final path = Path()
      ..lineTo(0, size.height * curveDepthFactor)
      ..quadraticBezierTo(
        size.width * 0.50,
        size.height * 1.06,
        size.width,
        size.height * curveDepthFactor,
      )
      ..lineTo(size.width, 0)
      ..close();
    return path;
  }

  @override
  bool shouldReclip(covariant TopBlueCurveClipper oldClipper) =>
      oldClipper.curveDepthFactor != curveDepthFactor;
}

/// Reusable Royal Blue curved top banner matching the Detail screen style.
class CurvedBlueHeader extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double curveDepthFactor;

  const CurvedBlueHeader({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(22, 16, 22, 40),
    this.curveDepthFactor = 0.76,
  });

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.of(context).padding.top;
    final resolved = padding.resolve(TextDirection.ltr);

    return ClipPath(
      clipper: TopBlueCurveClipper(curveDepthFactor: curveDepthFactor),
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.fromLTRB(
          resolved.left,
          topPad + resolved.top,
          resolved.right,
          resolved.bottom,
        ),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF041530),
              AppColors.navyDeep,
              AppColors.royalBlue,
            ],
          ),
        ),
        child: child,
      ),
    );
  }
}

/// Returns appropriate zoom scale so studio brass thali photos fill their circular frame edge-to-edge.
double dishCircleFillScale(String assetPath) {
  if (assetPath.contains('fish') || assetPath.contains('eggs')) {
    return 1.06;
  }
  return 1.34;
}
