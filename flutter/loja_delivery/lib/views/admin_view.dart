
import 'package:flutter/material.dart';

import 'admin/produtos_admin_view.dart';
import '../services/auth_service.dart';
import 'pedidos_admin_view.dart';
import 'usuarios_admin_view.dart';

class AdminView extends StatelessWidget {
  AdminView({super.key});

  static const Color corPrincipal = Color(0xFFFF6B35);
  static const Color corFundo = Color(0xFFF8F8FA);

  final AuthService authService = AuthService();

  Future<void> sair() async {
    await authService.logout();
  }

  void abrirModulo(BuildContext context, String titulo) {
    Widget? tela;

    switch (titulo) {
      case 'Produtos':
        tela = ProdutosAdminView();
        break;

      case 'Pedidos':
        tela = const PedidosAdminView();
        break;

      case 'Entregadores':
        tela = const UsuariosAdminView(
          perfil: 'entregador',
          titulo: 'Entregadores',
        );
        break;

      case 'Clientes':
        tela = const UsuariosAdminView(
          perfil: 'cliente',
          titulo: 'Clientes',
        );
        break;
    }

    if (tela != null) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => tela!),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return FocusTraversalGroup(
      child: Scaffold(
        backgroundColor: corFundo,
        appBar: AppBar(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          title: const Row(
            children: [
              Icon(Icons.dashboard_rounded, color: corPrincipal),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Painel Administrativo',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Color(0xFF252525),
                    fontWeight: FontWeight.bold,
                    fontSize: 19,
                  ),
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              icon: const Icon(
                Icons.logout,
                color: Color(0xFF555555),
              ),
              tooltip: 'Sair da conta',
              onPressed: sair,
            ),
          ],
        ),
        body: LayoutBuilder(
          builder: (context, constraints) {
            final largura = constraints.maxWidth;

            final colunas = largura >= 1000
                ? 4
                : largura >= 650
                    ? 3
                    : 2;

            // Altura maior em telas estreitas para evitar
            // que os textos ultrapassem os limites dos cards.
            final alturaCard = largura < 400
                ? 225.0
                : largura < 650
                    ? 215.0
                    : largura < 1000
                        ? 205.0
                        : 195.0;

            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1100),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // BOAS-VINDAS
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [
                              Color(0xFFFF6B35),
                              Color(0xFFFF925F),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.storefront_rounded,
                              color: Colors.white,
                              size: 35,
                            ),
                            SizedBox(height: 14),
                            Text(
                              'Bem-vindo ao painel!',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 23,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            SizedBox(height: 7),
                            Text(
                              'Gerencie os produtos, acompanhe os pedidos e consulte seus usuários.',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 26),

                      // TÍTULO
                      const Text(
                        'Gerenciamento',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF252525),
                        ),
                      ),

                      const SizedBox(height: 6),

                      const Text(
                        'Selecione uma área para continuar.',
                        style: TextStyle(
                          color: Colors.grey,
                          fontSize: 14,
                        ),
                      ),

                      const SizedBox(height: 18),

                      // CARDS DOS MÓDULOS
                      GridView.count(
                        crossAxisCount: colunas,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        mainAxisExtent: alturaCard,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        children: [
                          _cartaoModulo(
                            context,
                            titulo: 'Produtos',
                            descricao: 'Cadastrar e gerenciar produtos',
                            icone: Icons.fastfood_rounded,
                            cor: const Color(0xFFFF6B35),
                          ),
                          _cartaoModulo(
                            context,
                            titulo: 'Pedidos',
                            descricao: 'Visualizar e atribuir entregas',
                            icone: Icons.receipt_long_rounded,
                            cor: Colors.blue,
                          ),
                          _cartaoModulo(
                            context,
                            titulo: 'Entregadores',
                            descricao: 'Consultar entregadores cadastrados',
                            icone: Icons.delivery_dining_rounded,
                            cor: Colors.teal,
                          ),
                          _cartaoModulo(
                            context,
                            titulo: 'Clientes',
                            descricao: 'Consultar clientes cadastrados',
                            icone: Icons.people_alt_rounded,
                            cor: Colors.deepPurple,
                          ),
                        ],
                      ),

                      const SizedBox(height: 24),

                      // INFORMAÇÃO
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: const Color(0xFFEEEEEE),
                          ),
                        ),
                        child: const Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.info_outline,
                              color: corPrincipal,
                            ),
                            SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Acompanhe os pedidos e consulte os usuários cadastrados na Loja Express.',
                                style: TextStyle(
                                  color: Colors.black54,
                                  fontSize: 13,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _cartaoModulo(
    BuildContext context, {
    required String titulo,
    required String descricao,
    required IconData icone,
    required Color cor,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: Semantics(
        button: true,
        label: '$titulo. $descricao. Abrir módulo.',
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => abrirModulo(context, titulo),
          child: Container(
            width: double.infinity,
            height: double.infinity,
            padding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 14,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: const Color(0xFFEEEEEE),
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.max,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: cor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(
                    icone,
                    color: cor,
                    size: 29,
                  ),
                ),

                const SizedBox(height: 12),

                Text(
                  titulo,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  softWrap: true,
                  overflow: TextOverflow.visible,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF252525),
                    height: 1.2,
                  ),
                ),

                const SizedBox(height: 7),

                Flexible(
                  child: Text(
                    descricao,
                    textAlign: TextAlign.center,
                    maxLines: 3,
                    softWrap: true,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.grey,
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
