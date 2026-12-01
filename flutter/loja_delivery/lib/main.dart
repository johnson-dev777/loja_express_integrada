
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'firebase_options.dart';

import 'views/login_view.dart';
import 'views/loja_view.dart';
import 'views/admin_view.dart';
import 'views/entregador_view.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  runApp(const MeuApp());
}

class MeuApp extends StatelessWidget {
  const MeuApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Loja Express',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFFF6B35),
        ),
        useMaterial3: true,
        visualDensity: VisualDensity.standard,
        tooltipTheme: const TooltipThemeData(
          waitDuration: Duration(milliseconds: 500),
          showDuration: Duration(seconds: 5),
          triggerMode: TooltipTriggerMode.longPress,
        ),
        inputDecorationTheme: const InputDecorationTheme(
          floatingLabelBehavior: FloatingLabelBehavior.auto,
          errorMaxLines: 3,
        ),
        snackBarTheme: const SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
        ),
      ),
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, authSnapshot) {
        if (authSnapshot.connectionState == ConnectionState.waiting) {
          return Scaffold(
            body: Semantics(
              label: 'Carregando autenticação e perfil do usuário',
              liveRegion: true,
              child: const Center(child: CircularProgressIndicator()),
            ),
          );
        }

        final usuarioFirebase = authSnapshot.data;

        if (usuarioFirebase == null) {
          return const LoginView();
        }

        return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('usuarios')
              .doc(usuarioFirebase.uid)
              .snapshots(),
          builder: (context, perfilSnapshot) {
            if (perfilSnapshot.connectionState == ConnectionState.waiting) {
              return Scaffold(
                body: Semantics(
              label: 'Carregando autenticação e perfil do usuário',
              liveRegion: true,
              child: const Center(child: CircularProgressIndicator()),
            ),
              );
            }

            if (perfilSnapshot.hasError) {
              return _telaMensagem(
                context,
                'Erro ao consultar perfil.',
              );
            }

            final documento = perfilSnapshot.data;

            if (documento == null || !documento.exists) {
              return _telaMensagem(
                context,
                'Perfil não encontrado.',
              );
            }

            final dados = documento.data();

            if (dados == null) {
              return _telaMensagem(
                context,
                'Não foi possível carregar os dados do perfil.',
              );
            }

            if (dados['ativo'] != true) {
              return _telaMensagem(
                context,
                'Sua conta está desativada. Entre em contato com a administração.',
              );
            }

            final perfil = dados['perfil']?.toString();

            switch (perfil) {
              case 'cliente':
                return const LojaView();

              case 'entregador':
                return EntregadorView();

              case 'admin':
                return AdminView();

              default:
                return _telaMensagem(
                  context,
                  'Perfil inválido.',
                );
            }
          },
        );
      },
    );
  }

  Widget _telaMensagem(BuildContext context, String mensagem) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.warning_amber,
                size: 60,
                color: Colors.orange,
              ),
              const SizedBox(height: 15),
              Semantics(
                liveRegion: true,
                child: Text(
                  mensagem,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 18),
                ),
              ),
              const SizedBox(height: 15),
              ElevatedButton(
                onPressed: () async {
                  await FirebaseAuth.instance.signOut();
                },
                child: const Text('Sair'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
