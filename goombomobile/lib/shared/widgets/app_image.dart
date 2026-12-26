import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/config/app_environment.dart';
import '../../core/config/app_theme.dart';

/// Affiche une photo quelle que soit son origine :
/// - `asset:…` : image embarquée (mode démonstration) ;
/// - `file:…` : fichier de l'appareil (photo choisie, pas encore en ligne) ;
/// - sinon : chemin de média de l'API, préfixé par son origine.
///
/// Sans réseau ou sans photo, un fond neutre avec une icône.
class AppImage extends StatelessWidget {
  const AppImage({
    super.key,
    required this.url,
    this.fit = BoxFit.cover,
    this.icon = Icons.handyman_outlined,
    this.fallback,
  });

  final String? url;
  final BoxFit fit;
  final IconData icon;

  /// Affiché à la place de l'icône quand la photo manque ou ne se charge
  /// pas (l'image de la catégorie d'un bara, par exemple).
  final Widget? fallback;

  @override
  Widget build(BuildContext context) {
    final placeholder = fallback ??
        ColoredBox(
          color: AppColors.successBg,
          child: Center(child: Icon(icon, color: AppColors.primary, size: 28)),
        );
    final value = url;
    if (value == null || value.isEmpty) return placeholder;
    if (value.startsWith('asset:')) {
      return Image.asset(
        value.substring(6),
        fit: fit,
        errorBuilder: (_, __, ___) => placeholder,
      );
    }
    if (value.startsWith('file:')) {
      return Image.file(
        File(value.substring(5)),
        fit: fit,
        errorBuilder: (_, __, ___) => placeholder,
      );
    }
    return Image.network(
      AppEnvironment.mediaUrl(value),
      fit: fit,
      errorBuilder: (_, __, ___) => placeholder,
      loadingBuilder: (context, child, progress) =>
          progress == null ? child : placeholder,
    );
  }
}

/// Photo ronde d'un membre, ou ses initiales.
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.name,
    this.photoUrl,
    this.radius = 22,
  });

  final String name;
  final String? photoUrl;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .take(2)
        .map((p) => p.isEmpty ? '' : p[0].toUpperCase())
        .join();
    final hasPhoto = photoUrl != null && photoUrl!.isNotEmpty;
    return ClipOval(
      child: SizedBox(
        width: radius * 2,
        height: radius * 2,
        child: hasPhoto
            ? AppImage(url: photoUrl, icon: Icons.person_outline_rounded)
            : ColoredBox(
                color: AppColors.primary,
                child: Center(
                  child: Text(
                    initials,
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: radius * 0.72,
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}
