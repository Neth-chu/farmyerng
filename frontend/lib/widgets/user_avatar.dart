import 'package:flutter/material.dart';

import '../data/auth_session.dart';
import '../theme/brand.dart';

/// Profile picture, or the person's initials when there is none.
class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, required this.user, this.size = 48});

  final AuthUser? user;
  final double size;

  @override
  Widget build(BuildContext context) {
    final initials = Center(
      child: Text(
        user?.initials ?? '?',
        style: TextStyle(
          fontSize: size * 0.34,
          fontWeight: FontWeight.w700,
          color: SellerColors.greenText,
        ),
      ),
    );
    final avatar = user?.avatar;
    return Semantics(
      image: true,
      label: user == null ? 'Profile' : '${user!.name} profile picture',
      child: ClipOval(
        child: Container(
          width: size,
          height: size,
          color: SellerColors.softGreen,
          child: avatar == null
              ? initials
              : Image.network(
                  avatar,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => initials,
                ),
        ),
      ),
    );
  }
}
