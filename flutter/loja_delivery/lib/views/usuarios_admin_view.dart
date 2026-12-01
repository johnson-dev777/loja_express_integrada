
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/auth_service.dart';

class UsuariosAdminView extends StatefulWidget {
  final String perfil;
  final String titulo;

  const UsuariosAdminView({
    super.key,
    required this.perfil,
    required this.titulo,
  });

  @override
  State<UsuariosAdminView> createState() => _UsuariosAdminViewState();
}

class _UsuariosAdminViewState extends State<UsuariosAdminView> {
  static const Color corPrincipal = Color(0xFFFF6B35);
  static const Color corFundo = Color(0xFFF8F8FA);

  final FirebaseFirestore firestore = FirebaseFirestore.instance;
  final AuthService authService = AuthService();

  final TextEditingController pesquisaController = TextEditingController();

  String pesquisa = '';
  String filtro = 'Todos';

  @override
  void dispose() {
    pesquisaController.dispose();
    super.dispose();
  }

  Future<void> cadastrarEntregador() async {
    final formKey = GlobalKey<FormState>();

    final nomeController = TextEditingController();
    final emailController = TextEditingController();
    final telefoneController = TextEditingController();
    final senhaController = TextEditingController();

    bool carregando = false;
    bool ocultarSenha = true;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, atualizarDialog) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: const Text('Cadastrar entregador'),
              content: SizedBox(
                width: 420,
                child: SingleChildScrollView(
                  child: Form(
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.delivery_dining,
                          color: corPrincipal,
                          size: 48,
                        ),
                        const SizedBox(height: 16),

                        TextFormField(
                          controller: nomeController,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                            labelText: 'Nome completo',
                            prefixIcon: Icon(Icons.person_outline),
                            border: OutlineInputBorder(),
                          ),
                          validator: (valor) {
                            if (valor == null || valor.trim().isEmpty) {
                              return 'Informe o nome.';
                            }
                            return null;
                          },
                        ),

                        const SizedBox(height: 12),

                        TextFormField(
                          controller: emailController,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            labelText: 'E-mail',
                            prefixIcon: Icon(Icons.email_outlined),
                            border: OutlineInputBorder(),
                          ),
                          validator: (valor) {
                            if (valor == null || !valor.contains('@')) {
                              return 'Informe um e-mail válido.';
                            }
                            return null;
                          },
                        ),

                        const SizedBox(height: 12),

                        TextFormField(
                          controller: telefoneController,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(
                            labelText: 'Telefone',
                            prefixIcon: Icon(Icons.phone_outlined),
                            border: OutlineInputBorder(),
                          ),
                          validator: (valor) {
                            if (valor == null || valor.trim().isEmpty) {
                              return 'Informe o telefone.';
                            }
                            return null;
                          },
                        ),

                        const SizedBox(height: 12),

