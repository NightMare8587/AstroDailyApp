import 'package:flutter/material.dart';

class DhruvAvatar extends StatelessWidget {
  const DhruvAvatar({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
    'android/app/src/main/res/drawable-nodpi/dhruv_avatar.png',
    width: size,
    height: size,
    excludeFromSemantics: true,
  );
}
