import 'package:flutter/material.dart';

import '../../models/produto_model.dart';
import '../../services/firebase_service.dart';

class ProdutosAdminView extends StatelessWidget {
  ProdutosAdminView({super.key});

  final FirebaseService firebaseService = FirebaseService();

  // Abre formulário de cadastro ou edição.
  void abrirFormulario(
    BuildContext context, {
    Produto? produto,
  }) {
    showDialog(
      context: context,
      builder: (context) {
        return FormularioProdutoDialog(
          produto: produto,
          firebaseService: firebaseService,
        );
      },
    );
  }

  // Confirma exclusão.
  Future<void> excluirProduto(
    BuildContext context,
    Produto produto,
  ) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Excluir produto'),
          content: Text(
            'Deseja realmente excluir "${produto.nome}"?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Excluir'),
            ),
          ],
        );
      },
    );

    if (confirmar != true) return;

    try {
      await firebaseService.removerProduto(produto.id);

      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Produto excluído com sucesso!'),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao excluir produto: $e'),
        ),
      );
    }
  }

  // Ativa ou desativa produto.
  Future<void> alterarDisponibilidade(
    BuildContext context,
    Produto produto,
    bool novoValor,
  ) async {
    try {
      await firebaseService.atualizarDisponibilidadeProduto(
        id: produto.id,
        disponibilidade: novoValor,
      );

      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            novoValor
                ? 'Produto disponibilizado!'
                : 'Produto indisponível!',
          ),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao alterar disponibilidade: $e'),
        ),
      );
    }
  }

  // Card de produto.
  Widget construirCard(
    BuildContext context,
    Produto produto,
  ) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Imagem
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    width: 95,
                    height: 95,
                    child: produto.imagem.isNotEmpty
                        ? Image.network(
                            produto.imagem,
                            semanticLabel: 'Imagem do produto ${produto.nome}',
                            excludeFromSemantics: false,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              return Container(
                                color: Colors.grey.shade200,
                                child: Semantics(
                                  label: 'Imagem do produto indisponível',
                                  child: Icon(
                                  Icons.fastfood,
                                  size: 40,
                                  color: Colors.grey,
                                ),
                                ),
                              );
                            },
                          )
                        : Container(
                            color: Colors.grey.shade200,
                            child: Semantics(
                              label: 'Imagem do produto não cadastrada',
                              child: Icon(
                              Icons.fastfood,
                              size: 40,
                              color: Colors.grey,
                            ),
                            ),
                          ),
                  ),
                ),

                const SizedBox(width: 12),

                // Informações
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        produto.nome,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 5),

                      Text(
                        produto.descricao,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.grey.shade700,
                        ),
                      ),

                      const SizedBox(height: 8),

                      Text(
                        'R\$ ${produto.preco.toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: Colors.green,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const Divider(height: 20),

            // Ações
            Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Switch(
                        value: produto.disponibilidade,
                        activeThumbColor: Colors.green,
                        onChanged: (valor) {
                          alterarDisponibilidade(
                            context,
                            produto,
                            valor,
                          );
                        },
                      ),

                      Expanded(
                        child: Text(
                          produto.disponibilidade
                              ? 'Disponível'
                              : 'Indisponível',
                          style: TextStyle(
                            color: produto.disponibilidade
                                ? Colors.green
                                : Colors.red,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                IconButton(
                  tooltip: 'Editar produto',
                  onPressed: () {
                    abrirFormulario(
                      context,
                      produto: produto,
                    );
                  },
                  icon: const Icon(
                    Icons.edit,
                    color: Colors.blue,
                  ),
                ),

                IconButton(
                  tooltip: 'Excluir produto',
                  onPressed: () {
                    excluirProduto(context, produto);
                  },
                  icon: const Icon(
                    Icons.delete,
                    color: Colors.red,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FocusTraversalGroup(child: Scaffold(
      appBar: AppBar(
        title: const Text('Gerenciar Produtos'),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
      ),

      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
        onPressed: () {
          abrirFormulario(context);
        },
        icon: const Icon(Icons.add),
        label: const Text('Novo produto'),
      ),

      body: StreamBuilder<List<Produto>>(
        stream: firebaseService.listarTodosProdutosAdmin(),

        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  'Erro ao carregar produtos:\n${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          final produtos = snapshot.data ?? [];

          if (produtos.isEmpty) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.fastfood_outlined,
                    size: 80,
                    color: Colors.grey,
                  ),

                  SizedBox(height: 15),

                  Text(
                    'Nenhum produto cadastrado.',
                    style: TextStyle(fontSize: 18),
                  ),

                  SizedBox(height: 8),

                  Text(
                    'Clique em "Novo produto" para cadastrar.',
                  ),
                ],
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(
              16,
              16,
              16,
              90,
            ),
            children: [
              Card(
                color: Colors.green.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.inventory_2,
                        color: Colors.green,
                        size: 32,
                      ),

                      const SizedBox(width: 12),

                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Produtos cadastrados',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),

                            Text(
                              '${produtos.length} produtos no catálogo',
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 12),

              ...produtos.map(
                (produto) => construirCard(
                  context,
                  produto,
                ),
              ),
            ],
          );
        },
      ),
    ));
  }
}

