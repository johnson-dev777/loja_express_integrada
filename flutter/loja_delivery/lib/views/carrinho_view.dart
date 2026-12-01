import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;

import '../controllers/localizacao_controller.dart';
import '../controllers/loja_controller.dart';
import '../models/pedido_model.dart';
import '../models/produto_model.dart';
import '../services/firebase_service.dart';

class CarrinhoView extends StatefulWidget {
  final LojaController controller;

  const CarrinhoView({super.key, required this.controller});

  @override
  State<CarrinhoView> createState() => _CarrinhoViewState();
}

class _CarrinhoViewState extends State<CarrinhoView> {
  static const LatLng localLoja = LatLng(-5.087222, -42.796111);

  final LocalizacaoController localizacaoController = LocalizacaoController();

  final FirebaseService firebaseService = FirebaseService();

  final TextEditingController enderecoController = TextEditingController();

  final TextEditingController complementoController = TextEditingController();

  final TextEditingController referenciaController = TextEditingController();

  GoogleMapController? mapaController;

  LatLng? localEntrega;

  bool enviandoPedido = false;
  bool buscandoEndereco = false;
  bool obtendoGps = false;

  String? erroEndereco;

  List<Map<String, dynamic>> resultadosEndereco = [];

  DateTime? ultimaRequisicaoNominatim;

  @override
  void initState() {
    super.initState();
    obterGpsInicial();
  }

  Future<void> obterGpsInicial() async {
    await obterLocalizacaoGps(exibirMensagem: false);
  }

  Future<void> aguardarLimiteNominatim() async {
    final ultima = ultimaRequisicaoNominatim;

    if (ultima != null) {
      final decorrido = DateTime.now().difference(ultima).inMilliseconds;

      if (decorrido < 1100) {
        await Future.delayed(Duration(milliseconds: 1100 - decorrido));
      }
    }
  }

  Map<String, String> get cabecalhosNominatim {
    final headers = <String, String>{
      'Accept': 'application/json',
      'Accept-Language': 'pt-BR',
    };

    if (!kIsWeb) {
      headers['User-Agent'] = 'LojaExpress/1.0 (aplicativo de entrega)';
    }

    return headers;
  }

