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

  Widget _fallbackContent() {
    final label = name.trim();
    if (label.isEmpty) {
      return Icon(Icons.medical_services_outlined, color: iconColor);
    }
    return Text(
      label.substring(0, 1),
      style: TextStyle(
        color: iconColor ?? Colors.white,
        fontWeight: FontWeight.bold,
        fontSize: radius * 0.8,
      ),
    );
  }

  Widget _fallback() => CircleAvatar(
        radius: radius,
        backgroundColor: backgroundColor,
        child: _fallbackContent(),
      );

  @override
  Widget build(BuildContext context) {
    final value = photo?.trim() ?? '';

    if (value.isEmpty) return _fallback();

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
            errorBuilder: (_, __, ___) => _fallbackContent(),
          ),
        ),
      );
    }

    try {
      final bytes = base64Decode(value);
      if (bytes.isEmpty) return _fallback();
      return CircleAvatar(
        radius: radius,
        backgroundColor: backgroundColor,
        child: ClipOval(
          child: Image.memory(
            bytes,
            width: radius * 2,
            height: radius * 2,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => _fallbackContent(),
          ),
        ),
      );
    } catch (_) {
      return _fallback();
    }
  }
}
