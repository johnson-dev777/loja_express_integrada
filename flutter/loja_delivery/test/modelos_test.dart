
import 'package:flutter_test/flutter_test.dart';
import 'package:loja_delivery/models/produto_model.dart';
import 'package:loja_delivery/models/pedido_model.dart';
import 'package:loja_delivery/models/usuario_model.dart';

void main() {
  group('Testes do modelo Produto', () {
    test('Deve criar um produto com os dados informados', () {
      final produto = Produto(
        id: 1,
        nome: 'Hamburguer',
        descricao: 'Hambúrguer artesanal',
        preco: 25.0,
        imagem: 'hamburguer.png',
      );

      expect(produto.id, 1);
      expect(produto.nome, 'Hamburguer');
      expect(produto.descricao, 'Hambúrguer artesanal');
      expect(produto.preco, 25.0);
      expect(produto.imagem, 'hamburguer.png');
      expect(produto.disponibilidade, isTrue);
    });

    test('Deve permitir produto indisponível', () {
      final produto = Produto(
        id: 2,
        nome: 'Pizza',
        descricao: 'Pizza de carne de sol',
        preco: 35.0,
        imagem: '',
        disponibilidade: false,
      );

      expect(produto.disponibilidade, isFalse);
    });

    test('Deve converter produto para Map', () {
      final produto = Produto(
        id: 3,
        nome: 'Refrigerante',
        descricao: 'Refrigerante 2 litros',
        preco: 10.0,
        imagem: 'refrigerante.png',
      );

      final mapa = produto.toMap();

      expect(mapa['id'], 3);
      expect(mapa['nome'], 'Refrigerante');
      expect(mapa['descricao'], 'Refrigerante 2 litros');
      expect(mapa['preco'], 10.0);
      expect(mapa['imagem'], 'refrigerante.png');
      expect(mapa['disponibilidade'], isTrue);
    });

    test('Deve converter Map para Produto', () {
      final produto = Produto.fromMap({
        'id': 1,
        'nome': 'Hamburguer',
        'descricao': 'Hambúrguer artesanal',
        'preco': 25,
        'imagem': 'hamburguer.png',
        'disponibilidade': true,
      });

      expect(produto.id, 1);
      expect(produto.nome, 'Hamburguer');
      expect(produto.preco, 25.0);
      expect(produto.disponibilidade, isTrue);
    });

    test('Deve aceitar ID e preço em formatos numéricos diferentes', () {
      final produto = Produto.fromMap({
        'id': 2.0,
        'nome': 'Pizza',
        'descricao': 'Pizza',
        'preco': 35,
        'imagem': '',
      });

      expect(produto.id, 2);
      expect(produto.preco, 35.0);
      expect(produto.disponibilidade, isTrue);
    });

    test('Deve utilizar valores padrão para campos opcionais ausentes', () {
      final produto = Produto.fromMap({
        'id': 4,
        'preco': 4.0,
      });

      expect(produto.nome, '');
      expect(produto.descricao, '');
      expect(produto.imagem, '');
      expect(produto.disponibilidade, isTrue);
    });

    test('Deve preservar disponibilidade false', () {
      final produto = Produto.fromMap({
        'id': 5,
        'nome': 'Produto indisponível',
        'descricao': '',
        'preco': 10,
        'imagem': '',
        'disponibilidade': false,
      });

      expect(produto.disponibilidade, isFalse);
    });

    test('Deve rejeitar ID ausente ou não numérico', () {
      expect(
        () => Produto.fromMap({
          'nome': 'Produto',
          'preco': 10,
        }),
        throwsA(isA<TypeError>()),
      );

      expect(
        () => Produto.fromMap({
          'id': 'abc',
          'preco': 10,
        }),
        throwsA(isA<TypeError>()),
      );
    });

    test('Deve rejeitar preço ausente ou não numérico', () {
      expect(
        () => Produto.fromMap({
          'id': 1,
          'nome': 'Produto',
        }),
        throwsA(isA<TypeError>()),
      );

      expect(
        () => Produto.fromMap({
          'id': 1,
          'preco': 'dez reais',
        }),
        throwsA(isA<TypeError>()),
      );
    });
  });

  group('Testes do modelo Pedido', () {
    final hamburguer = Produto(
      id: 1,
      nome: 'Hamburguer',
      descricao: 'Hambúrguer artesanal',
      preco: 25.0,
      imagem: '',
    );

    final pizza = Produto(
      id: 2,
      nome: 'Pizza',
      descricao: 'Pizza de carne de sol',
      preco: 35.0,
      imagem: '',
    );

    test('Deve criar um pedido com os dados informados', () {
      final pedido = Pedido(
        produtos: [hamburguer, pizza],
        total: 60.0,
        latitude: -5.087222,
        longitude: -42.796111,
        endereco: 'Rua de teste',
      );

      expect(pedido.produtos.length, 2);
      expect(pedido.total, 60.0);
      expect(pedido.latitude, -5.087222);
      expect(pedido.longitude, -42.796111);
      expect(pedido.endereco, 'Rua de teste');
    });

    test('Deve converter pedido para Map', () {
      final pedido = Pedido(
        produtos: [hamburguer, pizza],
        total: 60.0,
        latitude: -5.0,
        longitude: -42.0,
      );

      final mapa = pedido.toMap();

      expect(mapa['total'], 60.0);
      expect(mapa['latitude'], -5.0);
      expect(mapa['longitude'], -42.0);

      final produtos = mapa['produtos'] as List;

      expect(produtos.length, 2);
      expect(produtos[0]['id'], 1);
      expect(produtos[0]['quantidade'], 1);
      expect(produtos[1]['id'], 2);
      expect(produtos[1]['quantidade'], 1);
    });

    test('Deve agrupar produtos repetidos pelo ID', () {
      final pedido = Pedido(
        produtos: [
          hamburguer,
          hamburguer,
          hamburguer,
          pizza,
        ],
        total: 110.0,
        latitude: -5.0,
        longitude: -42.0,
      );

      final mapa = pedido.toMap();
      final produtos = mapa['produtos'] as List;

      expect(produtos.length, 2);
      expect(produtos[0]['id'], 1);
      expect(produtos[0]['quantidade'], 3);
      expect(produtos[1]['id'], 2);
      expect(produtos[1]['quantidade'], 1);
    });

    test('Deve remover espaços externos dos dados de endereço', () {
      final pedido = Pedido(
        produtos: [hamburguer],
        total: 25.0,
        latitude: -5.0,
        longitude: -42.0,
        endereco: '  Rua Central  ',
        complemento: '  Casa 2  ',
        referencia: '  Próximo à praça  ',
      );

      final mapa = pedido.toMap();

      expect(mapa['endereco'], 'Rua Central');
      expect(mapa['complemento'], 'Casa 2');
      expect(mapa['referencia'], 'Próximo à praça');
    });

    test('Deve utilizar endereço vazio por padrão', () {
      final pedido = Pedido(
        produtos: [hamburguer],
        total: 25.0,
        latitude: -5.0,
        longitude: -42.0,
      );

      final mapa = pedido.toMap();

      expect(mapa['endereco'], '');
      expect(mapa['complemento'], '');
      expect(mapa['referencia'], '');
    });

    test('Deve permitir pedido sem produtos no modelo', () {
      final pedido = Pedido(
        produtos: [],
        total: 0.0,
        latitude: 0.0,
        longitude: 0.0,
      );

      final mapa = pedido.toMap();

      expect(mapa['produtos'], isEmpty);
      expect(mapa['total'], 0.0);
    });

    test('Deve preservar o total recebido pelo construtor', () {
      final pedido = Pedido(
        produtos: [hamburguer, hamburguer],
        total: 49.90,
        latitude: -5.0,
        longitude: -42.0,
      );

      expect(pedido.toMap()['total'], 49.90);
    });
  });

  group('Testes do modelo UsuarioModel', () {
    test('Deve criar usuário com os dados informados', () {
      final usuario = UsuarioModel(
        uid: 'usuario123',
        nome: 'João',
        email: 'joao@email.com',
        perfil: 'cliente',
        ativo: true,
      );

      expect(usuario.uid, 'usuario123');
      expect(usuario.nome, 'João');
      expect(usuario.email, 'joao@email.com');
      expect(usuario.perfil, 'cliente');
      expect(usuario.ativo, isTrue);
    });

    test('Deve converter Map para UsuarioModel', () {
      final usuario = UsuarioModel.fromMap('uid123', {
        'nome': 'Maria',
        'email': 'maria@email.com',
        'perfil': 'admin',
        'ativo': true,
      });

      expect(usuario.uid, 'uid123');
      expect(usuario.nome, 'Maria');
      expect(usuario.email, 'maria@email.com');
      expect(usuario.perfil, 'admin');
      expect(usuario.ativo, isTrue);
    });

    test('Deve utilizar valores padrão para campos ausentes', () {
      final usuario = UsuarioModel.fromMap('uid456', {});

      expect(usuario.uid, 'uid456');
      expect(usuario.nome, '');
      expect(usuario.email, '');
      expect(usuario.perfil, 'cliente');
      expect(usuario.ativo, isTrue);
    });

    test('Deve preservar usuário inativo', () {
      final usuario = UsuarioModel.fromMap('uid789', {
        'nome': 'Entregador',
        'perfil': 'entregador',
        'ativo': false,
      });

      expect(usuario.perfil, 'entregador');
      expect(usuario.ativo, isFalse);
    });

    test('Deve converter UsuarioModel para Map', () {
      final usuario = UsuarioModel(
        uid: 'uid123',
        nome: 'Administrador',
        email: 'admin@email.com',
        perfil: 'admin',
        ativo: true,
      );

      final mapa = usuario.toMap();

      expect(mapa['nome'], 'Administrador');
      expect(mapa['email'], 'admin@email.com');
      expect(mapa['perfil'], 'admin');
      expect(mapa['ativo'], isTrue);
      expect(mapa.containsKey('uid'), isFalse);
    });

    test('Deve preservar os três perfis utilizados pelo sistema', () {
      for (final perfil in ['admin', 'cliente', 'entregador']) {
        final usuario = UsuarioModel.fromMap('uid-$perfil', {
          'perfil': perfil,
        });

        expect(usuario.perfil, perfil);
      }
    });
  });
}
