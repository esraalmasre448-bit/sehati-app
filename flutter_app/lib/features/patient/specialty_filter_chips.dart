import 'package:flutter/material.dart';

class SpecialtyFilterChips extends StatelessWidget {
  const SpecialtyFilterChips({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final String selected;
  final ValueChanged<String> onSelected;

  static const filters = <(String, String)>[
    ('جميع التخصصات', 'all'),
    ('الأكثر طلباً', 'popular'),
    ('الأقرب إليك', 'nearby'),
    ('الأطفال', 'children'),
  ];

  @override
  Widget build(BuildContext context) => SizedBox(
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
            selectedColor: const Color(0xff6c3fc5),
            backgroundColor: Colors.white,
            labelStyle: TextStyle(
              color: isSelected ? Colors.white : const Color(0xff5d5270),
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
            side: BorderSide(
              color: isSelected
                  ? const Color(0xff6c3fc5)
                  : const Color(0xffe5def1),
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            showCheckmark: false,
          ),
        );
      }).toList(),
    ),
  );
}
