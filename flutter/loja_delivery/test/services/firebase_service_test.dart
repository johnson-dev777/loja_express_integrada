import 'dart:convert';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mocktail/mocktail.dart';

import 'package:loja_delivery/models/pedido_model.dart';
import 'package:loja_delivery/models/produto_model.dart';
import 'package:loja_delivery/services/firebase_service.dart';

class MockFirebaseAuth extends Mock implements FirebaseAuth {}

class MockUser extends Mock implements User {}

void main() {
  late FakeFirebaseFirestore firestore;
  late MockFirebaseAuth auth;
  late MockUser user;

  Produto produto({
    int id = 1,
    String nome = 'Hamburguer',
    bool disponibilidade = true,
  }) {
    return Produto(
      id: id,
      nome: nome,
      descricao: 'Produto de teste',
      preco: 25,
      imagem: '',
      disponibilidade: disponibilidade,
    );
  }

  setUp(() {
    firestore = FakeFirebaseFirestore();
    auth = MockFirebaseAuth();
    user = MockUser();

    when(() => auth.currentUser).thenReturn(user);
    when(() => user.getIdToken()).thenAnswer((_) async => 'token-de-teste');
  });

  FirebaseService criarService({http.Client? client}) {
    return FirebaseService(
      firestore: firestore,
      auth: auth,
      httpClient: client,
      apiBaseUrl: 'http://localhost:8000/',
    );
  }

  group('FirebaseService - produtos', () {
    test('lista produtos disponíveis em ordem alfabética', () async {
      await firestore.collection('produtos').doc('1').set(
        produto(id: 1, nome: 'Pizza').toMap(),
      );
      await firestore.collection('produtos').doc('2').set(
        produto(id: 2, nome: 'Hamburguer').toMap(),
      );
      await firestore.collection('produtos').doc('3').set(
        produto(id: 3, nome: 'Refrigerante', disponibilidade: false).toMap(),
      );

      final resultado = await criarService().listarProdutos().first;

      expect(resultado.map((p) => p.nome).toList(), [
        'Hamburguer',
        'Pizza',
      ]);
    });

    test('admin recebe também produtos indisponíveis', () async {
      await firestore.collection('produtos').doc('1').set(
        produto(id: 1, disponibilidade: false).toMap(),
      );

      final resultado =
          await criarService().listarTodosProdutosAdmin().first;

      expect(resultado, hasLength(1));
      expect(resultado.first.disponibilidade, isFalse);
    });

    test('gera próximo ID numérico', () async {
      await firestore.collection('produtos').doc('1').set({'id': 1});
      await firestore.collection('produtos').doc('7').set({'id': 7});
      await firestore.collection('produtos').doc('x').set({'id': 'inválido'});

      expect(await criarService().gerarIdProduto(), 8);
    });

    test('adiciona produto no documento correspondente ao ID', () async {
      await criarService().adicionarProduto(produto(id: 9));

      final doc = await firestore.collection('produtos').doc('9').get();
      expect(doc.exists, isTrue);
      expect(doc.data()?['nome'], 'Hamburguer');
    });

    test('atualiza disponibilidade do produto', () async {
      await firestore.collection('produtos').doc('1').set(
        produto().toMap(),
      );

      await criarService().atualizarDisponibilidadeProduto(
        id: 1,
        disponibilidade: false,
      );

      final doc = await firestore.collection('produtos').doc('1').get();
      expect(doc.data()?['disponibilidade'], isFalse);
    });

    test('remove produto', () async {
      await firestore.collection('produtos').doc('1').set(
        produto().toMap(),
      );

      await criarService().removerProduto(1);

      final doc = await firestore.collection('produtos').doc('1').get();
      expect(doc.exists, isFalse);
    });
  });

  group('FirebaseService - consultas', () {
    test('filtra pedidos pelo UID do cliente', () async {
      await firestore.collection('pedidos').doc('p1').set({
        'clienteUid': 'cliente-1',
      });
      await firestore.collection('pedidos').doc('p2').set({
        'clienteUid': 'cliente-2',
      });

      final snapshot =
          await criarService().listarPedidosCliente('cliente-1').first;

      expect(snapshot.docs.map((d) => d.id), ['p1']);
    });

    test('filtra pedidos pelo UID do entregador', () async {
      await firestore.collection('pedidos').doc('p1').set({
        'entregadorUid': 'entregador-1',
      });
      await firestore.collection('pedidos').doc('p2').set({
        'entregadorUid': 'entregador-2',
      });

      final snapshot =
          await criarService().listarPedidosEntregador('entregador-1').first;

      expect(snapshot.docs.map((d) => d.id), ['p1']);
    });

    test('lista apenas entregadores ativos', () async {
      await firestore.collection('usuarios').doc('u1').set({
        'perfil': 'entregador',
        'ativo': true,
        'disponivel': true,
      });
      await firestore.collection('usuarios').doc('u2').set({
        'perfil': 'entregador',
        'ativo': false,
        'disponivel': true,
      });
      await firestore.collection('usuarios').doc('u3').set({
        'perfil': 'cliente',
        'ativo': true,
      });

      final resultado = await criarService().listarEntregadores();

      expect(resultado.docs.map((d) => d.id), ['u1']);
    });

    test('lista apenas entregadores ativos e disponíveis', () async {
      await firestore.collection('usuarios').doc('u1').set({
        'perfil': 'entregador',
        'ativo': true,
        'disponivel': true,
      });
      await firestore.collection('usuarios').doc('u2').set({
        'perfil': 'entregador',
        'ativo': true,
        'disponivel': false,
      });

      final resultado = await criarService().listarEntregadoresDisponiveis();

      expect(resultado.docs.map((d) => d.id), ['u1']);
    });
  });

  group('FirebaseService - autenticação e API', () {
    test('não cria pedido sem usuário autenticado', () async {
      when(() => auth.currentUser).thenReturn(null);

      final pedido = Pedido(
        produtos: [produto()],
        total: 25,
        latitude: -5.08,
        longitude: -42.8,
        endereco: 'Rua de teste',
      );

      await expectLater(
        criarService().salvarPedido(pedido),
        throwsA(isA<Exception>()),
      );
    });

    test('envia pedido com token e retorna total confirmado pela API', () async {
      late http.Request requisicao;

      final client = MockClient((request) async {
        requisicao = request;
        return http.Response(
          jsonEncode({'total': 50.0}),
          201,
          headers: {'content-type': 'application/json'},
        );
      });

      final pedido = Pedido(
        produtos: [produto(), produto()],
        total: 50,
        latitude: -5.08,
        longitude: -42.8,
        endereco: ' Rua de teste ',
        complemento: ' Casa 2 ',
        referencia: ' Próximo à praça ',
      );

      final total = await criarService(client: client).salvarPedido(pedido);

      expect(total, 50.0);
      expect(requisicao.method, 'POST');
      expect(
        requisicao.url.toString(),
        'http://localhost:8000/integracao/loja-express/pedidos',
      );
      expect(requisicao.headers['Authorization'], 'Bearer token-de-teste');

      final corpo = jsonDecode(requisicao.body) as Map<String, dynamic>;
      expect(corpo['endereco'], 'Rua de teste');
      expect(corpo['complemento'], 'Casa 2');
      expect(corpo['referencia'], 'Próximo à praça');
      expect(corpo['itens'], [
        {'produto_id': 1, 'quantidade': 2},
      ]);
    });

    test('propaga detalhe de erro retornado pela API ao salvar pedido', () async {
      final client = MockClient((_) async {
        return http.Response(
          jsonEncode({'detail': 'Produto indisponível'}),
          400,
        );
      });

      final pedido = Pedido(
        produtos: [produto()],
        total: 25,
        latitude: -5.08,
        longitude: -42.8,
        endereco: 'Rua de teste',
      );

      await expectLater(
        criarService(client: client).salvarPedido(pedido),
        throwsA(
          predicate((erro) => erro.toString().contains('Produto indisponível')),
        ),
      );
    });

    test('PATCH de atribuição envia UID do entregador e token', () async {
      late http.Request requisicao;

      final client = MockClient((request) async {
        requisicao = request;
        return http.Response('{}', 200);
      });

      await criarService(client: client).atribuirEntregador(
        pedidoId: 'pedido 1',
        entregadorUid: 'uid-entregador',
        entregadorNome: 'Nome compatível com a tela',
      );

      expect(requisicao.method, 'PATCH');
      expect(
        requisicao.url.path,
        '/integracao/loja-express/pedidos/pedido%201/atribuir',
      );
      expect(requisicao.headers['Authorization'], 'Bearer token-de-teste');
      expect(jsonDecode(requisicao.body), {
        'entregador_uid': 'uid-entregador',
      });
    });

    test('PATCH de status envia a transição permitida', () async {
      late http.Request requisicao;

      final client = MockClient((request) async {
        requisicao = request;
        return http.Response('{}', 200);
      });

      await criarService(client: client).atualizarStatusPedido(
        pedidoId: 'pedido-1',
        status: 'Aceito',
      );

      expect(requisicao.method, 'PATCH');
      expect(jsonDecode(requisicao.body), {'status': 'Aceito'});
    });

    test('rejeita status fora das transições permitidas sem chamar API', () async {
      var chamadaApi = false;
      final client = MockClient((_) async {
        chamadaApi = true;
        return http.Response('{}', 200);
      });

      await expectLater(
        criarService(client: client).atualizarStatusPedido(
          pedidoId: 'pedido-1',
          status: 'Recebido',
        ),
        throwsA(isA<Exception>()),
      );

      expect(chamadaApi, isFalse);
    });

    test('rejeita pedido sem endereço antes de chamar API', () async {
      var chamadaApi = false;
      final client = MockClient((_) async {
        chamadaApi = true;
        return http.Response('{}', 201);
      });

      final pedido = Pedido(
        produtos: [produto()],
        total: 25,
        latitude: -5.08,
        longitude: -42.8,
        endereco: ' ',
      );

      await expectLater(
        criarService(client: client).salvarPedido(pedido),
        throwsA(isA<Exception>()),
      );

      expect(chamadaApi, isFalse);
    });
  });
}
