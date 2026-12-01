
import 'package:flutter/material.dart';

import '../controllers/loja_controller.dart';
import '../services/auth_service.dart';
import '../models/produto_model.dart';

import 'meus_pedidos_view.dart';
import 'mapa_view.dart';
import 'carrinho_view.dart';

class LojaView extends StatefulWidget {
  const LojaView({super.key});

  @override
  State<LojaView> createState() => _LojaViewState();
}

class _LojaViewState extends State<LojaView> {
  late final LojaController controller;
  final AuthService authService = AuthService();
  final TextEditingController pesquisaController =
      TextEditingController();

  String pesquisa = '';

  static const Color corPrincipal = Color(0xFFFF6B35);
  static const Color corFundo = Color(0xFFF8F8FA);

  @override
  void initState() {
    super.initState();

    controller = LojaController();
    controller.addListener(atualizarTela);
  }

  void atualizarTela() {
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> sair() async {
    await authService.logout();
  }

  @override
  void dispose() {
    controller.removeListener(atualizarTela);
    controller.dispose();
    pesquisaController.dispose();
    super.dispose();
  }

  List<Produto> get produtosFiltrados {
    if (pesquisa.trim().isEmpty) {
      return controller.produtos;
    }

    return controller.produtos.where((produto) {
      return produto.nome
              .toLowerCase()
              .contains(pesquisa.toLowerCase()) ||
          produto.descricao
              .toLowerCase()
              .contains(pesquisa.toLowerCase());
    }).toList();
  }

  void adicionarProduto(Produto produto) {
    controller.adicionarCarrinho(produto);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${produto.nome} adicionado ao carrinho!',
        ),
        backgroundColor: Colors.green.shade700,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void abrirCarrinho() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CarrinhoView(
          controller: controller,
        ),
      ),
    );
  }

  void abrirMapa() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const MapaView(),
      ),
    );
  }

  void abrirPedidos() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => MeusPedidosView(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FocusTraversalGroup(child: Scaffold(
      backgroundColor: corFundo,

      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0,
        centerTitle: false,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: corPrincipal.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.storefront,
                color: corPrincipal,
              ),
            ),
            const SizedBox(width: 10),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Loja Express',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
                Text(
                  'Seu pedido, do seu jeito',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Meu carrinho',
            onPressed: abrirCarrinho,
            icon: const Icon(
              Icons.shopping_cart_outlined,
              color: corPrincipal,
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Menu',
            icon: const Icon(Icons.more_vert),
            onSelected: (opcao) {
              switch (opcao) {
                case 'localizacao':
                  abrirMapa();
                  break;
                case 'pedidos':
                  abrirPedidos();
                  break;
                case 'sair':
                  sair();
                  break;
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'localizacao',
                child: Row(
                  children: [
                    Icon(Icons.location_on_outlined),
                    SizedBox(width: 10),
                    Text('Local de entrega'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'pedidos',
                child: Row(
                  children: [
                    Icon(Icons.receipt_long),
                    SizedBox(width: 10),
                    Text('Meus pedidos'),
                  ],
                ),
              ),
              PopupMenuDivider(),
              PopupMenuItem(
                value: 'sair',
                child: Row(
                  children: [
                    Icon(Icons.logout, color: Colors.red),
                    SizedBox(width: 10),
                    Text('Sair da conta'),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(width: 4),
        ],
      ),

      body: _construirConteudo(),
    ));
  }

  Widget _construirConteudo() {
    if (controller.carregando) {
      return const Center(
        child: CircularProgressIndicator(
          color: corPrincipal,
        ),
      );
    }

    if (controller.erro != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.cloud_off_outlined,
                size: 55,
                color: Colors.redAccent,
              ),
              const SizedBox(height: 16),
              const Text(
                'Não foi possível carregar os produtos',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 17,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                controller.erro!,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 18),
              ElevatedButton.icon(
                onPressed: controller.carregarProdutos,
                icon: const Icon(Icons.refresh),
                label: const Text('Tentar novamente'),
              ),
            ],
          ),
        ),
      );
    }

    final produtos = produtosFiltrados;

    return LayoutBuilder(
      builder: (context, constraints) {
        final largura = constraints.maxWidth;

        final colunas = largura >= 1000
            ? 4
            : largura >= 650
                ? 3
                : 2;

        return ListView(
          padding: const EdgeInsets.fromLTRB(
            16,
            18,
            16,
            28,
          ),
          children: [
            // Apresentação da loja.
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    Color(0xFFFF7A45),
                    Color(0xFFFF5722),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Bateu a fome?',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 23,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 7),
                        const Text(
                          'Encontre seus favoritos e peça agora!',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Text(
                            'Peça pelo Loja Express',
                            style: TextStyle(
                              color: corPrincipal,
                              fontWeight: FontWeight.bold,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.delivery_dining,
                    color: Colors.white,
                    size: 75,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 22),

            // Pesquisa de produtos.
            TextField(
              controller: pesquisaController,
              onChanged: (valor) {
                setState(() {
                  pesquisa = valor;
                });
              },
              decoration: InputDecoration(
                labelText: 'Buscar produtos',
                hintText: 'Digite o nome ou descrição do produto',
                prefixIcon: const Icon(
                  Icons.search,
                  color: corPrincipal,
                ),
                suffixIcon: pesquisa.isNotEmpty
                    ? IconButton(
                            tooltip: 'Limpar campo ou fechar',
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          pesquisaController.clear();
                          setState(() {
                            pesquisa = '';
                          });
                        },
                      )
                    : null,
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(
                  vertical: 15,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Título da seção.
            Row(
              mainAxisAlignment:
                  MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Nosso cardápio',
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF252525),
                  ),
                ),
                Text(
                  '${produtos.length} produtos',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.grey,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),

            if (produtos.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 45,
                ),
                child: Column(
                  children: [
                    const Icon(
                      Icons.search_off,
                      size: 55,
                      color: Colors.grey,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      pesquisa.isEmpty
                          ? 'Nenhum produto cadastrado.'
                          : 'Nenhum produto encontrado.',
                      style: const TextStyle(
                        color: Colors.grey,
                      ),
                    ),
                  ],
                ),
              )
            else
              GridView.builder(
                shrinkWrap: true,
                physics:
                    const NeverScrollableScrollPhysics(),
                itemCount: produtos.length,
                gridDelegate:
                    SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: colunas,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  mainAxisExtent: 270 * MediaQuery.textScalerOf(context).scale(1.0),
                ),
                itemBuilder: (context, index) {
                  final produto = produtos[index];

                  return _construirCardProduto(produto);
                },
              ),
          ],
        );
      },
    );
  }

  Widget _construirCardProduto(Produto produto) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Imagem do produto.
          Expanded(
            child: SizedBox(
              width: double.infinity,
              child: produto.imagem.trim().isNotEmpty
                  ? Image.network(
                      produto.imagem,
                      semanticLabel: 'Imagem do produto ${produto.nome}',
                      excludeFromSemantics: false,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stack) {
                        return _imagemPadrao();
                      },
                    )
                  : _imagemPadrao(),
            ),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(
              11,
              10,
              11,
              11,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  produto.nome,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),

                const SizedBox(height: 5),

                Text(
                  produto.descricao,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.grey,
                    fontSize: 11,
                  ),
                ),

                const SizedBox(height: 10),

                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'R\$ ${produto.preco.toStringAsFixed(2).replaceAll('.', ',')}',
                        style: const TextStyle(
                          color: corPrincipal,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ),

                    Material(
                      color: corPrincipal,
                      borderRadius: BorderRadius.circular(10),
                      child: Semantics(
                        button: true,
                        label: 'Adicionar ${produto.nome} ao carrinho',
                        hint: 'Adiciona uma unidade deste produto',
                        child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => adicionarProduto(produto),
                        child: const Padding(
                          padding: EdgeInsets.all(8),
                          child: Icon(
                            Icons.add_shopping_cart,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                      ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _imagemPadrao() {
    return Container(
      color: const Color(0xFFFFF0E9),
      alignment: Alignment.center,
      child: Semantics(
        label: 'Imagem não disponível para este produto',
        child: Icon(
        Icons.fastfood,
        color: corPrincipal,
        size: 55,
      ),
      ),
    );
  }
}
