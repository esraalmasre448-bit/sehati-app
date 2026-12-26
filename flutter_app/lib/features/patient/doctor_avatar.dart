import 'dart:convert';
import 'package:flutter/material.dart';

/// Displays the public doctor photo returned by the authenticated directory API.
/// The legacy app stores bounded image bytes as base64; HTTPS URLs are also accepted
/// for compatibility with records created by earlier storage-backed flows.
class DoctorAvatar extends StatelessWidget {
  const DoctorAvatar({
    super.key,
    required this.photo,
    required this.name,
    this.radius = 28,
    this.backgroundColor,
    this.iconColor,
  });

  final String? photo;
  final String name;
  final double radius;
  final Color? backgroundColor;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final value = photo?.trim() ?? '';
    final fallback = CircleAvatar(
      radius: radius,
      backgroundColor: backgroundColor,
      child: Icon(Icons.medical_services_outlined, color: iconColor),
    );

    if (value.isEmpty) return fallback;

    final uri = Uri.tryParse(value);
    if (uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.isNotEmpty) {
      return CircleAvatar(
        radius: radius,
        backgroundColor: backgroundColor,
        child: ClipOval(
          child: Image.network(
            value,
            width: radius * 2,
            height: radius * 2,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Icon(
              Icons.medical_services_outlined,
              color: iconColor,
            ),
          ),
        ),
      );
    }

    try {
      final bytes = base64Decode(value);
      if (bytes.isEmpty) return fallback;
      return CircleAvatar(
        radius: radius,
        backgroundColor: backgroundColor,
        child: ClipOval(
          child: Image.memory(
            bytes,
            width: radius * 2,
            height: radius * 2,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Icon(
              Icons.medical_services_outlined,
              color: iconColor,
            ),
          ),
        ),
      );
    } catch (_) {
      return fallback;
    }
  }
}
