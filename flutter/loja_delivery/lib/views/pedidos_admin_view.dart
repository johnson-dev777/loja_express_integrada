
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/firebase_service.dart';

class PedidosAdminView extends StatefulWidget {
  const PedidosAdminView({super.key});

  @override
  State<PedidosAdminView> createState() => _PedidosAdminViewState();
}

class _PedidosAdminViewState extends State<PedidosAdminView> {
  final FirebaseService firebaseService = FirebaseService();

  // =====================================================
  // DATA
  // =====================================================

  String formatarData(dynamic valor) {
    if (valor is Timestamp) {
      final data = valor.toDate();

      final dia = data.day.toString().padLeft(2, '0');
      final mes = data.month.toString().padLeft(2, '0');
      final ano = data.year.toString();

      final hora = data.hour.toString().padLeft(2, '0');
      final minuto = data.minute.toString().padLeft(2, '0');

      return '$dia/$mes/$ano às $hora:$minuto';
    }

    if (valor is DateTime) {
      final dia = valor.day.toString().padLeft(2, '0');
      final mes = valor.month.toString().padLeft(2, '0');
      final ano = valor.year.toString();

      final hora = valor.hour.toString().padLeft(2, '0');
      final minuto = valor.minute.toString().padLeft(2, '0');

      return '$dia/$mes/$ano às $hora:$minuto';
    }

    return 'Data não informada';
  }

  // =====================================================
  // ATRIBUIR ENTREGADOR
  // =====================================================

  Future<void> atribuirPedido(String pedidoId) async {
    try {
      final consulta = await firebaseService.listarEntregadores();

      final entregadoresDisponiveis = consulta.docs.where((documento) {
        final dados = documento.data();

        return dados['perfil'] == 'entregador' &&
            dados['ativo'] == true &&
            dados['disponivel'] == true;
      }).toList();

      if (!mounted) return;

      if (entregadoresDisponiveis.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Nenhum entregador ativo e disponível no momento.',
            ),
            backgroundColor: Colors.orange,
          ),
        );

