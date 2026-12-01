class Produto {
  final int id;
  final String nome;
  final String descricao;
  final double preco;
  final String imagem;
  final bool disponibilidade;

  Produto({
    required this.id,
    required this.nome,
    required this.descricao,
    required this.preco,
    required this.imagem,
    this.disponibilidade = true,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'nome': nome,
      'descricao': descricao,
      'preco': preco,
      'imagem': imagem,
      'disponibilidade': disponibilidade,
    };
  }

  factory Produto.fromMap(Map<String, dynamic> dados) {
    return Produto(
      id: (dados['id'] as num).toInt(),
      nome: dados['nome']?.toString() ?? '',
      descricao: dados['descricao']?.toString() ?? '',
      preco: (dados['preco'] as num).toDouble(),
      imagem: dados['imagem']?.toString() ?? '',
      disponibilidade: dados['disponibilidade'] != false,
    );
  }
}