  Future<void> obterLocalizacaoGps({bool exibirMensagem = true}) async {
    if (obtendoGps || enviandoPedido) return;

    setState(() {
      obtendoGps = true;
      erroEndereco = null;
    });

    try {
      final posicao = await localizacaoController.obterLocalizacao();

      final local = LatLng(posicao.latitude, posicao.longitude);

      if (!mounted) return;

      setState(() {
        localEntrega = local;
        resultadosEndereco = [];
      });

      await mapaController?.animateCamera(
        CameraUpdate.newLatLngZoom(local, 17),
      );

      if (!mounted) return;

      await buscarEnderecoPorCoordenadas(local);

      if (exibirMensagem && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Localização GPS selecionada.')),
        );
      }
    } catch (erro) {
      if (!mounted) return;

      setState(() {
        erroEndereco = 'Não foi possível obter o GPS: $erro';
      });

      if (exibirMensagem) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Falha ao obter localização: $erro')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          obtendoGps = false;
        });
      }
    }
  }

  Future<void> selecionarPontoNoMapa(LatLng local) async {
    if (enviandoPedido) return;

    setState(() {
      localEntrega = local;
      resultadosEndereco = [];
      erroEndereco = null;
    });

    await buscarEnderecoPorCoordenadas(local);
  }

  Future<void> buscarEnderecoPorCoordenadas(LatLng local) async {
    try {
      await aguardarLimiteNominatim();

      if (!mounted) return;

      final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
        'lat': local.latitude.toString(),
        'lon': local.longitude.toString(),
        'format': 'jsonv2',
        'addressdetails': '1',
        'accept-language': 'pt-BR',
      });

      final resposta = await http
          .get(uri, headers: cabecalhosNominatim)
          .timeout(const Duration(seconds: 15));

      ultimaRequisicaoNominatim = DateTime.now();

      if (resposta.statusCode != 200) {
        throw Exception(
          'Serviço de endereço indisponível '
          '(${resposta.statusCode}).',
        );
      }

      final dados = jsonDecode(resposta.body);

      final nome = dados is Map ? dados['display_name']?.toString() : null;

      if (!mounted) return;

      setState(() {
        enderecoController.text = (nome == null || nome.trim().isEmpty)
            ? 'Localização selecionada no mapa'
            : nome;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        enderecoController.text = 'Localização selecionada no mapa';
      });
    }
  }

  Future<void> buscarEndereco() async {
    final consulta = enderecoController.text.trim();

    if (consulta.length < 3) {
      setState(() {
        erroEndereco = 'Digite pelo menos 3 caracteres para pesquisar.';
      });
      return;
    }

    if (buscandoEndereco || enviandoPedido) return;

    setState(() {
      buscandoEndereco = true;
      erroEndereco = null;
      resultadosEndereco = [];
    });

    try {
      await aguardarLimiteNominatim();

      if (!mounted) return;

      final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
        'q': consulta,
        'format': 'jsonv2',
        'addressdetails': '1',
        'limit': '5',
        'countrycodes': 'br',
        'accept-language': 'pt-BR',
      });

      final resposta = await http
          .get(uri, headers: cabecalhosNominatim)
          .timeout(const Duration(seconds: 15));

      ultimaRequisicaoNominatim = DateTime.now();

      if (resposta.statusCode == 429) {
        throw Exception('Limite de pesquisas atingido. Aguarde um pouco.');
      }

      if (resposta.statusCode != 200) {
        throw Exception('Erro na pesquisa (${resposta.statusCode}).');
      }

      final dados = jsonDecode(resposta.body);

      if (dados is! List) {
        throw Exception('Resposta inválida do serviço de endereços.');
      }

      if (!mounted) return;

      setState(() {
        resultadosEndereco = dados
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();

        if (resultadosEndereco.isEmpty) {
          erroEndereco = 'Nenhum endereço encontrado.';
        }
      });
    } catch (erro) {
      if (!mounted) return;

      setState(() {
        erroEndereco = 'Não foi possível pesquisar: $erro';
      });
    } finally {
      if (mounted) {
        setState(() {
          buscandoEndereco = false;
        });
      }
    }
  }

  Future<void> escolherResultado(Map<String, dynamic> resultado) async {
    final latitude = double.tryParse(resultado['lat']?.toString() ?? '');

    final longitude = double.tryParse(resultado['lon']?.toString() ?? '');

    if (latitude == null || longitude == null) return;

    final local = LatLng(latitude, longitude);

    if (!mounted) return;

    setState(() {
      localEntrega = local;

      enderecoController.text =
          resultado['display_name']?.toString() ?? 'Endereço selecionado';

      resultadosEndereco = [];
      erroEndereco = null;
    });

    await mapaController?.animateCamera(CameraUpdate.newLatLngZoom(local, 17));

    if (!mounted) return;

    FocusScope.of(context).unfocus();
  }

  Future<void> confirmarPedido() async {
    if (widget.controller.carrinho.isEmpty) return;

    if (localEntrega == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Selecione o local de entrega pelo GPS ou pelo mapa.'),
        ),
      );
      return;
    }

    final endereco = enderecoController.text.trim();

    if (endereco.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Informe o endereço de entrega.')),
      );
      return;
    }

    setState(() {
      enviandoPedido = true;
    });

    try {
      final pedido = Pedido(
        produtos: List<Produto>.from(widget.controller.carrinho),
        total: widget.controller.calcularTotal(),
        latitude: localEntrega!.latitude,
        longitude: localEntrega!.longitude,
        endereco: endereco,
        complemento: complementoController.text.trim(),
        referencia: referenciaController.text.trim(),
      );

      final totalConfirmado = await firebaseService.salvarPedido(pedido);

      if (!mounted) return;

      widget.controller.limparCarrinho();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Pedido enviado! Total confirmado: '
            'R\$ ${totalConfirmado.toStringAsFixed(2)}',
          ),
        ),
      );

      Navigator.pop(context);
    } catch (erro) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Erro ao enviar pedido: $erro')));
    } finally {
      if (mounted) {
        setState(() {
          enviandoPedido = false;
        });
      }
    }
  }

  @override
  void dispose() {
    enderecoController.dispose();
    complementoController.dispose();
    referenciaController.dispose();
    mapaController?.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;

    final Map<int, Produto> produtosUnicos = {};

    for (final produto in controller.carrinho) {
      produtosUnicos[produto.id] = produto;
    }

    final produtos = produtosUnicos.values.toList();

    return FocusTraversalGroup(
      child: Scaffold(
        appBar: AppBar(title: const Text('Meu Carrinho')),
        body: produtos.isEmpty
            ? const Center(child: Text('Seu carrinho está vazio.'))
            : Column(
                children: [
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
                      children: [
                        ...produtos.map((produto) {
                          final quantidade = controller.quantidadeNoCarrinho(
                            produto.id,
                          );

                          final subtotal = produto.preco * quantidade;

                          return Card(
                            margin: const EdgeInsets.symmetric(vertical: 6),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    produto.nome,
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    'Preço unitário: R\$ '
                                    '${produto.preco.toStringAsFixed(2)}',
                                  ),
                                  Row(
                                    children: [
                                      IconButton(
                                        tooltip:
                                            'Diminuir quantidade de ${produto.nome}',
                                        onPressed: enviandoPedido
                                            ? null
                                            : () {
                                                controller.diminuirQuantidade(
                                                  produto,
                                                );
                                                setState(() {});
                                              },
                                        icon: const Icon(
                                          Icons.remove_circle_outline,
                                        ),
                                      ),
                                      Semantics(
                                        label:
                                            'Quantidade de ${produto.nome}: '
                                            '$quantidade unidades',
                                        liveRegion: true,
                                        child: Text(
                                          '$quantidade',
                                          style: const TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        tooltip:
                                            'Aumentar quantidade de ${produto.nome}',
                                        onPressed: enviandoPedido
                                            ? null
                                            : () {
                                                controller.aumentarQuantidade(
                                                  produto,
                                                );
                                                setState(() {});
                                              },
                                        icon: const Icon(
                                          Icons.add_circle_outline,
                                          color: Colors.green,
                                        ),
                                      ),
                                      const Spacer(),
                                      Text(
                                        'R\$ ${subtotal.toStringAsFixed(2)}',
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      IconButton(
                                        tooltip:
                                            'Remover ${produto.nome} do carrinho',
                                        onPressed: enviandoPedido
                                            ? null
                                            : () {
                                                controller
                                                    .removerProdutoCarrinho(
                                                      produto,
                                                    );
                                                setState(() {});
                                              },
                                        icon: const Icon(
                                          Icons.delete,
                                          color: Colors.red,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                        const SizedBox(height: 12),
                        const Text(
                          'Local de entrega',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 5),
                        const Text(
                          'Use o GPS ou pesquise um endereço para '
                          'selecionar o local sem precisar interagir '
                          'diretamente com o mapa. Também é possível '
                          'tocar no mapa ou arrastar o marcador.',
                          style: TextStyle(color: Colors.black54),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: enderecoController,
                          textInputAction: TextInputAction.search,
                          onSubmitted: (_) => buscarEndereco(),
                          decoration: InputDecoration(
                            labelText: 'Endereço de entrega',
                            hintText: 'Rua, número, bairro e cidade',
                            prefixIcon: const Icon(Icons.search),
                            border: const OutlineInputBorder(),
                            suffixIcon: IconButton(
                              tooltip: 'Pesquisar endereço',
                              onPressed: buscandoEndereco
                                  ? null
                                  : buscarEndereco,
                              icon: const Icon(Icons.arrow_forward),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: obtendoGps || enviandoPedido
                                    ? null
                                    : () => obterLocalizacaoGps(),
                                icon: obtendoGps
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.my_location),
                                label: Text(
                                  obtendoGps
                                      ? 'Obtendo GPS...'
                                      : 'Usar meu GPS',
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: buscandoEndereco || enviandoPedido
                                    ? null
                                    : buscarEndereco,
                                icon: const Icon(Icons.search),
                                label: const Text('Pesquisar'),
                              ),
                            ),
                          ],
                        ),
                        if (erroEndereco != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            erroEndereco!,
                            style: const TextStyle(color: Colors.red),
                          ),
                        ],
                        if (resultadosEndereco.isNotEmpty)
                          Card(
                            child: Column(
                              children: resultadosEndereco.map((resultado) {
                                return ListTile(
                                  dense: true,
                                  leading: const Icon(
                                    Icons.location_on,
                                    color: Colors.red,
                                  ),
                                  title: Text(
                                    resultado['display_name']?.toString() ??
                                        'Endereço',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  onTap: () => escolherResultado(resultado),
                                );
                              }).toList(),
                            ),
                          ),
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: SizedBox(
                            height: 290,
                            child: ExcludeSemantics(
                              child: GoogleMap(
                                initialCameraPosition: const CameraPosition(
                                  target: localLoja,
                                  zoom: 13,
                                ),
                                onMapCreated: (mapa) {
                                  mapaController = mapa;

                                  final local = localEntrega;

                                  if (local != null) {
                                    mapa.animateCamera(
                                      CameraUpdate.newLatLngZoom(local, 17),
                                    );
                                  }
                                },
                                onTap: selecionarPontoNoMapa,
                                markers: {
                                  Marker(
                                    markerId: const MarkerId('loja'),
                                    position: localLoja,
                                    infoWindow: const InfoWindow(
                                      title: 'Loja Express',
                                    ),
                                    icon: BitmapDescriptor.defaultMarkerWithHue(
                                      BitmapDescriptor.hueGreen,
                                    ),
                                  ),
                                  if (localEntrega != null)
                                    Marker(
                                      markerId: const MarkerId('entrega'),
                                      position: localEntrega!,
                                      draggable: true,
                                      onDragEnd: selecionarPontoNoMapa,
                                      infoWindow: const InfoWindow(
                                        title: 'Local de entrega',
                                        snippet:
                                            'Toque ou arraste para ajustar',
                                      ),
                                    ),
                                },
                                myLocationEnabled: false,
                                myLocationButtonEnabled: false,
                                zoomControlsEnabled: true,
                              ),
                            ),
                          ),
                        ),
                        if (localEntrega != null)
                          Semantics(
                            container: true,
                            liveRegion: true,
                            label:
                                'Local de entrega selecionado. '
                                'Latitude '
                                '${localEntrega!.latitude.toStringAsFixed(6)}, '
                                'longitude '
                                '${localEntrega!.longitude.toStringAsFixed(6)}.',
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Text(
                                'Local selecionado: '
                                '${localEntrega!.latitude.toStringAsFixed(5)}, '
                                '${localEntrega!.longitude.toStringAsFixed(5)}',
                              ),
                            ),
                          ),
                        const SizedBox(height: 6),
                        const Text(
                          'Endereços: © OpenStreetMap contributors. '
                          'Mapa: Google Maps.',
                          style: TextStyle(fontSize: 10, color: Colors.grey),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          controller: complementoController,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            labelText: 'Complemento (opcional)',
                            hintText: 'Apartamento, bloco, casa...',
                            prefixIcon: Icon(Icons.home_work_outlined),
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: referenciaController,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            labelText: 'Ponto de referência (opcional)',
                            hintText: 'Próximo a..., portão de cor...',
                            prefixIcon: Icon(Icons.flag_outlined),
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 10),
                        if (localEntrega != null)
                          Text(
                            'Coordenadas selecionadas: '
                            '${localEntrega!.latitude.toStringAsFixed(6)}, '
                            '${localEntrega!.longitude.toStringAsFixed(6)}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.black54,
                            ),
                          ),
                      ],
                    ),
                  ),
                  SafeArea(
                    top: false,
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surface,
                        boxShadow: const [
                          BoxShadow(
                            color: Colors.black12,
                            blurRadius: 8,
                            offset: Offset(0, -2),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Total: R\$ '
                            '${controller.calcularTotal().toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: enviandoPedido || localEntrega == null
                                  ? null
                                  : confirmarPedido,
                              icon: enviandoPedido
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.check),
                              label: Text(
                                enviandoPedido
                                    ? 'Enviando...'
                                    : 'Confirmar pedido',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
