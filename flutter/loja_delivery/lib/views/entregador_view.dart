
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../widgets/mapa_pedido_widget.dart';

import '../services/auth_service.dart';
import '../services/firebase_service.dart';

class EntregadorView extends StatefulWidget {
  const EntregadorView({super.key});

  @override
  State<EntregadorView> createState() => _EntregadorViewState();
}

class _EntregadorViewState extends State<EntregadorView> {
  static const Color corPrincipal = Color(0xFFFF6B35);
  static const Color corFundo = Color(0xFFF8F8FA);

  final AuthService authService = AuthService();
  final FirebaseService firebaseService = FirebaseService();

  final Set<String> pedidosAtualizando = {};

  bool saindo = false;

  Future<void> sair() async {
    if (saindo) return;

    setState(() => saindo = true);

    try {
      await authService.logout();
    } catch (erro) {
      if (!mounted) return;

      setState(() => saindo = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao sair da conta: $erro'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // Abre a navegação até o cliente.
  // O Google Maps utiliza a localização atual como origem.
  Future<void> abrirRota(
    dynamic latitude,
    dynamic longitude,
  ) async {
    final lat = latitude is num
        ? latitude.toDouble()
        : double.tryParse(latitude?.toString() ?? '');

    final lng = longitude is num
        ? longitude.toDouble()
        : double.tryParse(longitude?.toString() ?? '');

    if (lat == null ||
        lng == null ||
        lat < -90 ||
        lat > 90 ||
        lng < -180 ||
        lng > 180) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Este pedido não possui coordenadas válidas.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final url = Uri.https(
      'www.google.com',
      '/maps/dir/',
      {
        'api': '1',
        'destination': '$lat,$lng',
        'travelmode': 'driving',
      },
    );

    try {
      final abriu = await launchUrl(
        url,
        mode: LaunchMode.externalApplication,
      );

      if (!abriu && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não foi possível abrir o Google Maps.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (erro) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao abrir rota: $erro'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> atualizarStatus(
    String pedidoId,
    String status,
  ) async {
    if (pedidosAtualizando.contains(pedidoId)) return;

    setState(() => pedidosAtualizando.add(pedidoId));

    try {
      await firebaseService.atualizarStatusPedido(
        pedidoId: pedidoId,
        status: status,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Pedido atualizado: $status'),
          backgroundColor: Colors.green,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } on FirebaseException catch (erro) {
      if (!mounted) return;

      String mensagem;

      switch (erro.code) {
        case 'permission-denied':
          mensagem = 'Você não tem permissão para atualizar este pedido.';
          break;
        case 'not-found':
          mensagem = 'O pedido não foi encontrado.';
          break;
        case 'unavailable':
          mensagem = 'Sem conexão com o servidor. Tente novamente.';
          break;
        default:
          mensagem = erro.message ?? 'Erro ao atualizar o pedido.';
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(mensagem),
          backgroundColor: Colors.red,
        ),
      );
    } catch (erro) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao atualizar pedido: $erro'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => pedidosAtualizando.remove(pedidoId));
      }
    }
  }

  Color corDoStatus(String status) {
    switch (status) {
      case 'Recebido':
      case 'Pendente':
        return Colors.blueGrey;
      case 'Atribuído':
        return Colors.orange;
      case 'Aceito':
        return Colors.blue;
      case 'Saiu para entrega':
        return Colors.deepPurple;
      case 'Entregue':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  String proximoStatus(String status) {
    switch (status) {
      case 'Atribuído':
        return 'Aceito';
      case 'Aceito':
        return 'Saiu para entrega';
      case 'Saiu para entrega':
        return 'Entregue';
      default:
        return '';
    }
  }

  String textoDoBotao(String status) {
    switch (status) {
      case 'Atribuído':
        return 'Aceitar entrega';
      case 'Aceito':
        return 'Iniciar entrega';
      case 'Saiu para entrega':
        return 'Finalizar entrega';
      default:
        return '';
    }
  }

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

    final status = dados['status']?.toString() ?? 'Atribuído';

    final latitude = dados['latitude'];
    final longitude = dados['longitude'];

    final proximo = proximoStatus(status);
    final corStatus = corDoStatus(status);
    final atualizando = pedidosAtualizando.contains(pedidoId);

    final pedidoCurto = pedidoId.substring(
      0,
      pedidoId.length > 8 ? 8 : pedidoId.length,
    );

    return Card(
      elevation: 0,
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Color(0xFFEEEEEE)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: corPrincipal.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Icon(
                    Icons.receipt_long_rounded,
                    color: corPrincipal,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Pedido',
                        style: TextStyle(
                          color: Colors.grey,
                          fontSize: 12,
                        ),
                      ),
                      Text(
                        '#$pedidoCurto',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: corStatus.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Semantics(
                    label: 'Status do pedido: $status',
                    liveRegion: true,
                    child: Text(
                    status,
                    style: TextStyle(
                      color: corStatus,
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                    ),
                    ),
                  ),
                ),
              ],
            ),

            const Divider(height: 28),

            const Text(
              'Produtos',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 10),

            if (produtos.isEmpty)
              const Text(
                'Nenhum produto informado.',
                style: TextStyle(color: Colors.grey),
              )
            else
              ...produtos.map((item) {
                if (item is! Map) {
                  return const SizedBox.shrink();
                }

                final nome = item['nome']?.toString() ?? 'Produto';

                final quantidade = item['quantidade'] is num
                    ? (item['quantidade'] as num).toInt()
                    : 1;

                final preco = item['preco'] is num
                    ? (item['preco'] as num).toDouble()
                    : 0.0;

                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text('$nome (x$quantidade)'),
                      ),
                      Text(
                        'R\$ ${(preco * quantidade).toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                );
              }),

            const Divider(height: 26),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Total do pedido',
                  style: TextStyle(color: Colors.black54),
                ),
                Text(
                  'R\$ ${total.toStringAsFixed(2)}',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: corPrincipal,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),

            const Text(
              'Local de entrega',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 10),

            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: corFundo,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        color: corPrincipal,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Latitude: ${latitude ?? "Não informada"}',
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(
                        Icons.explore_outlined,
                        color: corPrincipal,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Longitude: ${longitude ?? "Não informada"}',
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            if (dados['endereco'] != null ||
                dados['complemento'] != null ||
                dados['referencia'] != null) ...[
              const SizedBox(height: 10),
              Text(
                dados['endereco']?.toString().isNotEmpty == true
                    ? dados['endereco'].toString()
                    : 'Endereço não informado',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              if (dados['complemento']?.toString().trim().isNotEmpty == true)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('Complemento: ${dados['complemento']}'),
                ),
              if (dados['referencia']?.toString().trim().isNotEmpty == true)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('Referência: ${dados['referencia']}'),
                ),
            ],

            if (status != 'Entregue' &&
                latitude is num &&
                longitude is num &&
                latitude >= -90 &&
                latitude <= 90 &&
                longitude >= -180 &&
                longitude <= 180) ...[
              const SizedBox(height: 14),
              const Text(
                'Mapa e rota da entrega',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              MapaPedidoWidget(
                key: ValueKey('mapa-$pedidoId'),
                pedidoId: pedidoId,
                latitudeDestino: latitude.toDouble(),
                longitudeDestino: longitude.toDouble(),
              ),
            ],

            // Abre navegação externa para orientação curva a curva.
            if (status != 'Entregue') ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: () => abrirRota(latitude, longitude),
                  icon: const Icon(Icons.map_outlined),
                  label: const Text('Traçar rota até o cliente'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: corPrincipal,
                    side: const BorderSide(color: corPrincipal),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                ),
              ),
            ],

            if (proximo.isNotEmpty) ...[
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: atualizando
                      ? null
                      : () => atualizarStatus(pedidoId, proximo),
                  icon: atualizando
                      ? const SizedBox(
                          width: 19,
                          height: 19,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.check_circle_outline),
                  label: Text(
                    atualizando
                        ? 'Atualizando...'
                        : textoDoBotao(status),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: corPrincipal,
                    disabledBackgroundColor: Colors.grey.shade400,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                ),
              ),
            ] else if (status == 'Entregue') ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.green.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.check_circle, color: Colors.green),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Entrega finalizada!',
                        style: TextStyle(
                          color: Colors.green,
                          fontWeight: FontWeight.bold,
                        ),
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

