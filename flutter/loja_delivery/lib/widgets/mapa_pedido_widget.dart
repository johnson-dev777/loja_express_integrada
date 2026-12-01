import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;

class MapaPedidoWidget extends StatefulWidget {
  final String pedidoId;
  final double latitudeDestino;
  final double longitudeDestino;

  const MapaPedidoWidget({
    super.key,
    required this.pedidoId,
    required this.latitudeDestino,
    required this.longitudeDestino,
  });

  @override
  State<MapaPedidoWidget> createState() => _MapaPedidoWidgetState();
}

class _MapaPedidoWidgetState extends State<MapaPedidoWidget> {
  static const LatLng origemLoja = LatLng(-5.087222, -42.796111);

  GoogleMapController? _mapaController;
  List<LatLng> _pontosRota = [];
  double? _distanciaKm;
  double? _duracaoMinutos;
  bool _carregandoRota = true;
  String? _erroRota;

  LatLng get destino => LatLng(
        widget.latitudeDestino,
        widget.longitudeDestino,
      );

  @override
  void initState() {
    super.initState();
    _carregarRota();
  }

  Future<void> _carregarRota() async {
    try {
      final uri = Uri.parse(
        'https://router.project-osrm.org/route/v1/driving/'
        '${origemLoja.longitude},${origemLoja.latitude};'
        '${widget.longitudeDestino},${widget.latitudeDestino}'
        '?overview=full&geometries=polyline&steps=false',
      );

      final resposta = await http.get(uri).timeout(
            const Duration(seconds: 18),
          );

      if (resposta.statusCode != 200) {
        throw Exception('Serviço de rotas indisponível (${resposta.statusCode}).');
      }

      final dados = jsonDecode(resposta.body);
      if (dados is! Map || dados['code'] != 'Ok') {
        throw Exception('Não foi possível calcular uma rota rodoviária.');
      }

      final rotas = dados['routes'];
      if (rotas is! List || rotas.isEmpty || rotas.first is! Map) {
        throw Exception('O serviço não retornou uma rota.');
      }

      final rota = Map<String, dynamic>.from(rotas.first as Map);
      final geometria = rota['geometry']?.toString();
      if (geometria == null || geometria.isEmpty) {
        throw Exception('A rota não possui geometria.');
      }

      final pontos = _decodificarPolyline(geometria);
      if (!mounted) return;

      setState(() {
        _pontosRota = pontos;
        _distanciaKm = rota['distance'] is num
            ? (rota['distance'] as num) / 1000
            : null;
        _duracaoMinutos = rota['duration'] is num
            ? (rota['duration'] as num) / 60
            : null;
        _carregandoRota = false;
      });

      _ajustarCamera();
    } catch (erro) {
      if (!mounted) return;
      setState(() {
        _carregandoRota = false;
        _erroRota = erro.toString();
      });
    }
  }

  List<LatLng> _decodificarPolyline(String encoded) {
    final pontos = <LatLng>[];
    int index = 0;
    int latitude = 0;
    int longitude = 0;

    while (index < encoded.length) {
      int resultado = 0;
      int shift = 0;
      int byte;
      do {
        byte = encoded.codeUnitAt(index++) - 63;
        resultado |= (byte & 0x1f) << shift;
        shift += 5;
      } while (byte >= 0x20 && index < encoded.length);

      final deltaLatitude =
          (resultado & 1) != 0 ? ~(resultado >> 1) : (resultado >> 1);
      latitude += deltaLatitude;

      resultado = 0;
      shift = 0;
      do {
        byte = encoded.codeUnitAt(index++) - 63;
        resultado |= (byte & 0x1f) << shift;
        shift += 5;
      } while (byte >= 0x20 && index < encoded.length);

      final deltaLongitude =
          (resultado & 1) != 0 ? ~(resultado >> 1) : (resultado >> 1);
      longitude += deltaLongitude;

      pontos.add(LatLng(latitude / 1e5, longitude / 1e5));
    }

    return pontos;
  }

