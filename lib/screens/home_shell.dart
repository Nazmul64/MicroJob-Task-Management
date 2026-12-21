import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../widgets/remote_image.dart';
import 'client_jobs_screen.dart';
import 'dashboard_screen.dart';
import 'kyc_screen.dart';
import 'leaderboard_screen.dart';
import 'notifications_screen.dart';
import 'plans_screen.dart';
import 'referral_screen.dart';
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
  String? _walletInitialAction;
  int _walletKeyCounter = 0;

  final _titles = const [
    'Dashboard',
    'Subscription Packages',
    'Available Tasks',
    'Referral & Commissions',
    'Wallet Ledger',
  ];

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final logoUrl = auth.appLogoUrl;
    final pages = [
      DashboardScreen(
        onOpenDeposit: () => setState(() {
          _walletInitialAction = 'deposit';
          _walletKeyCounter++;
          _index = 4;
        }),
        onOpenWithdraw: () => setState(() {
          _walletInitialAction = 'withdraw';
          _walletKeyCounter++;
          _index = 4;
        }),
        onOpenTasks: () => setState(() => _index = 2),
        onOpenPlans: () => setState(() => _index = 1),
      ),
      const PlansScreen(),
      const TasksScreen(),
      const ReferralScreen(embedded: true),
      WalletScreen(
        key: ValueKey('wallet_$_walletKeyCounter'),
        initialAction: _walletInitialAction,
        onActionConsumed: () => _walletInitialAction = null,
      ),
    ];

    return Scaffold(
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
            icon: Icon(
              auth.isKycVerified ? Icons.verified : Icons.verified_user_outlined,
              color: auth.isKycVerified ? Colors.blue : null,
            ),
            tooltip: 'KYC & Blue Tick',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const KycScreen()),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.fact_check_outlined),
            tooltip: 'My Submissions',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => Scaffold(
                  appBar: AppBar(title: const Text('My Submissions')),
                  body: const SubmissionsScreen(),
                ),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.work_outline),
            tooltip: 'Client Mode (Post Job)',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ClientJobsScreen()),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.emoji_events_outlined),
            tooltip: 'Leaderboard',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const LeaderboardScreen()),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.support_agent),
            tooltip: 'Support & Live Chat',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SupportScreen()),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const NotificationsScreen()),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Sign Out',
            onPressed: () => context.read<AuthProvider>().logout(),
          ),
        ],
      ),
      body: pages[_index],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'Dashboard'),
          NavigationDestination(icon: Icon(Icons.card_membership_outlined), selectedIcon: Icon(Icons.card_membership), label: 'Packages'),
          NavigationDestination(icon: Icon(Icons.assignment_outlined), selectedIcon: Icon(Icons.assignment), label: 'Tasks'),
          NavigationDestination(icon: Icon(Icons.group_add_outlined), selectedIcon: Icon(Icons.group_add), label: 'Referral'),
          NavigationDestination(icon: Icon(Icons.account_balance_wallet_outlined), selectedIcon: Icon(Icons.account_balance_wallet), label: 'Wallet'),
        ],
      ),
    );
  }
}
