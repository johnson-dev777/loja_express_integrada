
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../controllers/localizacao_controller.dart';

class MapaView extends StatefulWidget {
  const MapaView({super.key});

  @override
  State<MapaView> createState() => _MapaViewState();
}

class _MapaViewState extends State<MapaView> {
  final LocalizacaoController controller = LocalizacaoController();

  final TextEditingController enderecoController =
      TextEditingController();

  GoogleMapController? mapaController;

  // Localização fixa da loja: Blue Tree Towers Rio Poty.
  static const LatLng localLoja = LatLng(
    -5.087222,
    -42.796111,
  );

  LatLng? localCliente;

  bool carregando = true;
  bool buscandoEndereco = false;

  String? erroBusca;

  List<Map<String, dynamic>> resultados = [];

  DateTime? ultimaBusca;

  // Obtém a localização GPS do cliente.
  Future<void> buscarLocalizacao() async {
    try {
      final posicao = await controller.obterLocalizacao();

      if (!mounted) return;

      final novaLocalizacao = LatLng(
        posicao.latitude,
        posicao.longitude,
      );

      setState(() {
        localCliente = novaLocalizacao;
        carregando = false;
      });

      await mapaController?.animateCamera(
        CameraUpdate.newLatLngZoom(novaLocalizacao, 16),
      );
    } catch (erro) {
      if (!mounted) return;

      setState(() {
        carregando = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Não foi possível obter o GPS: $erro',
          ),
        ),
      );
    }
  }

  // Pesquisa endereços usando OpenStreetMap / Nominatim.
  Future<void> buscarEndereco() async {
    final consulta = enderecoController.text.trim();

    if (consulta.length < 3) {
      setState(() {
        erroBusca = 'Digite pelo menos 3 caracteres.';
        resultados = [];
      });
      return;
    }

    if (buscandoEndereco) return;

    setState(() {
      buscandoEndereco = true;
      erroBusca = null;
      resultados = [];
    });

    try {
      // O Nominatim público permite no máximo
      // uma requisição por segundo.
      if (ultimaBusca != null) {
        final diferenca = DateTime.now()
            .difference(ultimaBusca!)
            .inMilliseconds;

        if (diferenca < 1100) {
          await Future.delayed(
            Duration(milliseconds: 1100 - diferenca),
          );
        }
      }

      final uri = Uri.https(
        'nominatim.openstreetmap.org',
        '/search',
        {
          'q': consulta,
          'format': 'jsonv2',
          'addressdetails': '1',
          'limit': '5',
          'countrycodes': 'br',
          'accept-language': 'pt-BR',
        },
      );

      final cabecalhos = <String, String>{
        'Accept': 'application/json',
        'Accept-Language': 'pt-BR',
      };

      // No Android/iOS identificamos a aplicação.
      // No navegador, o Referer é enviado pelo próprio navegador.
      if (!kIsWeb) {
        cabecalhos['User-Agent'] =
            'LojaExpress/1.0 (aplicativo de entrega)';
      }

      final resposta = await http.get(
        uri,
        headers: cabecalhos,
      );

      ultimaBusca = DateTime.now();

      if (resposta.statusCode == 429) {
        throw Exception(
          'Limite de pesquisas atingido. Aguarde um pouco.',
        );
      }

      if (resposta.statusCode != 200) {
        throw Exception(
          'Erro na pesquisa. Código: ${resposta.statusCode}',
        );
      }

      final dados = jsonDecode(resposta.body);

      if (dados is! List) {
        throw Exception('Resposta inválida do serviço de endereços.');
      }

      if (!mounted) return;

      setState(() {
        resultados = List<Map<String, dynamic>>.from(
          dados.map(
            (item) => Map<String, dynamic>.from(item),
          ),
        );

        if (resultados.isEmpty) {
          erroBusca = 'Nenhum endereço encontrado.';
        }
      });
    } catch (erro) {
      if (!mounted) return;

      setState(() {
        erroBusca = 'Não foi possível pesquisar: $erro';
      });
    } finally {
      if (mounted) {
        setState(() {
          buscandoEndereco = false;
        });
      }
    }
  }

  // Seleciona o endereço e movimenta o mapa.
  Future<void> selecionarEndereco(
    Map<String, dynamic> endereco,
  ) async {
    final latitude = double.tryParse(
      endereco['lat'].toString(),
    );

    final longitude = double.tryParse(
      endereco['lon'].toString(),
    );

    if (latitude == null || longitude == null) {
      return;
    }

    final novaLocalizacao = LatLng(
      latitude,
      longitude,
    );

    if (!mounted) return;

    setState(() {
      localCliente = novaLocalizacao;
      resultados = [];
      erroBusca = null;
      enderecoController.text =
          endereco['display_name']?.toString() ?? '';
    });

    await mapaController?.animateCamera(
      CameraUpdate.newLatLngZoom(
        novaLocalizacao,
        17,
      ),
    );

    if (!mounted) return;

    FocusScope.of(context).unfocus();

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Endereço selecionado com sucesso!',
        ),
      ),
    );
  }


  // Permite escolher manualmente um ponto tocando no mapa ou arrastando o marcador.
  Future<void> selecionarPontoNoMapa(LatLng local) async {
    if (!mounted) return;
    setState(() {
      localCliente = local;
      carregando = false;
      resultados = [];
      erroBusca = null;
    });
    await buscarEnderecoPorCoordenadas(local);
  }

  Future<void> buscarEnderecoPorCoordenadas(LatLng local) async {
    try {
      if (ultimaBusca != null) {
        final decorrido = DateTime.now().difference(ultimaBusca!).inMilliseconds;
        if (decorrido < 1100) {
          await Future.delayed(Duration(milliseconds: 1100 - decorrido));
        }
      }

      final uri = Uri.https(
        'nominatim.openstreetmap.org',
        '/reverse',
        {
          'lat': local.latitude.toString(),
          'lon': local.longitude.toString(),
          'format': 'jsonv2',
          'addressdetails': '1',
          'accept-language': 'pt-BR',
        },
      );

      final headers = <String, String>{
        'Accept': 'application/json',
        'Accept-Language': 'pt-BR',
      };
      if (!kIsWeb) {
        headers['User-Agent'] = 'LojaExpress/1.0 (aplicativo de entrega)';
      }

      final resposta = await http.get(uri, headers: headers)
          .timeout(const Duration(seconds: 15));
      ultimaBusca = DateTime.now();

      if (resposta.statusCode != 200) {
        throw Exception('Serviço de endereços indisponível.');
      }

      final dados = jsonDecode(resposta.body);
      final nome = dados is Map
          ? dados['display_name']?.toString()
          : null;

      if (!mounted) return;
      setState(() {
        enderecoController.text =
            (nome == null || nome.trim().isEmpty)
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

  // Abre a rota de carro no Google Maps.
  Future<void> abrirRota() async {
    if (localCliente == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Selecione um endereço primeiro.'),
        ),
      );
      return;
    }

    final origem =
        '${localLoja.latitude},${localLoja.longitude}';

    final destino =
        '${localCliente!.latitude},${localCliente!.longitude}';

    final url = Uri.parse(
      'https://www.google.com/maps/dir/?api=1'
      '&origin=$origem'
      '&destination=$destino'
      '&travelmode=driving',
    );

    final abriu = await launchUrl(
      url,
      mode: LaunchMode.externalApplication,
    );

    if (!abriu && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Não foi possível abrir o Google Maps.'),
        ),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    buscarLocalizacao();
  }

  @override
  void dispose() {
    enderecoController.dispose();
    mapaController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FocusTraversalGroup(child: Scaffold(
      appBar: AppBar(
        title: const Text('Entrega - Loja Express'),
      ),
      body: Column(
        children: [
          // Campo de pesquisa de endereço.
          Padding(
            padding: const EdgeInsets.fromLTRB(
              12,
              12,
              12,
              4,
            ),
            child: Column(
              children: [
                TextField(
                  controller: enderecoController,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => buscarEndereco(),
                  decoration: InputDecoration(
                    labelText: 'Endereço de entrega',
                    hintText: 'Digite rua, bairro ou endereço',
                    prefixIcon: const Icon(Icons.search),
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      tooltip: 'Limpar pesquisa',
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        enderecoController.clear();

                        setState(() {
                          resultados = [];
                          erroBusca = null;
                        });
                      },
                    ),
                  ),
                ),

                const SizedBox(height: 8),

                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: buscandoEndereco
                        ? null
                        : buscarEndereco,
                    icon: buscandoEndereco
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                            ),
                          )
                        : const Icon(Icons.location_searching),
                    label: Text(
                      buscandoEndereco
                          ? 'Pesquisando...'
                          : 'Buscar endereço',
                    ),
                  ),
                ),

                if (erroBusca != null)
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(
                      erroBusca!,
                      style: const TextStyle(
                        color: Colors.red,
                      ),
                    ),
                  ),

                // Resultados encontrados.
                if (resultados.isNotEmpty)
                  Container(
                    constraints: const BoxConstraints(
                      maxHeight: 180,
                    ),
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: Colors.grey.shade300,
                      ),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: resultados.length,
                      itemBuilder: (context, index) {
                        final endereco = resultados[index];

                        final nome = endereco['display_name']
                            ?.toString() ?? 'Endereço encontrado';

                        return ListTile(
                          dense: true,
                          leading: const Icon(
                            Icons.location_on,
                            color: Colors.red,
                          ),
                          title: Text(
                            nome,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          onTap: () {
                            selecionarEndereco(endereco);
                          },
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),

          // Alternativa textual e controles utilizáveis sem gestos no mapa.
          if (localCliente != null)
            Semantics(
              container: true,
              liveRegion: true,
              label: 'Local de entrega selecionado. Latitude '
                  '${localCliente!.latitude.toStringAsFixed(6)}, '
                  'longitude ${localCliente!.longitude.toStringAsFixed(6)}. '
                  'Use a pesquisa de endereço para alterar o local sem tocar no mapa.',
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Row(
                  children: [
                    const Icon(Icons.location_on, semanticLabel: 'Local selecionado'),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Local selecionado: ${localCliente!.latitude.toStringAsFixed(5)}, '
                        '${localCliente!.longitude.toStringAsFixed(5)}. '
                        'Também é possível escolher pelo campo Endereço de entrega.',
                      ),
                    ),
                    IconButton(
                      tooltip: 'Centralizar mapa no local selecionado',
                      onPressed: () => mapaController?.animateCamera(
                        CameraUpdate.newLatLngZoom(localCliente!, 16),
                      ),
                      icon: const Icon(Icons.center_focus_strong),
                    ),
                  ],
                ),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.all(8),
              child: Semantics(
                liveRegion: true,
                child: const Text(
                  'Nenhum local selecionado. Pesquise um endereço ou use o botão Minha localização.',
                ),
              ),
            ),

          // Mapa Google Maps.
          Expanded(
            child: Stack(
              children: [
                ExcludeSemantics(
                  child: GoogleMap(
                  initialCameraPosition: CameraPosition(
                    target: localCliente ?? localLoja,
                    zoom: 14,
                  ),

                  onMapCreated: (mapController) {
                    mapaController = mapController;

                    if (localCliente != null) {
                      mapaController!.animateCamera(
                        CameraUpdate.newLatLngZoom(
                          localCliente!,
                          16,
                        ),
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
                        snippet: 'Blue Tree Towers Rio Poty',
                      ),
                      icon: BitmapDescriptor.defaultMarkerWithHue(
                        BitmapDescriptor.hueGreen,
                      ),
                    ),

                    if (localCliente != null)
                      Marker(
                        markerId: const MarkerId('cliente'),
                        position: localCliente!,
                        draggable: true,
                        onDragEnd: selecionarPontoNoMapa,
                        infoWindow: const InfoWindow(
                          title: 'Cliente',
                          snippet: 'Local de entrega - arraste para ajustar',
                        ),
                        icon: BitmapDescriptor.defaultMarkerWithHue(
                          BitmapDescriptor.hueRed,
                        ),
                      ),
                  },

                  myLocationEnabled: false,
                  myLocationButtonEnabled: false,
                ),
                ),

                if (carregando)
                  const Center(
                    child: CircularProgressIndicator(),
                  ),

                Positioned(
                  right: 12,
                  top: 12,
                  child: FloatingActionButton.small(
                    heroTag: 'gps',
                    tooltip: 'Minha localização',
                    onPressed: buscarLocalizacao,
                    child: const Icon(Icons.my_location),
                  ),
                ),
              ],
            ),
          ),

          // Créditos e botão de rota.
          Padding(
            padding: const EdgeInsets.fromLTRB(
              12,
              4,
              12,
              12,
            ),
            child: Column(
              children: [
                const Text(
                  'Pesquisa de endereços: © OpenStreetMap contributors',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey,
                  ),
                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: 8),

                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: abrirRota,
                    icon: const Icon(Icons.directions),
                    label: const Text(
                      'Traçar rota de entrega',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ));
  }
}
