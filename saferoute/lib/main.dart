import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';

import 'controller/app_controller.dart';
import 'firebase_options.dart';
import 'theme/sr_theme.dart';
import 'view/app_shell.dart';
import 'view/login_view.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final options = DefaultFirebaseOptions.currentPlatform;
  await Firebase.initializeApp(options: options);
  runApp(MyApp(
    auth: FirebaseAuth.instance,
    firestore: FirebaseFirestore.instance,
    storage: options.storageBucket != null ? FirebaseStorage.instance : null,
  ));
}

/// Aplicação principal SafeRoute com moldura responsiva idêntica ao mobile web.
class MyApp extends StatefulWidget {
  const MyApp({super.key, this.auth, this.firestore, this.storage});

  final FirebaseAuth? auth;
  final FirebaseFirestore? firestore;
  final FirebaseStorage? storage;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late final AppController _controller;
  bool _entered = false;

  @override
  void initState() {
    super.initState();
    _controller = AppController(
      auth: widget.auth,
      firestore: widget.firestore,
      storage: widget.storage,
    );
    _controller.start();
    _entered = _controller.authenticated;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final palette = SrPalette.of(_controller.themeMode);
        return MaterialApp(
          title: 'SafeRoute — Navegação Inteligente e Colaborativa',
          debugShowCheckedModeBanner: false,
          theme: buildSrTheme(palette),
          builder: (ctx, child) {
            final mq = MediaQuery.of(ctx);
            return MediaQuery(
              data: mq.copyWith(textScaler: TextScaler.linear(_controller.textScaleFactor)),
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: _buildShell(palette),
        );
      },
    );
  }

  Widget _buildShell(SrPalette palette) {
    final screen = _entered
        ? AppShell(
            controller: _controller,
            palette: palette,
            onLogout: _handleLogout,
          )
        : LoginView(
            controller: _controller,
            palette: palette,
            onEnter: () => setState(() => _entered = true),
          );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 768) {
          return Scaffold(backgroundColor: palette.bg, body: SafeArea(child: screen));
        }
        return _desktopContainer(palette, screen);
      },
    );
  }

  Widget _desktopContainer(SrPalette palette, Widget screen) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0B1922), Color(0xFF0F172A), Color(0xFF09252E)],
          ),
        ),
        child: Column(
          children: [
            _desktopTopBar(),
            Expanded(child: _phoneFrame(palette, screen)),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Widget _desktopTopBar() {
    return const SizedBox(
      width: 440,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Row(
          children: [
            CircleAvatar(radius: 4, backgroundColor: Color(0xFF34D399)),
            SizedBox(width: 8),
            Text('SafeRoute Mobile', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
            Text(' • RPT (Americana, SBO, N. Odessa, Sumaré)', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12)),
          ],
        ),
      ),
    );
  }

  Widget _phoneFrame(SrPalette palette, Widget screen) {
    return Center(
      child: Container(
        width: 440,
        constraints: const BoxConstraints(maxHeight: 844),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: palette.bg,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: const Color(0x99334155)),
          boxShadow: const [BoxShadow(color: Color(0x8C000000), blurRadius: 70, offset: Offset(0, 25))],
        ),
        child: screen,
      ),
    );
  }

  Future<void> _handleLogout() async {
    await _controller.signOut();
    if (!mounted) return;
    setState(() => _entered = false);
  }
}
