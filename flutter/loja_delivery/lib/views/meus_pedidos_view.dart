import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/firebase_service.dart';

class MeusPedidosView extends StatelessWidget {
  MeusPedidosView({super.key});

  final FirebaseService firebaseService = FirebaseService();

  // Etapas do pedido
  final List<String> etapas = [
    'Recebido',
    'Atribuído',
    'Aceito',
    'Saiu para entrega',
    'Entregue',
  ];

  // Ícones das etapas
  final List<IconData> iconesEtapas = [
    Icons.receipt_long,
    Icons.delivery_dining,
    Icons.check_circle_outline,
    Icons.directions_bike,
    Icons.home_filled,
  ];

  // Formata data e hora
  String formatarData(dynamic valor) {
    if (valor == null) {
      return 'Data não informada';
    }

    DateTime? data;

    if (valor is Timestamp) {
      data = valor.toDate();
    } else if (valor is DateTime) {
      data = valor;
    }

    if (data == null) {
      return 'Data não informada';
    }

    final dia = data.day.toString().padLeft(2, '0');
    final mes = data.month.toString().padLeft(2, '0');
    final ano = data.year.toString();

    final hora = data.hour.toString().padLeft(2, '0');
    final minuto = data.minute.toString().padLeft(2, '0');

    return '$dia/$mes/$ano às $hora:$minuto';
  }

  // Cor de cada status
  Color corStatus(String status) {
    switch (status) {
      case 'Recebido':
        return Colors.orange;

      case 'Atribuído':
        return Colors.blue;

      case 'Aceito':
        return Colors.indigo;

      case 'Saiu para entrega':
        return Colors.deepOrange;

      case 'Entregue':
        return Colors.green;

      default:
        return Colors.grey;
    }
  }

  // Índice da etapa atual
  int progressoStatus(String status) {
    switch (status) {
      case 'Recebido':
        return 0;

      case 'Atribuído':
        return 1;

      case 'Aceito':
        return 2;

      case 'Saiu para entrega':
        return 3;

      case 'Entregue':
        return 4;

      default:
        return 0;
    }
  }

