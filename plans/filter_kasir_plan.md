# Plan: Hide Filter Data for Kasir Role in Laporan Per Shift

## Task Summary
Hide filter data section (Kasir and Lokasi filters) in laporan penjualan per shift for users with "kasir" role. Only admin and superadmin roles should see the filter options.

## Current Analysis

### File to Modify
- [`laporan_perShift_content.dart`](lib/screens/content/laporan/laporan_perShift_content.dart:1)

### Filter Components to Hide (for Kasir)
1. **Filter Card Section** (lines 1912-1919):
   - Toggle "Filter Kasir / Staff" 
   - Toggle "Filter Lokasi"
   - Both dropdown menus (Kasir and Lokasi)

### User Role Structure
- From [`AuthBloc`](lib/bloc/auth/auth_bloc.dart:1) → [`AuthAuthenticated`](lib/bloc/auth/auth_state.dart:16) state
- Access via: `context.read<AuthBloc>().state.user.role.name`
- Role names: "admin", "superadmin", "kasir" (case-insensitive)

## Implementation Plan

### Step 1: Add Helper Method
Create a method to check if current user is admin or superadmin:

```dart
bool _isAdminOrSuperadmin() {
  try {
    final authState = context.read<AuthBloc>().state;
    if (authState is AuthAuthenticated) {
      final roleName = authState.user.role.name.toLowerCase();
      return roleName.contains('admin') || roleName.contains('superadmin');
    }
  } catch (_) {}
  return false;
}
```

### Step 2: Modify Filter Card Visibility
Wrap the filter card with conditional visibility:

```dart
// In build() method, around line 1912
if (_isAdminOrSuperadmin()) // Show filter card
  _buildCard(
    title: 'Filter Data',
    ...
  )
```

### Step 3: Alternative - Keep Card but Hide Toggles
If we want to show the card but hide just the toggles for kasir:

```dart
Widget filterCardContent() {
  if (!_isAdminOrSuperadmin()) {
    return Container(
      padding: EdgeInsets.all(12),
      child: Text(
        'Filter tidak tersedia untuk kasir',
        style: TextStyle(color: Colors.grey),
      ),
    );
  }
  // Original filter content
}
```

## Recommendation
Based on user requirement "filter data hidden kan saja", the recommendation is **Step 2** - hide the entire Filter Data card for kasir role, showing it only for admin and superadmin.

## Other Reports to Consider
The following similar reports may need the same treatment:
- [`laporan_penjualan_content.dart`](lib/screens/content/laporan/laporan_penjualan_content.dart) - Laporan Penjualan
- [`laporan_perKasir_content.dart`](lib/screens/content/laporan/laporan_perKasir_content.dart) - Laporan per Kasir
- [`laporan_rekap_content.dart`](lib/screens/content/laporan/laporan_rekap_content.dart) - Laporan Rekap
