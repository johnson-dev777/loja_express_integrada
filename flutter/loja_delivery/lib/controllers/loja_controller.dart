import 'dart:async';

import 'package:flutter/material.dart';

import '../models/produto_model.dart';
import '../services/firebase_service.dart';

class LojaController extends ChangeNotifier {
  final FirebaseService firebaseService = FirebaseService();

  List<Produto> produtos = [];
  final List<Produto> carrinho = [];

  StreamSubscription<List<Produto>>? _assinatura;

  bool carregando = true;
  String? erro;

  LojaController() {
    carregarProdutos();
  }

  // Carrega produtos do Firestore em tempo real.
  void carregarProdutos() {
    _assinatura?.cancel();

    carregando = true;
    erro = null;
    notifyListeners();

    _assinatura = firebaseService.listarProdutos().listen(
      (lista) {
        produtos = lista;
        carregando = false;
        erro = null;
        notifyListeners();
      },
      onError: (e) {
        carregando = false;
        erro = e.toString();
        notifyListeners();
      },
    );
  }

  // Cadastra produto.
  Future<void> adicionarProduto(Produto produto) async {
    await firebaseService.adicionarProduto(produto);
  }

  // Exclui produto.
  Future<void> removerProduto(int id) async {
    await firebaseService.removerProduto(id);
  }

  // Adiciona uma unidade ao carrinho.
  void adicionarCarrinho(Produto produto) {
    carrinho.add(produto);
    notifyListeners();
  }

  // Consulta a quantidade de um produto.
  int quantidadeNoCarrinho(int id) {
    return carrinho.where((produto) => produto.id == id).length;
  }

  // Botão +.
  void aumentarQuantidade(Produto produto) {
    carrinho.add(produto);
    notifyListeners();
  }

  // Botão -.
  void diminuirQuantidade(Produto produto) {
    final index = carrinho.indexWhere((item) => item.id == produto.id);

    if (index != -1) {
      carrinho.removeAt(index);
      notifyListeners();
    }
  }

  // Remove todas as unidades de um produto.
  void removerProdutoCarrinho(Produto produto) {
    carrinho.removeWhere((item) => item.id == produto.id);

    notifyListeners();
  }

  // Calcula o valor total.
  double calcularTotal() {
    double total = 0;

    for (final produto in carrinho) {
      total += produto.preco;
    }

    return total;
  }

  @override
  void dispose() {
    _assinatura?.cancel();
    super.dispose();
  }

  void limparCarrinho() {}
}