  Widget construirTituloSecao(
    String titulo,
    int quantidade,
    IconData icone,
    Color cor,
  ) {
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 12),
      child: Row(
        children: [
          Icon(icone, color: cor, size: 25),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              titulo,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF252525),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 11,
              vertical: 5,
            ),
            decoration: BoxDecoration(
              color: cor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '$quantidade',
              style: TextStyle(
                color: cor,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget construirMensagem(String mensagem) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        vertical: 28,
        horizontal: 16,
      ),
      child: Column(
        children: [
          const Icon(
            Icons.inbox_outlined,
            size: 42,
            color: Colors.grey,
          ),
          const SizedBox(height: 10),
          Text(
            mensagem,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.grey),
          ),
        ],
      ),
    );
  }

  Widget indicador(String valor, String titulo) {
    return Expanded(
      child: Column(
        children: [
          Text(
            valor,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 27,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            titulo,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
            ),
          ),
        ],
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

    return FocusTraversalGroup(
      child: Scaffold(
      backgroundColor: corFundo,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const Row(
          children: [
            Icon(Icons.delivery_dining, color: corPrincipal),
            SizedBox(width: 9),
            Text(
              'Área do Entregador',
              style: TextStyle(
                color: Color(0xFF252525),
                fontWeight: FontWeight.bold,
                fontSize: 19,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: saindo
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(
                    Icons.logout,
                    color: Color(0xFF555555),
                  ),
            tooltip: 'Sair da conta',
            onPressed: saindo ? null : sair,
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: firebaseService.listarPedidosEntregador(usuario.uid),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: corPrincipal),
            );
          }

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  'Erro ao carregar entregas:\n${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          final documentos = snapshot.data?.docs ?? [];

          final entregasPendentes = documentos.where((documento) {
            return documento.data()['status']?.toString() != 'Entregue';
          }).toList();

          final entregasConcluidas = documentos.where((documento) {
            return documento.data()['status']?.toString() == 'Entregue';
          }).toList();

          entregasPendentes.sort((a, b) {
            final dataA = a.data()['dataAtribuicao'];
            final dataB = b.data()['dataAtribuicao'];

            if (dataA is Timestamp && dataB is Timestamp) {
              return dataB.compareTo(dataA);
            }

            return 0;
          });

          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(18),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [
                      Color(0xFFFF6B35),
                      Color(0xFFFF925F),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Resumo das entregas',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        indicador(
                          '${entregasPendentes.length}',
                          'Pendentes',
                        ),
                        indicador(
                          '${entregasConcluidas.length}',
                          'Concluídas',
                        ),
                        indicador(
                          '${documentos.length}',
                          'Total',
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              construirTituloSecao(
                'Entregas pendentes',
                entregasPendentes.length,
                Icons.delivery_dining,
                corPrincipal,
              ),

              if (entregasPendentes.isEmpty)
                construirMensagem(
                  'Nenhuma entrega pendente no momento.',
                )
              else
                ...entregasPendentes.map((documento) {
                  return construirPedido(
                    documento.id,
                    documento.data(),
                  );
                }),

              const Divider(height: 30),

              construirTituloSecao(
                'Entregas concluídas',
                entregasConcluidas.length,
                Icons.check_circle_outline,
                Colors.green,
              ),

              if (entregasConcluidas.isEmpty)
                construirMensagem(
                  'Você ainda não possui entregas concluídas.',
                )
              else
                ...entregasConcluidas.map((documento) {
                  return construirPedido(
                    documento.id,
                    documento.data(),
                  );
                }),

              const SizedBox(height: 20),
            ],
          );
        },
      ),
    ),
    );
  }
}
