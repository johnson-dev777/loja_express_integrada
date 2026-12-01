import 'package:loja_delivery/models/produto_model.dart';

class Pedido {
  final List<Produto> produtos;
  final double total;
  final double latitude;
  final double longitude;
  final String endereco;
  final String complemento;
  final String referencia;

  Pedido({
    required this.produtos,
    required this.total,
    required this.latitude,
    required this.longitude,
    this.endereco = '',
    this.complemento = '',
    this.referencia = '',
  });

  Map<String, dynamic> toMap() {
    final Map<int, Map<String, dynamic>> itens = {};

    for (final produto in produtos) {
      if (itens.containsKey(produto.id)) {
        itens[produto.id]!['quantidade'] =
            (itens[produto.id]!['quantidade'] as int) + 1;
      } else {
        itens[produto.id] = {
          ...produto.toMap(),
          'quantidade': 1,
        };
      }
    }

    return {
      'produtos': itens.values.toList(),
      'total': total,
      'latitude': latitude,
      'longitude': longitude,
      'endereco': endereco.trim(),
      'complemento': complemento.trim(),
      'referencia': referencia.trim(),
    };
  }
}