  // Linha do tempo visual
  Widget construirLinhaDoTempo(String status) {
    final progresso = progressoStatus(status);

    return Column(
      children: List.generate(etapas.length, (index) {
        final concluida = index <= progresso;
        final atual = index == progresso;

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Ícone e linha vertical
            SizedBox(
              width: 40,
              child: Column(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: concluida
                          ? corStatus(status)
                          : Colors.grey.shade300,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      concluida
                          ? Icons.check
                          : iconesEtapas[index],
                      color: concluida
                          ? Colors.white
                          : Colors.grey.shade600,
                      size: 18,
                    ),
                  ),

                  if (index < etapas.length - 1)
                    Container(
                      width: 3,
                      height: 35,
                      color: index < progresso
                          ? corStatus(status)
                          : Colors.grey.shade300,
                    ),
                ],
              ),
            ),

            // Texto da etapa
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(
                  left: 8,
                  top: 5,
                  bottom: 20,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      etapas[index],
                      style: TextStyle(
                        fontWeight: atual || concluida
                            ? FontWeight.bold
                            : FontWeight.normal,
                        color: concluida
                            ? corStatus(status)
                            : Colors.grey,
                        fontSize: 15,
                      ),
                    ),

                    if (atual)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          status == 'Entregue'
                              ? 'Seu pedido foi entregue!'
                              : 'Etapa atual do seu pedido',
                          style: TextStyle(
                            fontSize: 12,
                            color: corStatus(status),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        );
      }),
    );
  }

  // Card do pedido
  Widget construirPedido(
    String pedidoId,
    Map<String, dynamic> dados,
  ) {
    final status = dados['status']?.toString() ?? 'Recebido';

    final produtos = dados['produtos'] is List
        ? dados['produtos'] as List<dynamic>
        : <dynamic>[];

    final total = dados['total'] is num
        ? (dados['total'] as num).toDouble()
        : 0.0;

    return Card(
      elevation: 3,
      margin: const EdgeInsets.only(bottom: 18),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Cabeçalho do pedido
            Row(
              children: [
                const Icon(
                  Icons.receipt_long,
                  color: Colors.green,
                  size: 28,
                ),

                const SizedBox(width: 10),

                Expanded(
                  child: Text(
                    'Pedido ${pedidoId.substring(0, pedidoId.length > 8 ? 8 : pedidoId.length)}',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),

                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: corStatus(status).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Semantics(
                    label: 'Status do pedido: $status',
                    liveRegion: true,
                    child: Text(
                      status,
                      style: TextStyle(
                        color: corStatus(status),
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),

            Text(
              'Data: ${formatarData(dados['dataPedido'])}',
              style: const TextStyle(
                color: Colors.grey,
              ),
            ),

            const Divider(height: 25),

            // Produtos
            const Text(
              'Produtos do pedido',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),

            const SizedBox(height: 10),

            ...produtos.map((item) {
              if (item is! Map) {
                return const SizedBox.shrink();
              }

              final nome = item['nome']?.toString() ?? 'Produto';

              final quantidade = item['quantidade'] is num
                  ? (item['quantidade'] as num).toInt()
                  : int.tryParse(
                      item['quantidade']?.toString() ?? '',
                    ) ?? 1;

              final preco = item['preco'] is num
                  ? (item['preco'] as num).toDouble()
                  : 0.0;

              // Calcula subtotal
              final subtotal = preco * quantidade;

              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '$nome (x$quantidade)',
                      ),
                    ),

                    Text(
                      'R\$ ${subtotal.toStringAsFixed(2)}',
                    ),
                  ],
                ),
              );
            }),

            const Divider(height: 25),

            // Total
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Total do pedido:',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                ),

                Text(
                  'R\$ ${total.toStringAsFixed(2)}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.green,
                  ),
                ),
              ],
            ),

            if (dados['endereco'] != null) ...[
              const SizedBox(height: 14),
              const Text(
                'Endereço de entrega',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 5),
              Text(dados['endereco'].toString()),
              if (dados['complemento']?.toString().trim().isNotEmpty == true)
                Text('Complemento: ${dados['complemento']}'),
              if (dados['referencia']?.toString().trim().isNotEmpty == true)
                Text('Referência: ${dados['referencia']}'),
            ],

            const SizedBox(height: 25),

            // Acompanhamento
            const Text(
              'Acompanhamento do pedido',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 18),

            construirLinhaDoTempo(status),

            // Nome do entregador
            if (dados['entregadorNome'] != null &&
                dados['entregadorNome'].toString().isNotEmpty) ...[
              const Divider(height: 25),

              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.green.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.delivery_dining,
                      size: 30,
                      color: Colors.green,
                    ),

                    const SizedBox(width: 10),

                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Seu entregador',
                            style: TextStyle(
                              color: Colors.grey,
                              fontSize: 12,
                            ),
                          ),

                          Text(
                            dados['entregadorNome'].toString(),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final usuario = FirebaseAuth.instance.currentUser;

    if (usuario == null) {
      return FocusTraversalGroup(child: const Scaffold(
        body: Center(
          child: Text('Usuário não autenticado.'),
        ),
      ));
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Meus Pedidos'),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
      ),

      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: firebaseService.listarPedidosCliente(
          usuario.uid,
        ),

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
                  'Erro ao carregar pedidos: ${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          final documentos = snapshot.data?.docs.toList() ?? [];

          // Ordena os pedidos mais recentes primeiro
          documentos.sort((a, b) {
            final dataA = a.data()['dataPedido'];
            final dataB = b.data()['dataPedido'];

            final data1 = dataA is Timestamp
                ? dataA.toDate()
                : DateTime(2000);

            final data2 = dataB is Timestamp
                ? dataB.toDate()
                : DateTime(2000);

            return data2.compareTo(data1);
          });

          if (documentos.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.receipt_long,
                      size: 80,
                      color: Colors.grey,
                    ),

                    SizedBox(height: 16),

                    Text(
                      'Você ainda não realizou pedidos.',
                      style: TextStyle(fontSize: 18),
                    ),

                    SizedBox(height: 8),

                    Text(
                      'Quando fizer um pedido, ele aparecerá aqui.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }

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
    );
  }
}