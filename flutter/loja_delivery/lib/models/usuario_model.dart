class UsuarioModel {
  final String uid;
  final String nome;
  final String email;
  final String perfil;
  final bool ativo;

  UsuarioModel({
    required this.uid,
    required this.nome,
    required this.email,
    required this.perfil,
    required this.ativo,
  });

  factory UsuarioModel.fromMap(
    String uid,
    Map<String, dynamic> dados,
  ) {
    return UsuarioModel(
      uid: uid,
      nome: dados['nome'] ?? '',
      email: dados['email'] ?? '',
      perfil: dados['perfil'] ?? 'cliente',
      ativo: dados['ativo'] ?? true,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'nome': nome,
      'email': email,
      'perfil': perfil,
      'ativo': ativo,
    };
  }
}