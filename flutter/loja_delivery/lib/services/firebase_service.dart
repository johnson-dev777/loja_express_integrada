import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import '../models/pedido_model.dart';
import '../models/produto_model.dart';

class FirebaseService {
  final FirebaseFirestore banco;
  final FirebaseAuth _auth;
  final http.Client _httpClient;
  final String _apiBaseUrl;

  static const Duration _timeoutApi = Duration(seconds: 35);

  /// As dependências podem ser substituídas nos testes.
  ///
  /// Na aplicação, FirebaseService() continua usando as instâncias reais.
  FirebaseService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    http.Client? httpClient,
    String? apiBaseUrl,
  }) : banco = firestore ?? FirebaseFirestore.instance,
       _auth = auth ?? FirebaseAuth.instance,
       _httpClient = httpClient ?? http.Client(),
       _apiBaseUrl = apiBaseUrl ??
           const String.fromEnvironment(
             'LOJA_EXPRESS_API_URL',
             defaultValue: 'http://10.0.2.2:8000',
           );

  User? get usuarioAtual => _auth.currentUser;

  Future<String> _obterTokenFirebase() async {
    final usuario = usuarioAtual;

    if (usuario == null) {
      throw Exception(
        'É necessário estar autenticado para realizar esta operação.',
      );
    }

    final token = await usuario.getIdToken();

    if (token == null || token.isEmpty) {
      throw Exception('Não foi possível obter a sessão de autenticação.');
    }

    return token;
  }

  Future<Map<String, dynamic>> _enviarPatchAutenticado({
    required String caminho,
    required Map<String, dynamic> dados,
  }) async {
    final token = await _obterTokenFirebase();
    final baseUrl = _apiBaseUrl.replaceFirst(RegExp(r'/+$'), '');
    final uri = Uri.parse('$baseUrl$caminho');

    final resposta = await _httpClient
        .patch(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode(dados),
        )
        .timeout(_timeoutApi);

    final retorno = _decodificarResposta(resposta.body);

    if (resposta.statusCode != 200) {
      final detalhe = retorno['detail']?.toString() ??
          'Não foi possível concluir a operação '
              '(HTTP ${resposta.statusCode}).';
      throw Exception(detalhe);
    }

    return retorno;
  }

  Map<String, dynamic> _decodificarResposta(String corpo) {
    try {
      final decodificado = jsonDecode(corpo);
      if (decodificado is Map<String, dynamic>) {
        return decodificado;
      }
    } catch (_) {
      // A API pode responder com um corpo que não seja JSON.
    }
    return {};
  }

  // =====================================================
  // PRODUTOS
  // =====================================================

  Stream<List<Produto>> listarProdutos() {
    return banco.collection('produtos').snapshots().map((snapshot) {
      final produtos = snapshot.docs
          .where((doc) {
            final dados = doc.data();
            final idValido =
                int.tryParse(dados['id']?.toString() ?? '') != null;
            final precoValido = dados['preco'] is num;
            final disponivel = dados['disponibilidade'] != false;
            return idValido && precoValido && disponivel;
          })
          .map((doc) => Produto.fromMap(doc.data()))
          .toList();

      produtos.sort((a, b) => a.nome.compareTo(b.nome));
      return produtos;
    });
  }

  Stream<List<Produto>> listarTodosProdutosAdmin() {
    return banco.collection('produtos').snapshots().map((snapshot) {
      final produtos = snapshot.docs
          .where((doc) {
            final dados = doc.data();
            return int.tryParse(dados['id']?.toString() ?? '') != null &&
                dados['preco'] is num;
          })
          .map((doc) => Produto.fromMap(doc.data()))
          .toList();

      produtos.sort((a, b) => a.nome.compareTo(b.nome));
      return produtos;
    });
  }

  Future<int> gerarIdProduto() async {
    final consulta = await banco.collection('produtos').get();
    var maiorId = 0;

    for (final documento in consulta.docs) {
      final id = int.tryParse(documento.data()['id']?.toString() ?? '');
      if (id != null && id > maiorId) {
        maiorId = id;
      }
    }

    return maiorId + 1;
  }

  Future<void> adicionarProduto(Produto produto) async {
    await banco
        .collection('produtos')
        .doc(produto.id.toString())
        .set(produto.toMap());
  }

  Future<void> atualizarDisponibilidadeProduto({
    required int id,
    required bool disponibilidade,
  }) async {
    await banco.collection('produtos').doc(id.toString()).update({
      'disponibilidade': disponibilidade,
    });
  }

  Future<void> removerProduto(int id) async {
    await banco.collection('produtos').doc(id.toString()).delete();
  }

  // =====================================================
  // PEDIDOS
  // =====================================================

  Stream<QuerySnapshot<Map<String, dynamic>>> listarPedidosEntregador(
    String entregadorUid,
  ) {
    return banco
        .collection('pedidos')
        .where('entregadorUid', isEqualTo: entregadorUid)
        .snapshots();
  }

  // =====================================================
  // CRIAÇÃO DE PEDIDO PELO FASTAPI
  // =====================================================

  Future<double> salvarPedido(Pedido pedido) async {
    if (usuarioAtual == null) {
      throw Exception('É necessário estar autenticado para fazer um pedido.');
    }

    if (pedido.produtos.isEmpty) {
      throw Exception('Adicione pelo menos um produto ao pedido.');
    }

    if (pedido.latitude < -90 ||
        pedido.latitude > 90 ||
        pedido.longitude < -180 ||
        pedido.longitude > 180) {
      throw Exception('A localização de entrega é inválida.');
    }

    if (pedido.endereco.trim().isEmpty) {
      throw Exception('Informe o endereço de entrega.');
    }

    final token = await _obterTokenFirebase();
    final dados = pedido.toMap();

    final produtos = (dados['produtos'] as List<dynamic>).map((item) {
      final produto = Map<String, dynamic>.from(item as Map);
      return <String, dynamic>{
        'produto_id': produto['id'],
        'quantidade': produto['quantidade'],
      };
    }).toList();

    final baseUrl = _apiBaseUrl.replaceFirst(RegExp(r'/+$'), '');
    final uri = Uri.parse('$baseUrl/integracao/loja-express/pedidos');

    final resposta = await _httpClient
        .post(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode({
            'itens': produtos,
            'latitude': pedido.latitude,
            'longitude': pedido.longitude,
            'endereco': pedido.endereco.trim(),
            'complemento': pedido.complemento.trim(),
            'referencia': pedido.referencia.trim(),
          }),
        )
        .timeout(_timeoutApi);

    final retorno = _decodificarResposta(resposta.body);

    if (resposta.statusCode != 201) {
      final detalhe = retorno['detail']?.toString() ??
          'Não foi possível criar o pedido '
              '(HTTP ${resposta.statusCode}).';
      throw Exception(detalhe);
    }

    final totalConfirmado = retorno['total'];
    if (totalConfirmado is! num) {
      throw Exception('A API não retornou o total confirmado do pedido.');
    }

    return totalConfirmado.toDouble();
  }

  // =====================================================
  // CONSULTAS DE PEDIDOS
  // =====================================================

  Stream<QuerySnapshot<Map<String, dynamic>>> listarPedidosCliente(
    String clienteUid,
  ) {
    return banco
        .collection('pedidos')
        .where('clienteUid', isEqualTo: clienteUid)
        .snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> listarPedidosAdmin() {
    return banco
        .collection('pedidos')
        .orderBy('dataPedido', descending: true)
        .snapshots();
  }

  // =====================================================
  // ENTREGADORES
  // =====================================================

  Future<QuerySnapshot<Map<String, dynamic>>> listarEntregadores() {
    return banco
        .collection('usuarios')
        .where('perfil', isEqualTo: 'entregador')
        .where('ativo', isEqualTo: true)
        .get();
  }

  Future<QuerySnapshot<Map<String, dynamic>>> listarEntregadoresDisponiveis() {
    return banco
        .collection('usuarios')
        .where('perfil', isEqualTo: 'entregador')
        .where('ativo', isEqualTo: true)
        .where('disponivel', isEqualTo: true)
        .get();
  }

  // =====================================================
  // ATRIBUIÇÃO DE PEDIDO PELO FASTAPI
  // =====================================================

  Future<void> atribuirEntregador({
    required String pedidoId,
    required String entregadorUid,
    required String entregadorNome,
  }) async {
    if (pedidoId.trim().isEmpty) {
      throw Exception('Identificador do pedido inválido.');
    }

    if (entregadorUid.trim().isEmpty) {
      throw Exception('Selecione um entregador válido.');
    }

    // O backend consulta o nome oficial do entregador no Firestore.
    // O parâmetro entregadorNome permanece para compatibilidade com as telas.
    await _enviarPatchAutenticado(
      caminho:
          '/integracao/loja-express/pedidos/${Uri.encodeComponent(pedidoId)}/atribuir',
      dados: {'entregador_uid': entregadorUid.trim()},
    );
  }

  // =====================================================
  // ATUALIZAÇÃO DE STATUS PELO FASTAPI
  // =====================================================

  Future<void> atualizarStatusPedido({
    required String pedidoId,
    required String status,
  }) async {
    if (pedidoId.trim().isEmpty) {
      throw Exception('Identificador do pedido inválido.');
    }

    const transicoesValidas = {
      'Atribuído': 'Aceito',
      'Aceito': 'Saiu para entrega',
      'Saiu para entrega': 'Entregue',
    };

    if (!transicoesValidas.values.contains(status)) {
      throw Exception('Status de entrega inválido.');
    }

    await _enviarPatchAutenticado(
      caminho:
          '/integracao/loja-express/pedidos/${Uri.encodeComponent(pedidoId)}/status',
      dados: {'status': status},
    );
  }
}
