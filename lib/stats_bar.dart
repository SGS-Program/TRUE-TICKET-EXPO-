import 'package:flutter/material.dart';

class StatsBar extends StatelessWidget {
  const StatsBar({super.key});

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isTablet = screenWidth > 600;

    // Use Row on wider screens (tablets/desktops) and Column on mobile for responsiveness
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: isTablet
          ? Row(
              children: [
                Expanded(
                  child: _buildStatTile(
                    icon: Icons.person_add_alt_1_rounded,
                    label: 'Total Registrations',
                    value: '1,284',
                  ),
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: _buildStatTile(
                    icon: Icons.group_rounded,
                    label: 'Visitors Today',
                    value: '126',
                  ),
                ),
              ],
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildStatTile(
                  icon: Icons.person_add_alt_1_rounded,
                  label: 'Total Registrations',
                  value: '1,284',
                ),
                const SizedBox(height: 12),
                _buildStatTile(
                  icon: Icons.group_rounded,
                  label: 'Visitors Today',
                  value: '126',
                ),
              ],
            ),
    );
  }

  Widget _buildStatTile({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(icon, size: 22, color: const Color(0xFF0D47A1)),
          const SizedBox(width: 12),
          Text(
            label,
            style: TextStyle(
              color: Colors.grey.shade600,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
          const Spacer(),
          Text(
            value,
            style: const TextStyle(
              color: Colors.black,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
