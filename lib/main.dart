import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'push.dart';
import 'repo.dart';
import 'screens/auth.dart';
import 'screens/barber.dart';
import 'screens/client.dart';
import 'screens/shop.dart';
import 'session.dart';
import 'theme.dart';
import 'widgets.dart';

const supabaseUrl = 'https://zqejkvwusobozotbktht.supabase.co';
const supabaseKey = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InpxZWprdnd1c29ib3pvdGJrdGh0Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTYzODU1MDQsImV4cCI6MjExMTk2MTUwNH0.9J5Og3q0Pp6MzqkyRsZbW_PjDgUH1MfjxJ46-Poz17g';
const e2e = bool.fromEnvironment('E2E');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: supabaseUrl, anonKey: supabaseKey);
  if (e2e) SemanticsBinding.instance.ensureSemantics();
  Push.initBackground();
  Supabase.instance.client.auth.onAuthStateChange.listen((e) {
    final u = AppUser.of(e.session?.user);
    if (u?.uid != S.user?.uid || u == null) S.setUser(u);
  });
  S.onNewNote = (n) => showNoteBanner(n);
  runApp(const Halla2App());
}

class Halla2App extends StatelessWidget {
  const Halla2App({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Halla2',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        navigatorKey: navKey,
        scaffoldMessengerKey: messengerKey,
        home: const Gate(),
      );
}

/// Decides which home screen to show for the signed-in user.
class Gate extends StatelessWidget {
  const Gate({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: S,
        builder: (context, _) {
          if (S.loading) return const Scaffold(body: Center(child: CircularProgressIndicator(color: C.gold)));
          if (S.user == null) return const WelcomeScreen();
          if (S.profile == null || S.role.isEmpty) return const RoleScreen();
          Push.register();
          if (S.isBarber) return S.barber == null ? const BarberSetupScreen(isNew: true) : const BarberHome();
          if (S.isShop) return S.shop == null ? const ShopSetupScreen(isNew: true) : const BarberHome();
          return const ClientHome();
        },
      );
}
