
import 'package:flutter_test/flutter_test.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:mocktail/mocktail.dart';

import 'package:loja_delivery/services/auth_service.dart';

class MockFirebaseAuth extends Mock implements FirebaseAuth {}

class MockUser extends Mock implements User {}

class MockUserCredential extends Mock implements UserCredential {}

void main() {
  late MockFirebaseAuth auth;
  late FakeFirebaseFirestore firestore;
  late MockUser usuario;
  late MockUserCredential credencial;
  late AuthService service;

  setUp(() {
    auth = MockFirebaseAuth();
    firestore = FakeFirebaseFirestore();
    usuario = MockUser();
    credencial = MockUserCredential();

    when(() => usuario.uid).thenReturn('usuario-teste');
    when(() => usuario.email).thenReturn('teste@email.com');
    when(() => usuario.displayName).thenReturn('Usuário Teste');
    when(() => credencial.user).thenReturn(usuario);

    service = AuthService(
      auth: auth,
      firestore: firestore,
      isWeb: true,
    );
  });

  group('Estado de autenticação', () {
    test('retorna usuário atual', () {
      when(() => auth.currentUser).thenReturn(usuario);

      expect(service.usuarioAtual, usuario);
    });

    test('identifica usuário autenticado', () {
      when(() => auth.currentUser).thenReturn(usuario);

      expect(service.autenticado, isTrue);
    });

    test('identifica ausência de usuário autenticado', () {
      when(() => auth.currentUser).thenReturn(null);

      expect(service.autenticado, isFalse);
    });

    test('disponibiliza alterações de autenticação', () {
      when(() => auth.authStateChanges())
          .thenAnswer((_) => Stream<User?>.value(usuario));

      expect(service.estadoAutenticacao, emits(usuario));
    });
  });

  group('Cadastro de cliente', () {
    test('cadastra cliente e cria perfil no Firestore', () async {
      when(
        () => auth.createUserWithEmailAndPassword(
          email: 'teste@email.com',
          password: '123456',
        ),
      ).thenAnswer((_) async => credencial);

      final resultado = await service.cadastrar(
        email: ' teste@email.com ',
        senha: '123456',
        nome: ' Usuário Teste ',
        telefone: ' 86999999999 ',
      );

      expect(resultado, credencial);

      final documento = await firestore
          .collection('usuarios')
          .doc('usuario-teste')
          .get();

      expect(documento.exists, isTrue);
      expect(documento.data()?['nome'], 'Usuário Teste');
      expect(documento.data()?['email'], 'teste@email.com');
      expect(documento.data()?['telefone'], '86999999999');
      expect(documento.data()?['perfil'], 'cliente');
      expect(documento.data()?['ativo'], isTrue);
    });

    test('lança erro quando Firebase não retorna usuário', () async {
      when(() => credencial.user).thenReturn(null);

      when(
        () => auth.createUserWithEmailAndPassword(
          email: 'teste@email.com',
          password: '123456',
        ),
      ).thenAnswer((_) async => credencial);

      expect(
        () => service.cadastrar(
          email: 'teste@email.com',
          senha: '123456',
        ),
        throwsException,
      );
    });
  });

  group('Login com e-mail e senha', () {
    test('realiza login com e-mail sem espaços externos', () async {
      when(
        () => auth.signInWithEmailAndPassword(
          email: 'teste@email.com',
          password: '123456',
        ),
      ).thenAnswer((_) async => credencial);

      final resultado = await service.login(
        email: ' teste@email.com ',
        senha: '123456',
      );

      expect(resultado, credencial);

      verify(
        () => auth.signInWithEmailAndPassword(
          email: 'teste@email.com',
          password: '123456',
        ),
      ).called(1);
    });

    test('propaga erro de autenticação', () async {
      when(
        () => auth.signInWithEmailAndPassword(
          email: 'teste@email.com',
          password: '123456',
        ),
      ).thenThrow(
        FirebaseAuthException(
          code: 'wrong-password',
          message: 'Senha incorreta',
        ),
      );

      expect(
        () => service.login(
          email: 'teste@email.com',
          senha: '123456',
        ),
        throwsA(isA<FirebaseAuthException>()),
      );
    });
  });

  group('Login com Google', () {
    test('realiza login Google Web e cria perfil de cliente', () async {
      var loginExecutado = false;

      final googleService = AuthService(
        auth: auth,
        firestore: firestore,
        isWeb: true,
        googleWebLogin: () async {
          loginExecutado = true;
          return credencial;
        },
      );

      final resultado = await googleService.loginGoogle();

      expect(resultado, credencial);
      expect(loginExecutado, isTrue);

      final documento = await firestore
          .collection('usuarios')
          .doc('usuario-teste')
          .get();

      expect(documento.exists, isTrue);
      expect(documento.data()?['perfil'], 'cliente');
      expect(documento.data()?['ativo'], isTrue);
      expect(documento.data()?['nome'], 'Usuário Teste');
    });

    test('não substitui perfil já existente', () async {
      await firestore.collection('usuarios').doc('usuario-teste').set({
        'nome': 'Administrador',
        'perfil': 'admin',
        'ativo': true,
      });

      final googleService = AuthService(
        auth: auth,
        firestore: firestore,
        isWeb: true,
        googleWebLogin: () async => credencial,
      );

      await googleService.loginGoogle();

      final documento = await firestore
          .collection('usuarios')
          .doc('usuario-teste')
          .get();

      expect(documento.data()?['perfil'], 'admin');
      expect(documento.data()?['nome'], 'Administrador');
    });

    test('permite injetar login Google nativo', () async {
      var loginExecutado = false;

      final googleService = AuthService(
        auth: auth,
        firestore: firestore,
        isWeb: false,
        googleNativeLogin: () async {
          loginExecutado = true;
          return credencial;
        },
      );

      final resultado = await googleService.loginGoogle();

      expect(resultado, credencial);
      expect(loginExecutado, isTrue);
    });
  });

  group('Recuperação de senha', () {
    test('envia e-mail de recuperação', () async {
      when(
        () => auth.sendPasswordResetEmail(
          email: 'teste@email.com',
        ),
      ).thenAnswer((_) async {});

      await service.recuperarSenha(' teste@email.com ');

      verify(
        () => auth.sendPasswordResetEmail(
          email: 'teste@email.com',
        ),
      ).called(1);
    });
  });

  group('Logout', () {
    test('encerra sessão na Web', () async {
      when(() => auth.signOut()).thenAnswer((_) async {});

      await service.logout();

      verify(() => auth.signOut()).called(1);
    });

    test('encerra sessão e Google no Android', () async {
      var googleLogoutExecutado = false;

      final androidService = AuthService(
        auth: auth,
        firestore: firestore,
        isWeb: false,
        googleSignOut: () async {
          googleLogoutExecutado = true;
        },
      );

      when(() => auth.signOut()).thenAnswer((_) async {});

      await androidService.logout();

      expect(googleLogoutExecutado, isTrue);
      verify(() => auth.signOut()).called(1);
    });
  });
}
