import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class TesteFirestoreView extends StatefulWidget {
  const TesteFirestoreView({super.key});

  @override
  State<TesteFirestoreView> createState() =>
      _TesteFirestoreViewState();
}

class _TesteFirestoreViewState
    extends State<TesteFirestoreView> {

  bool carregando = false;
  String mensagem = '';

  Future<void> gravarProduto() async {
    setState(() {
      carregando = true;
      mensagem = '';
    });

    try {
      // Conecta à coleção produtos
      final banco = FirebaseFirestore.instance;

      // Cria um produto de teste
      final produto = {
        'id': 'teste001',
        'nome': 'Pizza de Teste',
        'descricao': 'Produto usado para testar o Firebase',
        'preco': 35.00,
        'imagem': '',
        'disponibilidade': true,
        'dataCadastro': FieldValue.serverTimestamp(),
      };

      // Grava o documento
      await banco
          .collection('produtos')
          .doc('teste001')
          .set(produto);

      // Consulta o documento gravado
      final consulta = await banco
          .collection('produtos')
          .doc('teste001')
          .get();

      if (consulta.exists) {
        setState(() {
          mensagem =
              'SUCESSO!\n\n'
              'Produto gravado e recuperado do Firestore.\n\n'
              'Nome: ${consulta.data()?['nome']}\n'
              'Preço: R\$ ${consulta.data()?['preco']}';
        });
      } else {
        setState(() {
          mensagem = 'Documento não encontrado.';
        });
      }
    } catch (e) {
      setState(() {
        mensagem = 'ERRO AO CONECTAR:\n\n$e';
      });
    } finally {
      setState(() {
        carregando = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Teste Firestore'),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
      ),

      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),

          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [

              const Icon(
                Icons.cloud_upload,
                size: 80,
                color: Colors.green,
              ),

              const SizedBox(height: 20),

              const Text(
                'Teste de conexão com Firebase',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 20),

              ElevatedButton(
                onPressed: carregando
                    ? null
                    : gravarProduto,

                child: carregando
                    ? const CircularProgressIndicator()
                    : const Text(
                        'Gravar produto no Firestore',
                      ),
              ),

              const SizedBox(height: 30),

              Text(
                mensagem,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}