
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loja_delivery/models/usuario_model.dart';
import 'package:loja_delivery/services/usuario_service.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late UsuarioService service;

  setUp(() {
    firestore = FakeFirebaseFirestore();

    service = UsuarioService(
      firestore: firestore,
    );
  });

  group('UsuarioService', () {
    test('deve buscar usuário existente', () async {
      await firestore.collection('usuarios').doc('uid123').set({
        'nome': 'João',
        'email': 'joao@email.com',
        'perfil': 'cliente',
        'ativo': true,
      });

      final usuario = await service.buscarUsuario('uid123');

      expect(usuario, isNotNull);
      expect(usuario!.uid, 'uid123');
      expect(usuario.nome, 'João');
      expect(usuario.email, 'joao@email.com');
      expect(usuario.perfil, 'cliente');
      expect(usuario.ativo, isTrue);
    });

    test('deve retornar null para usuário inexistente', () async {
      final usuario = await service.buscarUsuario('inexistente');

      expect(usuario, isNull);
    });

    test('deve criar usuário no Firestore', () async {
      final usuario = UsuarioModel(
        uid: 'uid456',
        nome: 'Maria',
        email: 'maria@email.com',
        perfil: 'cliente',
        ativo: true,
      );

      await service.criarUsuario(usuario);

      final documento = await firestore
          .collection('usuarios')
          .doc('uid456')
          .get();

      expect(documento.exists, isTrue);
      expect(documento.data()!['nome'], 'Maria');
      expect(documento.data()!['email'], 'maria@email.com');
      expect(documento.data()!['perfil'], 'cliente');
      expect(documento.data()!['ativo'], isTrue);
    });

    test('deve atualizar usuário existente', () async {
      await firestore.collection('usuarios').doc('uid789').set({
        'nome': 'Nome Antigo',
        'email': 'antigo@email.com',
        'perfil': 'cliente',
        'ativo': true,
      });

      final usuarioAtualizado = UsuarioModel(
        uid: 'uid789',
        nome: 'Nome Atualizado',
        email: 'novo@email.com',
        perfil: 'cliente',
        ativo: false,
      );

      await service.atualizarUsuario(usuarioAtualizado);

      final documento = await firestore
          .collection('usuarios')
          .doc('uid789')
          .get();

      expect(documento.data()!['nome'], 'Nome Atualizado');
      expect(documento.data()!['email'], 'novo@email.com');
      expect(documento.data()!['ativo'], isFalse);
    });

    test('deve identificar usuário ativo', () async {
      await firestore.collection('usuarios').doc('ativo123').set({
        'nome': 'Usuário Ativo',
        'email': 'ativo@email.com',
        'perfil': 'cliente',
        'ativo': true,
      });

      final resultado = await service.usuarioAtivo('ativo123');

      expect(resultado, isTrue);
    });

    test('deve identificar usuário inativo', () async {
      await firestore.collection('usuarios').doc('inativo123').set({
        'nome': 'Usuário Inativo',
        'email': 'inativo@email.com',
        'perfil': 'cliente',
        'ativo': false,
      });

      final resultado = await service.usuarioAtivo('inativo123');

      expect(resultado, isFalse);
    });

    test('deve retornar false para usuário inexistente', () async {
      final resultado = await service.usuarioAtivo('naoexiste');

      expect(resultado, isFalse);
    });
  });
}
