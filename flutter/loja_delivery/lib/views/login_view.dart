
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../services/auth_service.dart';
import 'cadastro_view.dart';
import 'recuperar_senha_view.dart';

class LoginView extends StatefulWidget {
  const LoginView({super.key});

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  static const Color corPrincipal = Color(0xFFFF6B35);
  static const Color corFundo = Color(0xFFF8F8FA);

  final AuthService authService = AuthService();

  final TextEditingController emailController =
      TextEditingController();

  final TextEditingController senhaController =
      TextEditingController();

  bool carregando = false;
  bool mostrarSenha = false;

  // =====================================================
  // VALIDAR E COPIAR FIREBASE ID TOKEN
  // =====================================================

  Future<void> testarTokenFirebase() async {
    try {
      final usuario = FirebaseAuth.instance.currentUser;

      if (usuario == null) {
        throw Exception(
          'Nenhum usuário autenticado no Firebase.',
        );
      }

      final token = await usuario.getIdToken(true);

      if (token == null || token.isEmpty) {
        throw Exception(
          'Não foi possível obter o Firebase ID Token.',
        );
      }

      final partes = token.split('.');

      final estruturaValida =
          partes.length == 3 &&
          partes.every((parte) => parte.isNotEmpty);

      debugPrint('');
      debugPrint('====================================');
      debugPrint('DIAGNÓSTICO FIREBASE ID TOKEN');
      debugPrint('====================================');
      debugPrint('UID: ${usuario.uid}');
      debugPrint('EMAIL: ${usuario.email}');
      debugPrint('Quantidade de caracteres: ${token.length}');
      debugPrint('Quantidade de segmentos: ${partes.length}');
      debugPrint(
        'Token estruturalmente válido: $estruturaValida',
      );
      debugPrint('====================================');

      if (!estruturaValida) {
        throw Exception(
          'O Firebase retornou um token com estrutura inválida.',
        );
      }

      // Mantido para o teste de integração com o Swagger.
      // Não compartilhe esse token com outras pessoas.
      await Clipboard.setData(
        ClipboardData(text: token),
      );

      debugPrint(
        'Firebase ID Token copiado para a área de transferência.',
      );
    } catch (e) {
      debugPrint(
        'Erro ao validar ou copiar Firebase ID Token: $e',
      );
      rethrow;
    }
  }

  // =====================================================
  // TRATAMENTO DE ERROS
  // =====================================================

