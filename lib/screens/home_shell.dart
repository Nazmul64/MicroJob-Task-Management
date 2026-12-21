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
            icon: const Icon(Icons.notifications_outlined),
            tooltip: 'Notifications',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const NotificationsScreen()),
            ),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            tooltip: 'Menu',
            onSelected: (value) {
              switch (value) {
                case 'dashboard':
                  setState(() => _index = 0);
                  break;
                case 'packages':
                  setState(() => _index = 1);
                  break;
                case 'tasks':
                  setState(() => _index = 2);
                  break;
                case 'referral':
                  setState(() => _index = 3);
                  break;
                case 'wallet':
                  setState(() => _index = 4);
                  break;
                case 'deposit':
                  setState(() {
                    _walletInitialAction = 'deposit';
                    _walletKeyCounter++;
                    _index = 4;
                  });
                  break;
                case 'withdraw':
                  setState(() {
                    _walletInitialAction = 'withdraw';
                    _walletKeyCounter++;
                    _index = 4;
                  });
                  break;
                case 'submissions':
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => Scaffold(
                        appBar: AppBar(title: const Text('My Task Submissions')),
                        body: const SubmissionsScreen(),
                      ),
                    ),
                  );
                  break;
                case 'leaderboard':
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const LeaderboardScreen()));
                  break;
                case 'client':
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const ClientJobsScreen()));
                  break;
                case 'kyc':
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const KycScreen()));
                  break;
                case 'support':
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const SupportScreen()));
                  break;
                case 'logout':
                  context.read<AuthProvider>().logout();
                  break;
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'kyc',
                child: Row(
                  children: [
                    Icon(
                      auth.isKycVerified ? Icons.verified : Icons.verified_user_outlined,
                      size: 19,
                      color: auth.isKycVerified ? Colors.blue : const Color(0xFF334155),
                    ),
                    const SizedBox(width: 10),
                    Text(auth.isKycVerified ? 'KYC Verified (Blue Tick)' : 'Profile & KYC Verification'),
                  ],
                ),
              ),
              const PopupMenuItem(value: 'submissions', child: Row(children: [Icon(Icons.fact_check_outlined, size: 19, color: Color(0xFF334155)), SizedBox(width: 10), Text('My Submissions')])),
              const PopupMenuItem(value: 'tasks', child: Row(children: [Icon(Icons.assignment_outlined, size: 19, color: Color(0xFF334155)), SizedBox(width: 10), Text('Available Jobs / Tasks')])),
              const PopupMenuItem(value: 'packages', child: Row(children: [Icon(Icons.card_membership_outlined, size: 19, color: Color(0xFF334155)), SizedBox(width: 10), Text('Subscription Packages')])),
              const PopupMenuItem(value: 'deposit', child: Row(children: [Icon(Icons.add_circle_outline, size: 19, color: Color(0xFF059669)), SizedBox(width: 10), Text('Deposit Funds')])),
              const PopupMenuItem(value: 'withdraw', child: Row(children: [Icon(Icons.payments_outlined, size: 19, color: Color(0xFF0F172A)), SizedBox(width: 10), Text('Withdraw Funds')])),
              const PopupMenuItem(value: 'referral', child: Row(children: [Icon(Icons.group_add_outlined, size: 19, color: Color(0xFF4F46E5)), SizedBox(width: 10), Text('Referral & QR Code')])),
              const PopupMenuItem(value: 'leaderboard', child: Row(children: [Icon(Icons.emoji_events_outlined, size: 19, color: Color(0xFFD97706)), SizedBox(width: 10), Text('Leaderboard (Top 10)')])),
              const PopupMenuItem(value: 'client', child: Row(children: [Icon(Icons.work_outline, size: 19, color: Color(0xFF059669)), SizedBox(width: 10), Text('Client Mode (Post Job)')])),
              const PopupMenuItem(value: 'support', child: Row(children: [Icon(Icons.support_agent, size: 19, color: Color(0xFF0284C7)), SizedBox(width: 10), Text('Support & Live Chat')])),
              const PopupMenuDivider(),
              const PopupMenuItem(value: 'logout', child: Row(children: [Icon(Icons.logout, size: 19, color: Color(0xFFDC2626)), SizedBox(width: 10), Text('Sign Out', style: TextStyle(color: Color(0xFFDC2626)))])),
            ],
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
