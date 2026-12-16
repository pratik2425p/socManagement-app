import 'package:flutter/material.dart';
import 'package:society_client/society_client.dart';

/// Navigation items and role display helpers for HomeScreen shell
class HomeNavConfig {
  static String getRoleLabel(UserRole role) {
    switch (role) {
      case UserRole.resident:
        return 'Resident';
      case UserRole.guard:
        return 'Security';
      case UserRole.chairman:
        return 'Chairman';
      case UserRole.committee:
        return 'Committee';
      case UserRole.accountant:
        return 'Accountant';
      case UserRole.admin:
        return 'Admin';
    }
  }

  static List<BottomNavigationBarItem> getCaNavItems() {
    return const [
      BottomNavigationBarItem(icon: Icon(Icons.assessment_outlined), activeIcon: Icon(Icons.assessment_rounded), label: 'CA Reports'),
      BottomNavigationBarItem(icon: Icon(Icons.menu_book_outlined), activeIcon: Icon(Icons.menu_book_rounded), label: 'Ledger'),
    ];
  }

  /// Every item here must map to a distinct screen in `HomeScreen._buildBodyForRole`.
  /// Roles with a single screen return one item, and the bottom bar is hidden.
  static List<BottomNavigationBarItem> getNavItemsForRole(UserRole role) {
    switch (role) {
      case UserRole.resident:
        return const [
          BottomNavigationBarItem(icon: Icon(Icons.home_outlined), activeIcon: Icon(Icons.home_rounded), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(Icons.event_outlined), activeIcon: Icon(Icons.event_rounded), label: 'Bookings'),
          BottomNavigationBarItem(icon: Icon(Icons.how_to_vote_outlined), activeIcon: Icon(Icons.how_to_vote_rounded), label: 'Polls'),
          BottomNavigationBarItem(icon: Icon(Icons.description_outlined), activeIcon: Icon(Icons.description_rounded), label: 'Documents'),
        ];

      case UserRole.chairman:
        return const [
          BottomNavigationBarItem(icon: Icon(Icons.home_outlined), activeIcon: Icon(Icons.home_rounded), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(Icons.groups_outlined), activeIcon: Icon(Icons.groups_rounded), label: 'Committee'),
          BottomNavigationBarItem(icon: Icon(Icons.how_to_vote_outlined), activeIcon: Icon(Icons.how_to_vote_rounded), label: 'Polls'),
          BottomNavigationBarItem(icon: Icon(Icons.description_outlined), activeIcon: Icon(Icons.description_rounded), label: 'Documents'),
        ];

      case UserRole.committee:
        return const [
          BottomNavigationBarItem(icon: Icon(Icons.home_outlined), activeIcon: Icon(Icons.home_rounded), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(Icons.apartment_outlined), activeIcon: Icon(Icons.apartment_rounded), label: 'My Flat'),
          BottomNavigationBarItem(icon: Icon(Icons.how_to_vote_outlined), activeIcon: Icon(Icons.how_to_vote_rounded), label: 'Polls'),
          BottomNavigationBarItem(icon: Icon(Icons.description_outlined), activeIcon: Icon(Icons.description_rounded), label: 'Documents'),
        ];

      case UserRole.guard:
        return const [
          BottomNavigationBarItem(icon: Icon(Icons.shield_outlined), label: 'Gate'),
        ];

      case UserRole.accountant:
        return const [
          BottomNavigationBarItem(icon: Icon(Icons.home_outlined), activeIcon: Icon(Icons.home_rounded), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(Icons.menu_book_outlined), activeIcon: Icon(Icons.menu_book_rounded), label: 'Ledger'),
        ];

      case UserRole.admin:
        return const [
          BottomNavigationBarItem(icon: Icon(Icons.home_outlined), activeIcon: Icon(Icons.home_rounded), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(Icons.apartment_outlined), activeIcon: Icon(Icons.apartment_rounded), label: 'Societies'),
        ];
    }
  }
}