  Future<void> _ajustarCamera() async {
    if (_mapaController == null) return;
    try {
      await _mapaController!.animateCamera(
        CameraUpdate.newLatLngBounds(
          LatLngBounds(
            southwest: LatLng(
              origemLoja.latitude < widget.latitudeDestino
                  ? origemLoja.latitude
                  : widget.latitudeDestino,
              origemLoja.longitude < widget.longitudeDestino
                  ? origemLoja.longitude
                  : widget.longitudeDestino,
            ),
            northeast: LatLng(
              origemLoja.latitude > widget.latitudeDestino
                  ? origemLoja.latitude
                  : widget.latitudeDestino,
              origemLoja.longitude > widget.longitudeDestino
                  ? origemLoja.longitude
                  : widget.longitudeDestino,
            ),
          ),
          48,
        ),
      );
    } catch (_) {
      // A câmera pode ainda não estar pronta no primeiro frame.
    }
  }

  @override
  void dispose() {
    _mapaController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final marcadores = <Marker>{
      Marker(
        markerId: const MarkerId('loja'),
        position: origemLoja,
        infoWindow: const InfoWindow(title: 'Loja Express - origem'),
        icon: BitmapDescriptor.defaultMarkerWithHue(
          BitmapDescriptor.hueGreen,
        ),
      ),
      Marker(
        markerId: const MarkerId('cliente'),
        position: destino,
        infoWindow: const InfoWindow(title: 'Destino do cliente'),
        icon: BitmapDescriptor.defaultMarkerWithHue(
          BitmapDescriptor.hueRed,
        ),
      ),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(13),
          child: SizedBox(
            height: 230,
            child: ExcludeSemantics(
            child: GoogleMap(
              initialCameraPosition: CameraPosition(
                target: LatLng(
                  (origemLoja.latitude + destino.latitude) / 2,
                  (origemLoja.longitude + destino.longitude) / 2,
                ),
                zoom: 12,
              ),
              onMapCreated: (controller) {
                _mapaController = controller;
                _ajustarCamera();
              },
              markers: marcadores,
              polylines: _pontosRota.length >= 2
                  ? {
                      Polyline(
                        polylineId: PolylineId('rota-${widget.pedidoId}'),
                        points: _pontosRota,
                        color: const Color(0xFFFF6B35),
                        width: 5,
                      ),
                    }
                  : {},
              zoomControlsEnabled: true,
              myLocationButtonEnabled: false,
              mapToolbarEnabled: false,
            ),
          ),
          ),
        ),
        const SizedBox(height: 8),
        Semantics(
          container: true,
          liveRegion: true,
          label: 'Origem: Loja Express, Blue Tree Towers Rio Poty. '
              'Destino: latitude ${widget.latitudeDestino.toStringAsFixed(6)}, '
              'longitude ${widget.longitudeDestino.toStringAsFixed(6)}.',
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(
              'Origem: Loja Express, Blue Tree Towers Rio Poty. '
              'Destino: ${widget.latitudeDestino.toStringAsFixed(5)}, '
              '${widget.longitudeDestino.toStringAsFixed(5)}.',
            ),
          ),
        ),
        if (_carregandoRota)
          Semantics(
            liveRegion: true,
            label: 'Calculando a rota rodoviária',
            child: Row(
            children: [
              SizedBox(
                width: 15,
                height: 15,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              SizedBox(width: 9),
              Expanded(
                child: Text(
                  'Calculando rota rodoviária...',
                  style: TextStyle(fontSize: 12, color: Colors.black54),
                ),
              ),
            ],
          ),
          )
        else if (_distanciaKm != null && _duracaoMinutos != null)
          Semantics(
            container: true,
            liveRegion: true,
            label: 'Rota estimada: ${_distanciaKm!.toStringAsFixed(1)} quilômetros, '
                '${_duracaoMinutos!.round()} minutos.',
            child: Row(
            children: [
              const Icon(Icons.route, size: 18, color: Color(0xFFFF6B35)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${_distanciaKm!.toStringAsFixed(1)} km • '
                  '${_duracaoMinutos!.round()} min (estimativa)',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          )
        else
          Semantics(
            liveRegion: true,
            child: Text(
            'Rota rodoviária indisponível no momento. '
            'Os marcadores mostram a loja e o destino; use a navegação externa.',
            style: const TextStyle(fontSize: 12, color: Colors.deepOrange),
          ),
          ),
        if (_erroRota != null)
          const SizedBox(height: 3),
      ],
    );
  }
}
