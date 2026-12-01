import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';

import 'controller/app_controller.dart';
import 'firebase_config.dart';
import 'view/app_shell.dart';
import 'view/login_view.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final options = firebaseOptionsForCurrentPlatform();
  FirebaseAuth? auth;
  FirebaseFirestore? firestore;
  FirebaseStorage? storage;
  if (options != null) {
    await Firebase.initializeApp(options: options);
    auth = FirebaseAuth.instance;
    firestore = FirebaseFirestore.instance;
    if (options.storageBucket != null) {
      storage = FirebaseStorage.instance;
    }
  }

  runApp(MyApp(auth: auth, firestore: firestore, storage: storage));
}

class MyApp extends StatefulWidget {
  const MyApp({super.key, this.auth, this.firestore, this.storage});

  final FirebaseAuth? auth;
  final FirebaseFirestore? firestore;
  final FirebaseStorage? storage;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late final AppController controller;
  bool entered = false;

  @override
  void initState() {
    super.initState();

    controller = AppController(
      auth: widget.auth,
      firestore: widget.firestore,
      storage: widget.storage,
    );
    controller.start();
    entered = controller.authenticated;
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SafeRoute',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF8FAFC),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF4C99A6),
          surface: Colors.white,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: Color(0xFF19343A),
          centerTitle: false,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF4C99A6),
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(52),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFDDE5E8)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFDDE5E8)),
          ),
        ),
      ),
      home: AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          return entered
              ? AppShell(
                  controller: controller,
                  onLogout: () async {
                    await controller.signOut();

                    if (!mounted) return;

                    setState(() {
                      entered = false;
                    });
                  },
                )
              : LoginView(
                  controller: controller,
                  onEnter: () {
                    setState(() {
                      entered = true;
                    });
                  },
                );
        },
      ),
    );
  }
}
