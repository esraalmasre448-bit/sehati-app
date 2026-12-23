import 'package:flutter/material.dart';

class SpecialtyFilterChips extends StatelessWidget {
  const SpecialtyFilterChips({super.key, required this.selected, required this.onSelected});

  final String selected;
  final ValueChanged<String> onSelected;

  static const filters = <(String, String)>[
    ('جميع التخصصات', 'all'),
    ('الأكثر طلباً', 'popular'),
    ('الأقرب إليك', 'nearby'),
    ('الأطفال', 'children'),
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? const Color(0xff20c9ff) : const Color(0xff6c3fc5);
    final surface = isDark ? const Color(0xff0b1530) : Colors.white;
    final textColor = isDark ? const Color(0xffdce7ff) : const Color(0xff5d5270);
    final border = isDark ? const Color(0xff263c78) : const Color(0xffe5def1);
    return SizedBox(
      height: 42,
      child: ListView(
        scrollDirection: Axis.horizontal,
        reverse: true,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        children: filters.map((filter) {
          final isSelected = selected == filter.$2;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: ChoiceChip(
              label: Text(filter.$1),
              selected: isSelected,
              onSelected: (_) => onSelected(filter.$2),
              selectedColor: accent,
              backgroundColor: surface,
              labelStyle: TextStyle(
                color: isSelected ? (isDark ? const Color(0xff050b20) : Colors.white) : textColor,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
              side: BorderSide(color: isSelected ? accent : border),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
              showCheckmark: false,
            ),
          );
        }).toList(),
      ),
    );
  }
}