        return;
      }

      String? entregadorSelecionado;
      String? nomeSelecionado;
      bool atribuindo = false;

      await showDialog(
        context: context,
        builder: (dialogContext) {
          return StatefulBuilder(
            builder: (contextDialog, atualizarDialog) {
              return AlertDialog(
                title: const Text('Atribuir entregador'),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Selecione o entregador responsável por este pedido:',
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: entregadorSelecionado,
                      decoration: const InputDecoration(
                        labelText: 'Entregador',
                        border: OutlineInputBorder(),
                      ),
                      items: entregadoresDisponiveis.map((documento) {
                        final dados = documento.data();

                        final nome =
                            dados['nome']?.toString() ?? 'Sem nome';

                        return DropdownMenuItem<String>(
                          value: documento.id,
                          child: Row(
                            children: [
                              const Icon(
                                Icons.circle,
                                color: Colors.green,
                                size: 10,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  nome,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Text(
                                'Disponível',
                                style: TextStyle(
                                  color: Colors.green,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                      onChanged: atribuindo
                          ? null
                          : (valor) {
                              atualizarDialog(() {
                                entregadorSelecionado = valor;

                                if (valor != null) {
                                  final documento =
                                      entregadoresDisponiveis.firstWhere(
                                    (doc) => doc.id == valor,
                                  );

                                  nomeSelecionado =
                                      documento.data()['nome']?.toString() ??
                                          'Entregador';
                                }
                              });
                            },
                    ),
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: atribuindo
                        ? null
                        : () {
                            Navigator.pop(dialogContext);
                          },
                    child: const Text('Cancelar'),
                  ),
                  ElevatedButton(
                    onPressed: entregadorSelecionado == null || atribuindo
                        ? null
                        : () async {
                            atualizarDialog(() {
                              atribuindo = true;
                            });

                            try {
                              await firebaseService.atribuirEntregador(
                                pedidoId: pedidoId,
                                entregadorUid: entregadorSelecionado!,
                                entregadorNome:
                                    nomeSelecionado ?? 'Entregador',
                              );

                              if (!dialogContext.mounted) return;

                              Navigator.pop(dialogContext);

                              if (!mounted) return;

                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Entregador atribuído com sucesso!',
                                  ),
                                  backgroundColor: Colors.green,
                                ),
                              );
                            } catch (erro) {
                              if (!dialogContext.mounted) return;

                              atualizarDialog(() {
                                atribuindo = false;
                              });

                              ScaffoldMessenger.of(dialogContext).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Erro ao atribuir entregador: $erro',
                                  ),
                                ),
                              );
                            }
                          },
                    child: atribuindo
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                            ),
                          )
                        : const Text('Atribuir'),
                  ),
                ],
              );
            },
          );
        },
      );
    } catch (erro) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Erro ao buscar entregadores: $erro',
          ),
        ),
      );
    }
  }

  // =====================================================
  // PRODUTOS DO PEDIDO
  // =====================================================

  Widget construirProdutos(List<dynamic> produtos) {
    if (produtos.isEmpty) {
      return const Text('Nenhum produto informado.');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: produtos.map((item) {
        if (item is! Map) {
          return const SizedBox.shrink();
        }

        final nome = item['nome']?.toString() ?? 'Produto';
        final quantidade = item['quantidade'] ?? 1;
        final preco = item['preco'];

        final precoTexto = preco is num
            ? preco.toStringAsFixed(2)
            : '0,00';

        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            children: [
              Expanded(
                child: Text('$nome (x$quantidade)'),
              ),
              Text('R\$ $precoTexto'),
            ],
          ),
        );
      }).toList(),
    );
  }

  // =====================================================
  // INFORMAÇÃO DO ENTREGADOR
  // =====================================================

  Widget construirInformacaoEntregador({
    required String nome,
    required String status,
  }) {
    final entregue = status == 'Entregue';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: entregue
            ? Colors.green.withValues(alpha: 0.08)
            : Colors.blue.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: entregue
              ? Colors.green.withValues(alpha: 0.25)
              : Colors.blue.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            entregue ? Icons.verified : Icons.delivery_dining,
            color: entregue ? Colors.green : Colors.blue,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Entregador responsável: $nome',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  entregue
                      ? 'Entrega concluída. O entregador não pode ser alterado.'
                      : 'Entregador já atribuído. A substituição não é permitida.',
                  style: TextStyle(
                    fontSize: 12,
                    color: entregue ? Colors.green.shade800 : Colors.blue.shade800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // =====================================================
  // CARD DO PEDIDO
  // =====================================================

  Widget construirPedido(
    String pedidoId,
    Map<String, dynamic> dados,
  ) {
    final produtos = dados['produtos'] is List
        ? dados['produtos'] as List<dynamic>
        : <dynamic>[];

    final total = dados['total'] is num
        ? (dados['total'] as num).toDouble()
        : 0.0;

    final status = dados['status']?.toString() ?? 'Recebido';

    final entregadorNome =
        dados['entregadorNome']?.toString().trim() ?? '';

    final entregadorUid =
        dados['entregadorUid']?.toString().trim() ?? '';

    final possuiEntregador =
        entregadorUid.isNotEmpty || entregadorNome.isNotEmpty;

    final latitude = dados['latitude'];
    final longitude = dados['longitude'];

    // A atribuição inicial só pode acontecer em pedido recebido
    // e que ainda não tenha entregador associado.
    final podeAtribuir =
        status == 'Recebido' && !possuiEntregador;

    final nomeExibido = entregadorNome.isNotEmpty
        ? entregadorNome
        : 'Responsável já registrado';

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // CABEÇALHO
            Row(
              children: [
                const Icon(
                  Icons.receipt_long,
                  color: Colors.blue,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Pedido ${pedidoId.substring(0, pedidoId.length > 8 ? 8 : pedidoId.length)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
                Semantics(
                  label: 'Status do pedido: $status',
                  liveRegion: true,
                  child: Chip(
                    label: Text(status),
                    backgroundColor: status == 'Entregue'
                        ? Colors.green.shade50
                        : Colors.blue.shade50,
                  ),
                ),
              ],
            ),

            const Divider(),

            // DATA
            Text(
              'Data: ${formatarData(dados['dataPedido'])}',
            ),

            const SizedBox(height: 12),

            // PRODUTOS
            const Text(
              'Produtos:',
              style: TextStyle(
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 6),

            construirProdutos(produtos),

            const Divider(),

            // TOTAL
            Text(
              'Total: R\$ ${total.toStringAsFixed(2)}',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.green,
              ),
            ),

            const SizedBox(height: 12),

            // LOCAL DE ENTREGA
            const Text(
              'Local de entrega:',
              style: TextStyle(
                fontWeight: FontWeight.bold,
              ),
            ),

            Text(
              'Latitude: ${latitude ?? "Não informada"}',
            ),

            Text(
              'Longitude: ${longitude ?? "Não informada"}',
            ),

            if (dados['endereco'] != null) ...[
              const SizedBox(height: 8),
              Text(
                'Endereço: ${dados['endereco']}',
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (dados['complemento']?.toString().trim().isNotEmpty == true)
                Text('Complemento: ${dados['complemento']}'),
              if (dados['referencia']?.toString().trim().isNotEmpty == true)
                Text('Referência: ${dados['referencia']}'),
            ],

            const SizedBox(height: 12),

            // ENTREGADOR RESPONSÁVEL
            if (possuiEntregador) ...[
              construirInformacaoEntregador(
                nome: nomeExibido,
                status: status,
              ),
              const SizedBox(height: 12),
            ],

            // ATRIBUIÇÃO INICIAL
            if (podeAtribuir)
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => atribuirPedido(pedidoId),
                  icon: const Icon(Icons.delivery_dining),
                  label: const Text('Atribuir entregador'),
                ),
              )
            else if (!possuiEntregador && status != 'Recebido')
              const Text(
                'Não é possível atribuir entregador neste estágio do pedido.',
                style: TextStyle(
                  color: Colors.grey,
                  fontWeight: FontWeight.w500,
                ),
              ),
          ],
        ),
      ),
    );
  }

  // =====================================================
  // TELA PRINCIPAL
  // =====================================================

  @override
  Widget build(BuildContext context) {
    return FocusTraversalGroup(
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Gerenciar pedidos'),
          backgroundColor: Colors.blue,
          foregroundColor: Colors.white,
        ),
        body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: firebaseService.listarPedidosAdmin(),
          builder: (context, snapshot) {
            // CARREGANDO
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(),
              );
            }

            // ERRO
            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    'Erro ao carregar pedidos: ${snapshot.error}',
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }

            final documentos = snapshot.data?.docs ?? [];

            // LISTA VAZIA
            if (documentos.isEmpty) {
              return const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.receipt_long,
                      size: 70,
                      color: Colors.grey,
                    ),
                    SizedBox(height: 15),
                    Text(
                      'Nenhum pedido encontrado.',
                      style: TextStyle(
                        fontSize: 18,
                      ),
                    ),
                  ],
                ),
              );
            }

            // LISTA DE PEDIDOS
            return ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: documentos.length,
              itemBuilder: (context, index) {
                final documento = documentos[index];

                return construirPedido(
                  documento.id,
                  documento.data(),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
