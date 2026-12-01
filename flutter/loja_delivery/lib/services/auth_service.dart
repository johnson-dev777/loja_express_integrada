
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:google_sign_in/google_sign_in.dart';

typedef GoogleLoginCallback = Future<UserCredential> Function();
typedef GoogleSignOutCallback = Future<void> Function();

class AuthService {
  final FirebaseAuth _auth;
  final FirebaseFirestore _banco;

  final GoogleSignIn _googleSignIn;

  final bool _isWeb;

  final GoogleLoginCallback? _googleWebLoginOverride;
  final GoogleLoginCallback? _googleNativeLoginOverride;
  final GoogleSignOutCallback? _googleSignOutOverride;

  static const String _googleServerClientId =
      String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');

  Future<void>? _googleSignInInitialization;

  AuthService({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    GoogleSignIn? googleSignIn,
    bool? isWeb,
    GoogleLoginCallback? googleWebLogin,
    GoogleLoginCallback? googleNativeLogin,
    GoogleSignOutCallback? googleSignOut,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _banco = firestore ?? FirebaseFirestore.instance,
        _googleSignIn = googleSignIn ?? GoogleSignIn.instance,
        _isWeb = isWeb ?? kIsWeb,
        _googleWebLoginOverride = googleWebLogin,
        _googleNativeLoginOverride = googleNativeLogin,
        _googleSignOutOverride = googleSignOut;

  User? get usuarioAtual => _auth.currentUser;

  bool get autenticado => _auth.currentUser != null;

  Stream<User?> get estadoAutenticacao => _auth.authStateChanges();

  // ============================================================
  // INICIALIZAÇÃO DO GOOGLE SIGN-IN
  // ============================================================

  Future<void> _inicializarGoogleSignIn() {
    if (_googleServerClientId.trim().isEmpty) {
      throw Exception(
        'O ID OAuth do cliente Web não foi configurado. '
        'Execute o aplicativo informando GOOGLE_SERVER_CLIENT_ID.',
      );
    }

    return _googleSignInInitialization ??=
        _googleSignIn.initialize(
      serverClientId: _googleServerClientId,
    );
  }

  // ============================================================
  // CADASTRO DE CLIENTE
  // ============================================================

  Future<UserCredential> cadastrar({
    required String email,
    required String senha,
    String nome = '',
    String telefone = '',
  }) async {
    final credencial = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: senha,
    );

    final usuario = credencial.user;

    if (usuario == null) {
      throw Exception('Não foi possível criar o usuário.');
    }

    try {
      await _banco.collection('usuarios').doc(usuario.uid).set({
        'nome': nome.trim(),
        'email': usuario.email ?? email.trim(),
        'telefone': telefone.trim(),
        'perfil': 'cliente',
        'ativo': true,
        'dataCadastro': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      await _auth.signOut();

      throw Exception(
        'Não foi possível criar o perfil no Firestore: $e',
      );
    }

    return credencial;
  }

  // ============================================================
  // CADASTRO DE ENTREGADOR SEM ENCERRAR A SESSÃO DO ADMIN
  // ============================================================

  Future<void> cadastrarEntregador({
    required String nome,
    required String email,
    required String telefone,
    required String senha,
  }) async {
    FirebaseApp? appSecundario;
    FirebaseAuth? authSecundario;
    User? novoUsuario;

    try {
      appSecundario = await Firebase.initializeApp(
        name: 'cadastroEntregador-${DateTime.now().microsecondsSinceEpoch}',
        options: Firebase.app().options,
      );

      authSecundario = FirebaseAuth.instanceFor(
        app: appSecundario,
      );

      final credencial =
          await authSecundario.createUserWithEmailAndPassword(
        email: email.trim(),
        password: senha,
      );

      novoUsuario = credencial.user;

      if (novoUsuario == null) {
        throw Exception(
          'O Firebase não retornou o usuário criado.',
        );
      }

      await _banco.collection('usuarios').doc(novoUsuario.uid).set({
        'nome': nome.trim(),
        'email': novoUsuario.email ?? email.trim(),
        'telefone': telefone.trim(),
        'perfil': 'entregador',
        'ativo': true,
        'disponivel': true,
        'dataCadastro': FieldValue.serverTimestamp(),
      });
    } catch (erro) {
      try {
        if (novoUsuario != null) {
          await novoUsuario.delete();
        }
      } catch (_) {
        // Preserva o erro original.
      }

      if (erro is FirebaseAuthException) {
        rethrow;
      }

      throw Exception(
        'Não foi possível cadastrar o entregador: $erro',
      );
    } finally {
      try {
        await authSecundario?.signOut();
      } catch (_) {}

      try {
        await appSecundario?.delete();
      } catch (_) {}
    }
  }

  // ============================================================
  // LOGIN COM E-MAIL E SENHA
  // ============================================================

  Future<UserCredential> login({
    required String email,
    required String senha,
  }) async {
    return _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: senha,
    );
  }

  // ============================================================
  // GARANTIR PERFIL DO LOGIN GOOGLE
  // ============================================================

  Future<void> _garantirPerfilGoogle(User usuario) async {
    final referencia = _banco.collection('usuarios').doc(usuario.uid);

    final documento = await referencia.get();

    if (!documento.exists) {
      await referencia.set({
        'nome': usuario.displayName ?? 'Usuário',
        'email': usuario.email ?? '',
        'perfil': 'cliente',
        'ativo': true,
        'dataCadastro': FieldValue.serverTimestamp(),
      });
    }
  }

  // ============================================================
  // LOGIN GOOGLE WEB
  // ============================================================

  Future<UserCredential> _loginGoogleWeb() async {
    if (_googleWebLoginOverride != null) {
      return _googleWebLoginOverride();
    }

    return _auth.signInWithPopup(GoogleAuthProvider());
  }

  // ============================================================
  // LOGIN GOOGLE ANDROID
  // ============================================================

  Future<UserCredential> _loginGoogleNativo() async {
    if (_googleNativeLoginOverride != null) {
      return _googleNativeLoginOverride();
    }

    await _inicializarGoogleSignIn();

    final googleUsuario = await _googleSignIn.authenticate();

    final googleAuth = googleUsuario.authentication;

    final idToken = googleAuth.idToken;

    if (idToken == null || idToken.isEmpty) {
      throw Exception(
        'O Google não retornou o ID Token. '
        'Confira a configuração OAuth do aplicativo Android.',
      );
    }

    final credential = GoogleAuthProvider.credential(
      idToken: idToken,
    );

    return _auth.signInWithCredential(credential);
  }

  // ============================================================
  // LOGIN COM GOOGLE
  // ============================================================

  Future<UserCredential> loginGoogle() async {
    final credencial = _isWeb
        ? await _loginGoogleWeb()
        : await _loginGoogleNativo();

    final usuario = credencial.user;

    if (usuario != null) {
      try {
        await _garantirPerfilGoogle(usuario);
      } catch (e) {
        await _auth.signOut();

        throw Exception(
          'Não foi possível criar o perfil no Firestore: $e',
        );
      }
    }

    return credencial;
  }

  // ============================================================
  // RECUPERAR SENHA
  // ============================================================

  Future<void> recuperarSenha(String email) async {
    await _auth.sendPasswordResetEmail(
      email: email.trim(),
    );
  }

  // ============================================================
  // LOGOUT
  // ============================================================

  Future<void> logout() async {
    await _auth.signOut();

    if (!_isWeb) {
      if (_googleSignOutOverride != null) {
        await _googleSignOutOverride();
      } else {
        await _googleSignIn.signOut();
      }
    }
  }
}