// =====================================================
// FORMULÁRIO DE CADASTRO E EDIÇÃO
// =====================================================

class FormularioProdutoDialog extends StatefulWidget {
  final Produto? produto;
  final FirebaseService firebaseService;

  const FormularioProdutoDialog({
    super.key,
    this.produto,
    required this.firebaseService,
  });

  @override
  State<FormularioProdutoDialog> createState() =>
      _FormularioProdutoDialogState();
}

class _FormularioProdutoDialogState
    extends State<FormularioProdutoDialog> {
  final formKey = GlobalKey<FormState>();

  late TextEditingController nomeController;
  late TextEditingController descricaoController;
  late TextEditingController precoController;
  late TextEditingController imagemController;

  bool disponibilidade = true;
  bool salvando = false;

  bool get editando => widget.produto != null;

  @override
  void initState() {
    super.initState();

    nomeController = TextEditingController(
      text: widget.produto?.nome ?? '',
    );

    descricaoController = TextEditingController(
      text: widget.produto?.descricao ?? '',
    );

    precoController = TextEditingController(
      text: widget.produto?.preco.toString() ?? '',
    );

    imagemController = TextEditingController(
      text: widget.produto?.imagem ?? '',
    );

    disponibilidade =
        widget.produto?.disponibilidade ?? true;
  }

  @override
  void dispose() {
    nomeController.dispose();
    descricaoController.dispose();
    precoController.dispose();
    imagemController.dispose();

    super.dispose();
  }

  Future<void> salvar() async {
    if (!formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      salvando = true;
    });

    try {
      final preco = double.parse(
        precoController.text.trim().replaceAll(',', '.'),
      );

      final id = widget.produto?.id ??
          await widget.firebaseService.gerarIdProduto();

      final produto = Produto(
        id: id,
        nome: nomeController.text.trim(),
        descricao: descricaoController.text.trim(),
        preco: preco,
        imagem: imagemController.text.trim(),
        disponibilidade: disponibilidade,
      );

      await widget.firebaseService.adicionarProduto(produto);

      if (!mounted) return;

      Navigator.pop(context);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            editando
                ? 'Produto atualizado com sucesso!'
                : 'Produto cadastrado com sucesso!',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao salvar produto: $e'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          salvando = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        editando ? 'Editar produto' : 'Cadastrar produto',
      ),

      content: SizedBox(
        width: 450,
        child: SingleChildScrollView(
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Nome
                TextFormField(
                  controller: nomeController,
                  decoration: const InputDecoration(
                    labelText: 'Nome do produto',
                    prefixIcon: Icon(Icons.fastfood),
                    border: OutlineInputBorder(),
                  ),
                  validator: (valor) {
                    if (valor == null || valor.trim().isEmpty) {
                      return 'Informe o nome do produto.';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 15),

                // Descrição
                TextFormField(
                  controller: descricaoController,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Descrição',
                    prefixIcon: Icon(Icons.description),
                    border: OutlineInputBorder(),
                  ),
                  validator: (valor) {
                    if (valor == null || valor.trim().isEmpty) {
                      return 'Informe a descrição.';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 15),

                // Preço
                TextFormField(
                  controller: precoController,
                  keyboardType:
                      const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Preço',
                    prefixText: 'R\$ ',
                    prefixIcon: Icon(Icons.attach_money),
                    border: OutlineInputBorder(),
                  ),
                  validator: (valor) {
                    if (valor == null || valor.trim().isEmpty) {
                      return 'Informe o preço.';
                    }

                    final preco = double.tryParse(
                      valor.trim().replaceAll(',', '.'),
                    );

                    if (preco == null || preco <= 0) {
                      return 'Informe um preço válido.';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 15),

                // URL da imagem
                TextFormField(
                  controller: imagemController,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: 'URL da imagem',
                    hintText: 'https://...',
                    prefixIcon: Icon(Icons.image),
                    border: OutlineInputBorder(),
                  ),
                  validator: (valor) {
                    if (valor == null || valor.trim().isEmpty) {
                      return null;
                    }

                    final uri = Uri.tryParse(valor.trim());

                    if (uri == null ||
                        !uri.hasScheme ||
                        !(uri.scheme == 'http' ||
                            uri.scheme == 'https')) {
                      return 'Informe uma URL válida.';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 10),

                // Disponibilidade
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Produto disponível'),
                  subtitle: const Text(
                    'Exibir este produto para os clientes',
                  ),
                  value: disponibilidade,
                  activeThumbColor: Colors.green,
                  onChanged: (valor) {
                    setState(() {
                      disponibilidade = valor;
                    });
                  },
                ),
              ],
            ),
          ),
        ),
      ),

      actions: [
        TextButton(
          onPressed: salvando
              ? null
              : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),

        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.green,
            foregroundColor: Colors.white,
          ),
          onPressed: salvando ? null : salvar,
          child: salvando
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(
                  editando ? 'Salvar alterações' : 'Cadastrar',
                ),
        ),
      ],
    );
  }
}