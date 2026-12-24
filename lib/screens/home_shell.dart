import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../widgets/remote_image.dart';
import 'client_jobs_screen.dart';
import 'dashboard_screen.dart';
import 'friends_screen.dart';
import 'kyc_screen.dart';
import 'leaderboard_screen.dart';
import 'notifications_screen.dart';
import 'plans_screen.dart';
import 'privacy_policy_screen.dart';
import 'profile_screen.dart';
import 'referral_screen.dart';
import 'social_feed_screen.dart';
import 'submissions_screen.dart';
import 'support_screen.dart';
import 'tasks_screen.dart';
import 'wallet_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  final _titles = const [
    'Community Feed',
    'Friends & Live Chat',
    'Dashboard',
    'Available Tasks',
    'Subscriptions',
  ];

  void _openWalletPage([String? action]) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Wallet Ledger')),
          body: WalletScreen(initialAction: action),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final logoUrl = auth.appLogoUrl;
    final pages = [
      const SocialFeedScreen(embedded: true),
      const FriendsScreen(embedded: true),
      DashboardScreen(
        onOpenDeposit: () => _openWalletPage('deposit'),
        onOpenWithdraw: () => _openWalletPage('withdraw'),
        onOpenTasks: () => setState(() => _index = 3),
        onOpenPlans: () => setState(() => _index = 4),
      ),
      const TasksScreen(),
      const PlansScreen(),
    ];

    return Scaffold(
      endDrawer: _buildNavigationDrawer(context, auth),
      appBar: AppBar(
        title: (logoUrl != null && logoUrl.isNotEmpty && _index == 0)
            ? RemoteImage(
                logoUrl,
                height: 34,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => Text(auth.appName, overflow: TextOverflow.ellipsis),
              )
            : Text(
                _index == 0 ? auth.appName : _titles[_index],
                overflow: TextOverflow.ellipsis,
              ),
        actions: [
          IconButton(
            icon: const Icon(Icons.forum_outlined),
            tooltip: 'Community Feed & Chat',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SocialFeedScreen()),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.notifications_outlined),
            tooltip: 'Notifications',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const NotificationsScreen()),
            ),
          ),
          Builder(
            builder: (ctx) => IconButton(
              icon: const Icon(Icons.menu_rounded),
              tooltip: 'Open Menu',
              onPressed: () => Scaffold.of(ctx).openEndDrawer(),
            ),
          ),
        ],
      ),
      body: IndexedStack(
        index: _index,
        children: pages,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.forum_outlined), selectedIcon: Icon(Icons.forum), label: 'Feed'),
          NavigationDestination(icon: Icon(Icons.people_alt_outlined), selectedIcon: Icon(Icons.people_alt), label: 'Friends'),
          NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'Dashboard'),
          NavigationDestination(icon: Icon(Icons.assignment_outlined), selectedIcon: Icon(Icons.assignment), label: 'Tasks'),
          NavigationDestination(icon: Icon(Icons.card_membership_outlined), selectedIcon: Icon(Icons.card_membership), label: 'Subscription'),
        ],
      ),
    );
  }

  Widget _buildNavigationDrawer(BuildContext context, AuthProvider auth) {
    final user = auth.user;
    final name = user?['name']?.toString() ?? 'Member';
    final email = user?['email']?.toString() ?? '';
    final avatarUrl = user?['avatar_url'] as String?;
    final balFormatted = user?['wallet_balance_formatted']?.toString() ?? '৳${((user?['wallet_balance'] as num?) ?? 0).toStringAsFixed(2)}';

    void closeAnd(VoidCallback action) {
      Navigator.pop(context);
      action();
    }

    return Drawer(
      backgroundColor: Colors.white,
      child: Column(
        children: [
          // Dark Header with Avatar, Name + Blue Tick, Email & Balance
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(18, 48, 18, 18),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (avatarUrl != null && avatarUrl.isNotEmpty)
                      ClipOval(
                        child: RemoteImage(
                          avatarUrl,
                          width: 52,
                          height: 52,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => CircleAvatar(
                            radius: 26,
                            backgroundColor: const Color(0xFF059669),
                            child: Text(name.isNotEmpty ? name[0].toUpperCase() : 'U', style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                          ),
                        ),
                      )
                    else
                      CircleAvatar(
                        radius: 26,
                        backgroundColor: const Color(0xFF059669),
                        child: Text(name.isNotEmpty ? name[0].toUpperCase() : 'U', style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                      ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close, color: Colors.white70),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        name,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800),
                      ),
                    ),
                    if (auth.isKycVerified) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.lightBlueAccent.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(color: Colors.lightBlueAccent.withValues(alpha: 0.7)),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.verified, color: Colors.lightBlueAccent, size: 14),
                            SizedBox(width: 3),
                            Text('Verified', style: TextStyle(color: Colors.lightBlueAccent, fontSize: 10, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
                if (email.isNotEmpty)
                  Text(email, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFF059669).withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: const Color(0xFF34D399).withValues(alpha: 0.4)),
                  ),
                  child: Text('Wallet: $balFormatted', style: const TextStyle(color: Color(0xFF6EE7B7), fontSize: 12, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),

          // Menu Items
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
                _drawerItem(Icons.dashboard_outlined, 'Dashboard', const Color(0xFF0F172A), selected: _index == 2, onTap: () => closeAnd(() => setState(() => _index = 2))),
                _drawerItem(Icons.forum_outlined, 'Community Feed (Posts)', const Color(0xFF2563EB), selected: _index == 0, onTap: () => closeAnd(() => setState(() => _index = 0))),
                _drawerItem(Icons.people_alt_outlined, 'Friends & User Live Chat', const Color(0xFF059669), selected: _index == 1, onTap: () => closeAnd(() => setState(() => _index = 1))),
                _drawerItem(Icons.card_membership_outlined, 'Subscription Packages', const Color(0xFFD97706), selected: _index == 4, onTap: () => closeAnd(() => setState(() => _index = 4))),
                _drawerItem(Icons.assignment_outlined, 'Available Jobs / Tasks', const Color(0xFF059669), selected: _index == 3, onTap: () => closeAnd(() => setState(() => _index = 3))),
                _drawerItem(
                  Icons.fact_check_outlined,
                  'My Submissions',
                  const Color(0xFF4F46E5),
                  onTap: () => closeAnd(() => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => Scaffold(
                            appBar: AppBar(title: const Text('My Task Submissions')),
                            body: const SubmissionsScreen(),
                          ),
                        ),
                      )),
                ),
                const Divider(height: 16),
                _drawerItem(
                  Icons.add_circle_outline,
                  'Deposit Funds',
                  const Color(0xFF059669),
                  onTap: () => closeAnd(() => _openWalletPage('deposit')),
                ),
                _drawerItem(
                  Icons.payments_outlined,
                  'Withdraw Funds',
                  const Color(0xFF0F172A),
                  onTap: () => closeAnd(() => _openWalletPage('withdraw')),
                ),
                _drawerItem(Icons.account_balance_wallet_outlined, 'Wallet Ledger', const Color(0xFF0284C7), onTap: () => closeAnd(() => _openWalletPage())),
                const Divider(height: 16),
                _drawerItem(
                  Icons.group_add_outlined,
                  'Referral & QR Code',
                  const Color(0xFF6D28D9),
                  onTap: () => closeAnd(() => Navigator.push(context, MaterialPageRoute(builder: (_) => const ReferralScreen()))),
                ),
                _drawerItem(Icons.emoji_events_outlined, 'Leaderboard (Top 10)', const Color(0xFFD97706), onTap: () => closeAnd(() => Navigator.push(context, MaterialPageRoute(builder: (_) => const LeaderboardScreen())))),
                _drawerItem(Icons.work_outline, 'Client Mode (Post Job)', const Color(0xFF059669), onTap: () => closeAnd(() => Navigator.push(context, MaterialPageRoute(builder: (_) => const ClientJobsScreen())))),
                const Divider(height: 16),
                _drawerItem(Icons.person_outline, 'My Profile & Photo', const Color(0xFF334155), onTap: () => closeAnd(() => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileScreen())))),
                _drawerItem(
                  auth.isKycVerified ? Icons.verified : Icons.verified_user_outlined,
                  auth.isKycVerified ? 'KYC Verified (Blue Tick)' : 'KYC Verification (Blue Tick)',
                  auth.isKycVerified ? Colors.blue : const Color(0xFF0284C7),
                  onTap: () => closeAnd(() => Navigator.push(context, MaterialPageRoute(builder: (_) => const KycScreen()))),
                ),
                _drawerItem(Icons.support_agent, 'Support & Live Chat', const Color(0xFF0284C7), onTap: () => closeAnd(() => Navigator.push(context, MaterialPageRoute(builder: (_) => const SupportScreen())))),
                _drawerItem(Icons.privacy_tip_outlined, 'Privacy Policy & Safety', const Color(0xFF475569), onTap: () => closeAnd(() => Navigator.push(context, MaterialPageRoute(builder: (_) => const PrivacyPolicyScreen())))),
                _drawerItem(Icons.notifications_outlined, 'Notifications', const Color(0xFF334155), onTap: () => closeAnd(() => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen())))),
              ],
            ),
          ),

          // Sign Out Footer
          Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: Color(0xFFE2E8F0)))),
            child: ListTile(
              dense: true,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              tileColor: const Color(0xFFFEF2F2),
              leading: const Icon(Icons.logout, color: Color(0xFFDC2626), size: 20),
              title: const Text('Sign Out', style: TextStyle(color: Color(0xFFDC2626), fontWeight: FontWeight.w700, fontSize: 14)),
              onTap: () => closeAnd(() => context.read<AuthProvider>().logout()),
            ),
          ),
        ],
      ),
    );
  }

  Widget _drawerItem(IconData icon, String label, Color iconColor, {bool selected = false, required VoidCallback onTap}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 1),
      child: ListTile(
        dense: true,
        selected: selected,
        selectedTileColor: const Color(0xFFECFDF5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        leading: Icon(icon, size: 21, color: selected ? const Color(0xFF047857) : iconColor),
        title: Text(
          label,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: selected ? const Color(0xFF065F46) : const Color(0xFF1E293B),
          ),
        ),
        onTap: onTap,
      ),
    );
  }
}