                        TextFormField(
                          controller: senhaController,
                          obscureText: ocultarSenha,
                          decoration: InputDecoration(
                            labelText: 'Senha inicial',
                            prefixIcon: const Icon(Icons.lock_outline),
                            border: const OutlineInputBorder(),
                            suffixIcon: IconButton(
                            tooltip: ocultarSenha ? 'Mostrar senha' : 'Ocultar senha',
                              onPressed: () {
                                atualizarDialog(() {
                                  ocultarSenha = !ocultarSenha;
                                });
                              },
                              icon: Icon(
                                ocultarSenha
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                            ),
                          ),
                          validator: (valor) {
                            if (valor == null || valor.length < 6) {
                              return 'A senha deve ter pelo menos 6 caracteres.';
                            }
                            return null;
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: carregando
                      ? null
                      : () => Navigator.pop(dialogContext),
                  child: const Text('Cancelar'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: corPrincipal,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: carregando
                      ? null
                      : () async {
                          if (!formKey.currentState!.validate()) {
                            return;
                          }

                          atualizarDialog(() {
                            carregando = true;
                          });

                          try {
                            await authService.cadastrarEntregador(
                              nome: nomeController.text,
                              email: emailController.text,
                              telefone: telefoneController.text,
                              senha: senhaController.text,
                            );

                            if (!mounted) return;

                            // ignore: use_build_context_synchronously
                            Navigator.pop(dialogContext);

                            ScaffoldMessenger.of(this.context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Entregador cadastrado com sucesso!',
                                ),
                                backgroundColor: Colors.green,
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          } on FirebaseAuthException catch (erro) {
                            atualizarDialog(() {
                              carregando = false;
                            });

                            String mensagem;

                            switch (erro.code) {
                              case 'email-already-in-use':
                                mensagem = 'Este e-mail já está cadastrado.';
                                break;
                              case 'invalid-email':
                                mensagem = 'O e-mail informado é inválido.';
                                break;
                              case 'weak-password':
                                mensagem = 'A senha é muito fraca.';
                                break;
                              case 'network-request-failed':
                                mensagem = 'Verifique sua conexão com a internet.';
                                break;
                              default:
                                mensagem = erro.message ??
                                    'Não foi possível cadastrar o entregador.';
                            }

                            ScaffoldMessenger.of(this.context).showSnackBar(
                              SnackBar(
                                content: Text(mensagem),
                                backgroundColor: Colors.red,
                              ),
                            );
                          } catch (erro) {
                            atualizarDialog(() {
                              carregando = false;
                            });

                            ScaffoldMessenger.of(this.context).showSnackBar(
                              SnackBar(
                                content: Text('Erro: $erro'),
                                backgroundColor: Colors.red,
                              ),
                            );
                          }
                        },
                  child: carregando
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Cadastrar'),
                ),
              ],
            );
          },
        );
      },
    );

    nomeController.dispose();
    emailController.dispose();
    telefoneController.dispose();
    senhaController.dispose();
  }

  Future<void> alterarSituacao(
    String uid,
    String nome,
    bool ativo,
  ) async {
    final novaSituacao = !ativo;

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(
            novaSituacao ? 'Ativar conta?' : 'Desativar conta?',
          ),
          content: Text(
            novaSituacao
                ? 'Deseja reativar a conta de $nome?'
                : 'Deseja desativar a conta de $nome? O usuário perderá acesso ao aplicativo.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: novaSituacao ? Colors.green : Colors.red,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(context, true),
              child: Text(novaSituacao ? 'Ativar' : 'Desativar'),
            ),
          ],
        );
      },
    );

    if (confirmar != true) return;

    try {
      await firestore.collection('usuarios').doc(uid).update({
        'ativo': novaSituacao,
      });

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            novaSituacao
                ? 'Conta de $nome ativada.'
                : 'Conta de $nome desativada.',
          ),
          backgroundColor: novaSituacao ? Colors.green : Colors.orange,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (erro) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Não foi possível alterar a conta: $erro'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void mostrarDetalhes(
    BuildContext context,
    Map<String, dynamic> dados,
    String uid,
  ) {
    final nome = dados['nome']?.toString() ?? 'Nome não informado';
    final email = dados['email']?.toString() ?? 'E-mail não informado';
    final telefone = dados['telefone']?.toString() ?? 'Não informado';
    final ativo = dados['ativo'] == true;
    final disponivel = dados['disponivel'] == true;

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(nome),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _linhaDetalhe(Icons.email_outlined, email),
              const SizedBox(height: 12),
              _linhaDetalhe(Icons.phone_outlined, telefone),
              const SizedBox(height: 12),
              _linhaDetalhe(
                Icons.verified_user_outlined,
                ativo ? 'Conta ativa' : 'Conta inativa',
              ),
              if (widget.perfil == 'entregador') ...[
                const SizedBox(height: 12),
                _linhaDetalhe(
                  Icons.delivery_dining,
                  disponivel ? 'Disponível para entregas' : 'Indisponível',
                ),
              ],
              const SizedBox(height: 12),
              const Text(
                'UID do usuário',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 4),
              SelectableText(
                uid,
                style: const TextStyle(fontSize: 11),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text(
                'Fechar',
                style: TextStyle(color: corPrincipal),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _linhaDetalhe(IconData icone, String texto) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icone, size: 19, color: corPrincipal),
        const SizedBox(width: 10),
        Expanded(child: Text(texto)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return FocusTraversalGroup(child: Scaffold(
      backgroundColor: corFundo,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black87),
        title: Text(
          widget.titulo,
          style: const TextStyle(
            color: Color(0xFF252525),
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          if (widget.perfil == 'entregador')
            IconButton(
              tooltip: 'Cadastrar entregador',
              onPressed: cadastrarEntregador,
              icon: const Icon(
                Icons.person_add_alt_1,
                color: corPrincipal,
              ),
            ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: firestore
            .collection('usuarios')
            .where('perfil', isEqualTo: widget.perfil)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: corPrincipal),
            );
          }

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Não foi possível carregar os usuários.\n${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          final documentos = snapshot.data?.docs ?? [];

          final totalAtivos = documentos.where(
            (doc) => doc.data()['ativo'] == true,
          ).length;

          final totalInativos = documentos.length - totalAtivos;

          final usuarios = documentos.where((documento) {
            final dados = documento.data();

            final nome = (dados['nome'] ?? '').toString().toLowerCase();
            final email = (dados['email'] ?? '').toString().toLowerCase();
            final telefone =
                (dados['telefone'] ?? '').toString().toLowerCase();

            final correspondePesquisa = nome.contains(pesquisa) ||
                email.contains(pesquisa) ||
                telefone.contains(pesquisa);

            final ativo = dados['ativo'] == true;

            final correspondeFiltro = filtro == 'Todos' ||
                (filtro == 'Ativos' && ativo) ||
                (filtro == 'Inativos' && !ativo);

            return correspondePesquisa && correspondeFiltro;
          }).toList();

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [
                        Color(0xFFFF6B35),
                        Color(0xFFFF925F),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _indicador(
                          documentos.length.toString(),
                          'Total',
                        ),
                      ),
                      Expanded(
                        child: _indicador(
                          totalAtivos.toString(),
                          'Ativos',
                        ),
                      ),
                      Expanded(
                        child: _indicador(
                          totalInativos.toString(),
                          'Inativos',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
                child: TextField(
                  controller: pesquisaController,
                  onChanged: (valor) {
                    setState(() {
                      pesquisa = valor.trim().toLowerCase();
                    });
                  },
                  decoration: InputDecoration(
                    hintText: 'Pesquisar por nome, e-mail ou telefone',
                    prefixIcon: const Icon(Icons.search, color: corPrincipal),
                    suffixIcon: pesquisa.isNotEmpty
                        ? IconButton(
                            tooltip: 'Limpar campo ou fechar',
                            onPressed: () {
                              pesquisaController.clear();
                              setState(() => pesquisa = '');
                            },
                            icon: const Icon(Icons.close),
                          )
                        : null,
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    _filtroBotao('Todos'),
                    const SizedBox(width: 8),
                    _filtroBotao('Ativos'),
                    const SizedBox(width: 8),
                    _filtroBotao('Inativos'),
                  ],
                ),
              ),
              Expanded(
                child: usuarios.isEmpty
                    ? _mensagemVazia()
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(18, 8, 18, 20),
                        itemCount: usuarios.length,
                        itemBuilder: (context, index) {
                          final documento = usuarios[index];

                          return _cartaoUsuario(
                            context,
                            documento.id,
                            documento.data(),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
      floatingActionButton: widget.perfil == 'entregador'
          ? FloatingActionButton.extended(
              onPressed: cadastrarEntregador,
              backgroundColor: corPrincipal,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.person_add_alt_1),
              label: const Text('Novo entregador'),
            )
          : null,
    ));
  }

  Widget _indicador(String valor, String titulo) {
    return Column(
      children: [
        Text(
          valor,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 25,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          titulo,
          style: const TextStyle(color: Colors.white, fontSize: 12),
        ),
      ],
    );
  }

  Widget _filtroBotao(String titulo) {
    final selecionado = filtro == titulo;

    return Expanded(
      child: Semantics(
        button: true,
        selected: selecionado,
        label: 'Filtrar usuários: $titulo',
        child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => setState(() => filtro = titulo),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selecionado ? corPrincipal : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selecionado ? corPrincipal : Colors.grey.shade300,
            ),
          ),
          child: Text(
            titulo,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: selecionado ? Colors.white : Colors.black54,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
        ),
        ),
      ),
    );
  }

  Widget _cartaoUsuario(
    BuildContext context,
    String uid,
    Map<String, dynamic> dados,
  ) {
    final nome = dados['nome']?.toString().trim().isNotEmpty == true
        ? dados['nome'].toString()
        : 'Nome não informado';

    final email = dados['email']?.toString() ?? 'E-mail não informado';
    final telefone = dados['telefone']?.toString() ?? '';
    final ativo = dados['ativo'] == true;
    final disponivel = dados['disponivel'] == true;

    final inicial = nome.isNotEmpty ? nome[0].toUpperCase() : '?';

    return Card(
      elevation: 0,
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(17),
        side: const BorderSide(color: Color(0xFFEEEEEE)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(17),
        onTap: () => mostrarDetalhes(context, dados, uid),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Row(
            children: [
              CircleAvatar(
                radius: 25,
                backgroundColor: corPrincipal.withValues(alpha: 0.12),
                child: Text(
                  inicial,
                  style: const TextStyle(
                    color: corPrincipal,
                    fontWeight: FontWeight.bold,
                    fontSize: 19,
                  ),
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      nome,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      email,
                      style: const TextStyle(
                        color: Colors.black54,
                        fontSize: 12,
                      ),
                    ),
                    if (telefone.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        telefone,
                        style: const TextStyle(
                          color: Colors.black54,
                          fontSize: 12,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 5,
                      children: [
                        _etiqueta(
                          ativo ? 'Ativo' : 'Inativo',
                          ativo ? Colors.green : Colors.red,
                        ),
                        if (widget.perfil == 'entregador')
                          _etiqueta(
                            disponivel ? 'Disponível' : 'Indisponível',
                            disponivel ? Colors.blue : Colors.grey,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Ações do usuário',
                onSelected: (acao) {
                  if (acao == 'situacao') {
                    alterarSituacao(uid, nome, ativo);
                  } else if (acao == 'detalhes') {
                    mostrarDetalhes(context, dados, uid);
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'detalhes',
                    child: ListTile(
                      dense: true,
                      leading: Icon(Icons.visibility_outlined),
                      title: Text('Ver detalhes'),
                    ),
                  ),
                  PopupMenuItem(
                    value: 'situacao',
                    child: ListTile(
                      dense: true,
                      leading: Icon(
                        ativo ? Icons.block : Icons.check_circle_outline,
                        color: ativo ? Colors.red : Colors.green,
                      ),
                      title: Text(
                        ativo ? 'Desativar conta' : 'Ativar conta',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _etiqueta(String texto, Color cor) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: cor.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Semantics(
        label: texto,
        child: Text(
        texto,
        style: TextStyle(
          color: cor,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
        ),
      ),
    );
  }

  Widget _mensagemVazia() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.people_outline,
              color: Colors.grey,
              size: 55,
            ),
            const SizedBox(height: 12),
            Text(
              pesquisa.isNotEmpty
                  ? 'Nenhum usuário encontrado.'
                  : 'Nenhum ${widget.titulo.toLowerCase()} cadastrado.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.grey, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }
}
