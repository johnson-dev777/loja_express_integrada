
import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/usuario_model.dart';

class UsuarioService {
  final FirebaseFirestore _db;

  // Permite utilizar o Firestore real no aplicativo
  // ou um Firestore simulado nos testes automatizados.
  UsuarioService({
    FirebaseFirestore? firestore,
  }) : _db = firestore ?? FirebaseFirestore.instance;

  // Buscar usuário pelo UID.
  Future<UsuarioModel?> buscarUsuario(String uid) async {
    final documento = await _db
        .collection('usuarios')
        .doc(uid)
        .get();

    if (!documento.exists) {
      return null;
    }

    final dados = documento.data();

    if (dados == null) {
      return null;
    }

    return UsuarioModel.fromMap(
      documento.id,
      dados,
    );
  }

  // Criar usuário.
  Future<void> criarUsuario(
    UsuarioModel usuario,
  ) async {
    await _db
        .collection('usuarios')
        .doc(usuario.uid)
        .set(usuario.toMap());
  }

  // Atualizar usuário.
  Future<void> atualizarUsuario(
    UsuarioModel usuario,
  ) async {
    await _db
        .collection('usuarios')
        .doc(usuario.uid)
        .update(usuario.toMap());
  }

  // Verificar se usuário está ativo.
  Future<bool> usuarioAtivo(String uid) async {
    final usuario = await buscarUsuario(uid);

    return usuario != null && usuario.ativo;
  }
}
