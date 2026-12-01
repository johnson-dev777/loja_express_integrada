
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../services/auth_service.dart';

class CadastroView extends StatefulWidget {
  const CadastroView({super.key});

  @override
  State<CadastroView> createState() => _CadastroViewState();
}

class _CadastroViewState extends State<CadastroView> {
  static const Color corPrincipal = Color(0xFFFF6B35);
  static const Color corFundo = Color(0xFFF8F8FA);

  final _formKey = GlobalKey<FormState>();

  final nomeController = TextEditingController();
  final emailController = TextEditingController();
  final telefoneController = TextEditingController();
  final senhaController = TextEditingController();
  final confirmarSenhaController = TextEditingController();

  final AuthService authService = AuthService();

  bool carregando = false;
  bool mostrarSenha = false;
  bool mostrarConfirmacaoSenha = false;

  @override
  void dispose() {
    nomeController.dispose();
    emailController.dispose();
    telefoneController.dispose();
    senhaController.dispose();
    confirmarSenhaController.dispose();
    super.dispose();
  }

  Future<void> cadastrar() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => carregando = true);

    try {
      await authService.cadastrar(
        nome: nomeController.text.trim(),
        email: emailController.text.trim(),
        telefone: telefoneController.text.trim(),
        senha: senhaController.text,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cadastro realizado com sucesso!'),
          behavior: SnackBarBehavior.floating,
        ),
      );

      // O AuthGate controla a navegação conforme o perfil.
      Navigator.pop(context);
    } on FirebaseAuthException catch (e) {
      String mensagem = 'Não foi possível realizar o cadastro.';

      if (e.code == 'email-already-in-use') {
        mensagem = 'Este e-mail já está cadastrado.';
      } else if (e.code == 'weak-password') {
        mensagem = 'A senha precisa ter pelo menos 6 caracteres.';
      } else if (e.code == 'invalid-email') {
        mensagem = 'Digite um e-mail válido.';
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(mensagem)),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao realizar cadastro: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => carregando = false);
      }
    }
  }

  InputDecoration decoracaoCampo({
    required String label,
    required IconData icone,
    Widget? sufixo,
  }) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icone, color: corPrincipal),
      suffixIcon: sufixo,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 17,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFE5E5E5)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFE5E5E5)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: corPrincipal, width: 1.5),
      ),
    );
  }

  String? validarNome(String? valor) {
    if (valor == null || valor.trim().isEmpty) {
      return 'Informe seu nome.';
    }

    if (valor.trim().length < 3) {
      return 'Digite seu nome completo.';
    }

    return null;
  }

  String? validarEmail(String? valor) {
    if (valor == null || !RegExp(r'^[^@]+@[^@]+\.[^@]+$').hasMatch(valor.trim())) {
      return 'Informe um e-mail válido.';
    }

    return null;
  }

  String? validarSenha(String? valor) {
    if (valor == null || valor.length < 6) {
      return 'A senha deve ter pelo menos 6 caracteres.';
    }

    return null;
  }

  String? validarConfirmacao(String? valor) {
    if (valor == null || valor.isEmpty) {
      return 'Confirme sua senha.';
    }

    if (valor != senhaController.text) {
      return 'As senhas não são iguais.';
    }

    return null;
  }

  @override
  Widget build(BuildContext context) {
    return FocusTraversalGroup(child: Scaffold(
      backgroundColor: corFundo,
      appBar: AppBar(
        backgroundColor: corFundo,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Criar conta',
          style: TextStyle(
            color: Color(0xFF252525),
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
        iconTheme: const IconThemeData(color: Color(0xFF252525)),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 30),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 20,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 76,
                          height: 76,
                          decoration: BoxDecoration(
                            color: corPrincipal.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(23),
                          ),
                          child: const Icon(
                            Icons.person_add_alt_1_rounded,
                            color: corPrincipal,
                            size: 40,
                          ),
                        ),
                      ),

                      const SizedBox(height: 18),

                      const Text(
                        'Crie sua conta',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF252525),
                        ),
                      ),

                      const SizedBox(height: 8),

                      const Text(
                        'Preencha seus dados para começar a pedir.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.grey,
                          fontSize: 14,
                        ),
                      ),

                      const SizedBox(height: 28),

                      TextFormField(
                        controller: nomeController,
                        autofillHints: const [AutofillHints.name],
                        enabled: !carregando,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        decoration: decoracaoCampo(
                          label: 'Nome completo',
                          icone: Icons.person_outline,
                        ),
                        validator: validarNome,
                      ),

                      const SizedBox(height: 16),

                      TextFormField(
                        controller: emailController,
                        autofillHints: const [AutofillHints.email],
                        enabled: !carregando,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        decoration: decoracaoCampo(
                          label: 'E-mail',
                          icone: Icons.email_outlined,
                        ),
                        validator: validarEmail,
                      ),

                      const SizedBox(height: 16),

                      TextFormField(
                        controller: telefoneController,
                        autofillHints: const [AutofillHints.telephoneNumber],
                        enabled: !carregando,
                        keyboardType: TextInputType.phone,
                        textInputAction: TextInputAction.next,
                        decoration: decoracaoCampo(
                          label: 'Telefone (opcional)',
                          icone: Icons.phone_outlined,
                        ),
                      ),

                      const SizedBox(height: 16),

                      TextFormField(
                        controller: senhaController,
                        autofillHints: const [AutofillHints.newPassword],
                        enabled: !carregando,
                        obscureText: !mostrarSenha,
                        textInputAction: TextInputAction.next,
                        decoration: decoracaoCampo(
                          label: 'Senha',
                          icone: Icons.lock_outline,
                          sufixo: IconButton(
                            tooltip: mostrarSenha ? 'Ocultar senha' : 'Mostrar senha',
                            onPressed: carregando
                                ? null
                                : () {
                                    setState(() {
                                      mostrarSenha = !mostrarSenha;
                                    });
                                  },
                            icon: Icon(
                              mostrarSenha
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                            ),
                          ),
                        ),
                        validator: validarSenha,
                      ),

                      const SizedBox(height: 16),

                      TextFormField(
                        controller: confirmarSenhaController,
                        autofillHints: const [AutofillHints.newPassword],
                        enabled: !carregando,
                        obscureText: !mostrarConfirmacaoSenha,
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: (_) {
                          if (!carregando) cadastrar();
                        },
                        decoration: decoracaoCampo(
                          label: 'Confirmar senha',
                          icone: Icons.lock_outline,
                          sufixo: IconButton(
                            tooltip: mostrarConfirmacaoSenha ? 'Ocultar senha de confirmação' : 'Mostrar senha de confirmação',
                            onPressed: carregando
                                ? null
                                : () {
                                    setState(() {
                                      mostrarConfirmacaoSenha =
                                          !mostrarConfirmacaoSenha;
                                    });
                                  },
                            icon: Icon(
                              mostrarConfirmacaoSenha
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                            ),
                          ),
                        ),
                        validator: validarConfirmacao,
                      ),

                      const SizedBox(height: 26),

                      SizedBox(
                        height: 54,
                        child: ElevatedButton(
                          onPressed: carregando ? null : cadastrar,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: corPrincipal,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: carregando
                              ? const SizedBox(
                                  width: 23,
                                  height: 23,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2.5,
                                  ),
                                )
                              : const Text(
                                  'Criar minha conta',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                        ),
                      ),

                      const SizedBox(height: 18),

                      const Text(
                        'Ao criar sua conta, você poderá acompanhar seus pedidos pelo Loja Express.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.grey,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ));
  }
}
