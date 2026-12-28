import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:erobot_ai/screens/chart_tab.dart';
import 'package:erobot_ai/screens/chat_tab.dart';
import 'package:erobot_ai/screens/robot_tab.dart';
import 'package:erobot_ai/services/firestore_service.dart';
import 'package:erobot_ai/services/notification_service.dart';
import 'package:erobot_ai/widgets/risk_disclaimer_dialog.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.session});

  final Future<String> session;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;
  late final Future<FirestoreService> _service = _createService();

  Future<FirestoreService> _createService() async {
    final uid = await widget.session;
    NotificationService.instance.initialize(uid).catchError((Object error, StackTrace stack) {
      debugPrint('Push notification setup failed: $error');
    });
    return FirestoreService(uid);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      RiskDisclaimerDialog.showOnce(context);
    });
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<FirestoreService>(
        future: _service,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Scaffold(
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text('Unable to initialize Firebase: ${snapshot.error}'),
                ),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Scaffold(body: Center(child: CircularProgressIndicator()));
          }
          final service = snapshot.data!;
          final pages = [
            ChartTab(service: service),
            RobotTab(service: service, onOpenChat: () => setState(() => _tab = 2)),
            ChatTab(service: service),
          ];
          return Scaffold(
            body: IndexedStack(index: _tab, children: pages),
            bottomNavigationBar: NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: (index) => setState(() => _tab = index),
              destinations: const [
                NavigationDestination(icon: Icon(Icons.candlestick_chart), label: 'Chart'),
                NavigationDestination(icon: Icon(Icons.smart_toy_outlined), label: 'Robot'),
                NavigationDestination(icon: Icon(Icons.forum_outlined), label: 'Chat'),
              ],
            ),
          );
        },
      );
}