  String tratarErro(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'E-mail inválido.';
      case 'user-not-found':
        return 'Usuário não encontrado.';
      case 'wrong-password':
        return 'Senha incorreta.';
      case 'invalid-credential':
        return 'E-mail ou senha incorretos.';
      case 'user-disabled':
        return 'Esta conta foi desativada.';
      case 'too-many-requests':
        return 'Muitas tentativas. Tente novamente mais tarde.';
      case 'network-request-failed':
        return 'Verifique sua conexão com a internet.';
      case 'weak-password':
        return 'A senha informada é muito fraca.';
      case 'email-already-in-use':
        return 'Este e-mail já está cadastrado.';
      case 'operation-not-allowed':
        return 'Este método de login não está habilitado.';
      default:
        return e.message ?? 'Erro ao realizar login.';
    }
  }

  // =====================================================
  // LOGIN COM E-MAIL E SENHA
  // =====================================================

  Future<void> entrar() async {
    final email = emailController.text.trim();
    final senha = senhaController.text;

    if (email.isEmpty || senha.isEmpty) {
      mensagem('Preencha o e-mail e a senha.');
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      carregando = true;
    });

    try {
      await authService.login(
        email: email,
        senha: senha,
      );

      await testarTokenFirebase();

      if (!mounted) return;

      mensagem(
        'Login realizado! Token Firebase copiado.',
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      mensagem(tratarErro(e));
    } catch (e) {
      if (!mounted) return;

      mensagem(
        'Erro ao validar a autenticação: '
        '${e.toString().replaceFirst('Exception: ', '')}',
      );
    } finally {
      if (mounted) {
        setState(() {
          carregando = false;
        });
      }
    }
  }

  // =====================================================
  // LOGIN COM GOOGLE
  // =====================================================

  Future<void> entrarGoogle() async {
    if (carregando) return;

    FocusScope.of(context).unfocus();

    setState(() {
      carregando = true;
    });

    try {
      await authService.loginGoogle();

      await testarTokenFirebase();

      if (!mounted) return;

      mensagem(
        'Login com Google realizado! Token copiado.',
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      mensagem(tratarErro(e));
    } catch (e) {
      if (!mounted) return;

      mensagem(
        e.toString().replaceFirst('Exception: ', ''),
      );
    } finally {
      if (mounted) {
        setState(() {
          carregando = false;
        });
      }
    }
  }

  // =====================================================
  // MENSAGENS
  // =====================================================

  void mensagem(String texto) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Semantics(
          liveRegion: true,
          child: Text(texto),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // =====================================================
  // DECORAÇÃO DOS CAMPOS
  // =====================================================

  InputDecoration decoracaoCampo({
    required String label,
    required IconData icone,
    Widget? sufixo,
  }) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(
        icone,
        color: corPrincipal,
      ),
      suffixIcon: sufixo,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 16,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(
          color: Color(0xFFE5E5E5),
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(
          color: Color(0xFFE5E5E5),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(
          color: corPrincipal,
          width: 1.5,
        ),
      ),
    );
  }

  // =====================================================
  // DISPOSE
  // =====================================================

  @override
  void dispose() {
    emailController.dispose();
    senhaController.dispose();
    super.dispose();
  }

  // =====================================================
  // INTERFACE
  // =====================================================

  @override
  Widget build(BuildContext context) {
    return FocusTraversalGroup(
      child: Scaffold(
        backgroundColor: corFundo,
        resizeToAvoidBottomInset: true,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final largura = constraints.maxWidth;

              final paddingHorizontal =
                  largura < 360 ? 16.0 : 24.0;

              return SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.symmetric(
                  horizontal: paddingHorizontal,
                  vertical: 20,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: 430,
                    ),
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 8),

                        // IDENTIDADE VISUAL
                        Center(
                          child: Container(
                            width: 82,
                            height: 82,
                            decoration: BoxDecoration(
                              color: corPrincipal.withValues(
                                alpha: 0.12,
                              ),
                              borderRadius:
                                  BorderRadius.circular(26),
                            ),
                            child: const Icon(
                              Icons.fastfood_rounded,
                              size: 46,
                              color: corPrincipal,
                            ),
                          ),
                        ),

                        const SizedBox(height: 18),

                        const Text(
                          'Loja Express',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF252525),
                          ),
                        ),

                        const SizedBox(height: 8),

                        const Text(
                          'Seu pedido favorito a poucos cliques de distância.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey,
                          ),
                        ),

                        const SizedBox(height: 26),

                        // FORMULÁRIO
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius:
                                BorderRadius.circular(22),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(
                                  alpha: 0.04,
                                ),
                                blurRadius: 20,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.stretch,
                            children: [
                              const Text(
                                'Bem-vindo de volta!',
                                style: TextStyle(
                                  fontSize: 21,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF252525),
                                ),
                              ),

                              const SizedBox(height: 6),

                              const Text(
                                'Entre com seus dados para continuar.',
                                style: TextStyle(
                                  color: Colors.grey,
                                ),
                              ),

                              const SizedBox(height: 22),

                              TextField(
                                controller: emailController,
                                autofillHints: const [
                                  AutofillHints.email,
                                ],
                                enabled: !carregando,
                                keyboardType:
                                    TextInputType.emailAddress,
                                textInputAction:
                                    TextInputAction.next,
                                decoration: decoracaoCampo(
                                  label: 'E-mail',
                                  icone: Icons.email_outlined,
                                ),
                              ),

                              const SizedBox(height: 16),

                              TextField(
                                controller: senhaController,
                                autofillHints: const [
                                  AutofillHints.password,
                                ],
                                enabled: !carregando,
                                obscureText: !mostrarSenha,
                                textInputAction:
                                    TextInputAction.done,
                                onSubmitted: (_) {
                                  if (!carregando) {
                                    entrar();
                                  }
                                },
                                decoration: decoracaoCampo(
                                  label: 'Senha',
                                  icone: Icons.lock_outline,
                                  sufixo: IconButton(
                                    tooltip: mostrarSenha
                                        ? 'Ocultar senha'
                                        : 'Mostrar senha',
                                    onPressed: carregando
                                        ? null
                                        : () {
                                            setState(() {
                                              mostrarSenha =
                                                  !mostrarSenha;
                                            });
                                          },
                                    icon: Icon(
                                      mostrarSenha
                                          ? Icons.visibility_off
                                          : Icons.visibility,
                                    ),
                                  ),
                                ),
                              ),

                              Align(
                                alignment:
                                    Alignment.centerRight,
                                child: TextButton(
                                  onPressed: carregando
                                      ? null
                                      : () {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  const RecuperarSenhaView(),
                                            ),
                                          );
                                        },
                                  child: const Text(
                                    'Esqueceu a senha?',
                                    textAlign: TextAlign.end,
                                    style: TextStyle(
                                      color: corPrincipal,
                                      fontWeight:
                                          FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),

                              const SizedBox(height: 8),

                              // BOTÃO ENTRAR
                              ElevatedButton(
                                onPressed: carregando
                                    ? null
                                    : entrar,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: corPrincipal,
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  minimumSize:
                                      const Size(double.infinity, 54),
                                  padding:
                                      const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 14,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius:
                                        BorderRadius.circular(14),
                                  ),
                                ),
                                child: carregando
                                    ? const SizedBox(
                                        width: 23,
                                        height: 23,
                                        child:
                                            CircularProgressIndicator(
                                          color: Colors.white,
                                          strokeWidth: 2.5,
                                        ),
                                      )
                                    : const Text(
                                        'Entrar',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight:
                                              FontWeight.bold,
                                        ),
                                      ),
                              ),

                              const SizedBox(height: 20),

                              const Row(
                                children: [
                                  Expanded(child: Divider()),
                                  Padding(
                                    padding:
                                        EdgeInsets.symmetric(
                                      horizontal: 14,
                                    ),
                                    child: Text(
                                      'OU',
                                      style: TextStyle(
                                        color: Colors.grey,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                  Expanded(child: Divider()),
                                ],
                              ),

                              const SizedBox(height: 18),

                              // BOTÃO GOOGLE
                              OutlinedButton.icon(
                                onPressed: carregando
                                    ? null
                                    : entrarGoogle,
                                icon: const Icon(
                                  Icons.g_mobiledata,
                                  size: 28,
                                  color: Colors.black87,
                                ),
                                label: const Text(
                                  'Continuar com Google',
                                  textAlign: TextAlign.center,
                                  softWrap: true,
                                  style: TextStyle(
                                    color: Color(0xFF333333),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                style: OutlinedButton.styleFrom(
                                  minimumSize:
                                      const Size(double.infinity, 54),
                                  padding:
                                      const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 12,
                                  ),
                                  side: const BorderSide(
                                    color: Color(0xFFE5E5E5),
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius:
                                        BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 20),

                        // CADASTRO
                        Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment:
                              WrapCrossAlignment.center,
                          children: [
                            const Text(
                              'Ainda não tem uma conta?',
                              style: TextStyle(
                                color: Colors.black54,
                              ),
                            ),
                            TextButton(
                              onPressed: carregando
                                  ? null
                                  : () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              const CadastroView(),
                                        ),
                                      );
                                    },
                              child: const Text(
                                'Cadastre-se',
                                style: TextStyle(
                                  color: corPrincipal,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 8),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
