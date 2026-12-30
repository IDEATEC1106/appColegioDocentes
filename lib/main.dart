import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:speech_to_text/speech_to_text.dart' as stt;

void main() {
  runApp(const AppColegioDocentes());
}

class AppColegioDocentes extends StatelessWidget {
  const AppColegioDocentes({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Agenda Virtual Docentes',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1B365D)),
        useMaterial3: true,
      ),
      home: const LoginScreen(),
    );
  }
}

const String _kBaseUrl = 'http://38.224.68.171:5006';

// ============================================================================
// MODELOS - AGENDA VIRTUAL & COMPORTAMIENTO
// ============================================================================
class AlumnoAgenda {
  final int idAlumno;
  final int idMatricula;
  final String codigo;
  final String nombre;
  final String grado;
  final String bim;
  final String bime; // Texto descriptivo para mostrar en UI (ej. "4to Bimestre")

  const AlumnoAgenda({
    required this.idAlumno,
    required this.idMatricula,
    required this.codigo,
    required this.nombre,
    required this.grado,
    required this.bim,
    required this.bime,
  });

  factory AlumnoAgenda.fromJson(Map<String, dynamic> json) {
    final bimeTexto = (json['Bime'] ??
            json['bime'] ??
            json['BIME'] ??
            json['compo_bime'] ??
            json['bim'] ??
            '')
        .toString()
        .trim();
    final bimCodigo = (json['bim'] ??
            json['compo_bime'] ??
            json['Bime'] ??
            json['bime'] ??
            '')
        .toString()
        .trim();

    return AlumnoAgenda(
      idAlumno: int.tryParse('${json['id_alumno'] ?? json['IdAlumno'] ?? 0}') ?? 0,
      idMatricula:
          int.tryParse('${json['id_matricula'] ?? json['IdMatricula'] ?? 0}') ?? 0,
      codigo: (json['Codigo'] ?? json['codigo'] ?? '').toString().trim(),
      nombre: (json['Nombre'] ??
              json['nombre'] ??
              json['apellidos_nombres'] ??
              '')
          .toString()
          .trim(),
      grado: (json['Grado'] ?? json['grado'] ?? '').toString().trim(),
      bim: bimCodigo,
      bime: bimeTexto,
    );
  }

  String get bimMostrar => bime.isNotEmpty ? bime : bim;
}

class ParametroItem {
  final String codigo;
  final String describe;
  final String orden;

  const ParametroItem({
    required this.codigo,
    required this.describe,
    required this.orden,
  });

  factory ParametroItem.fromJson(Map<String, dynamic> json) => ParametroItem(
        codigo: (json['param_codigo'] ?? '').toString().trim(),
        describe: (json['param_describe'] ?? '').toString().trim(),
        orden: (json['param_orden'] ?? '').toString().trim(),
      );
}

class CuadroDisciplinaItem {
  final String codigo;
  final String detalle;
  final double puntos;

  const CuadroDisciplinaItem({
    required this.codigo,
    required this.detalle,
    required this.puntos,
  });

  factory CuadroDisciplinaItem.fromJson(Map<String, dynamic> json) {
    final rawValor = json['disci_puntos'] ??
        json['Disci_Puntos'] ??
        json['puntos'] ??
        json['puntaje'] ??
        0;
    final rawPuntos = '$rawValor'.trim().replaceAll(',', '.');
    return CuadroDisciplinaItem(
      codigo: (json['disci_codigo'] ?? json['codigo'] ?? '').toString().trim(),
      detalle: (json['disci_detalle'] ?? json['detalle'] ?? '').toString().trim(),
      puntos: double.tryParse(rawPuntos) ?? 0.0,
    );
  }
}

class PeriodoBimestre {
  final String bimestre; // Valor exacto del SP: "0", "1", "2", "3"
  final String descripcion; // Texto exacto de Bime: "1er.BIMESTRE", etc.

  const PeriodoBimestre({
    required this.bimestre,
    required this.descripcion,
  });

  int get bimestreInt => int.tryParse(bimestre) ?? -1;

  factory PeriodoBimestre.fromJson(Map<String, dynamic> json) {
    final bim = (json['bimestre'] ??
            json['Bimestre'] ??
            json['BIMESTE'] ??
            json['compo_bime'] ??
            json['bim'] ??
            '')
        .toString()
        .trim();

    final desc = (json['Bime'] ??
            json['bime'] ??
            json['BIME'] ??
            json['descripcion'] ??
            '')
        .toString()
        .trim();

    return PeriodoBimestre(
      bimestre: bim,
      descripcion: desc.isNotEmpty ? desc : (bim.isNotEmpty ? 'Bimestre $bim' : ''),
    );
  }
}

class ComportamientoItem {
  final String fecha;
  final String tipo;
  final String nivel;
  final double puntos;
  final String comportamiento;
  final String observacion;

  const ComportamientoItem({
    required this.fecha,
    required this.tipo,
    required this.nivel,
    required this.puntos,
    required this.comportamiento,
    required this.observacion,
  });

  factory ComportamientoItem.fromJson(Map<String, dynamic> json) {
    final rawPuntos = '${json['Puntos'] ?? json['puntos'] ?? json['compo_puntos'] ?? 0}'
        .trim()
        .replaceAll(',', '.');
    return ComportamientoItem(
      fecha: (json['Fecha'] ?? json['fecha'] ?? json['compo_fecha'] ?? '').toString().trim(),
      tipo: (json['Tipo'] ?? json['tipo'] ?? json['compo_tipo'] ?? '').toString().trim(),
      nivel: (json['Nivel'] ?? json['nivel'] ?? json['compo_nivel'] ?? '').toString().trim(),
      puntos: double.tryParse(rawPuntos) ?? 0.0,
      comportamiento: (json['Comportamiento'] ??
              json['comportamiento'] ??
              json['Detalle'] ??
              json['detalle'] ??
              '')
          .toString()
          .trim(),
      observacion: (json['Observacion'] ??
              json['Observación'] ??
              json['observacion'] ??
              json['compo_observa'] ??
              '')
          .toString()
          .trim(),
    );
  }

  bool get esDemerito {
    final t = tipo.toLowerCase();
    return t == '0' || t.contains('demerito') || t.contains('demérito');
  }
}

// ============================================================================
// 1. PANTALLA DE LOGIN
// ============================================================================
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final String _baseUrl = _kBaseUrl;

  final TextEditingController _usuarioController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _isLoading = false;
  bool _obscurePassword = true;

  Future<void> _iniciarSesion() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final url = Uri.parse('$_baseUrl/api/docente/login');
      final response = await http
          .post(
            url,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'per_login': _usuarioController.text.trim(),
              'per_passw': _passwordController.text.trim(),
            }),
          )
          .timeout(const Duration(seconds: 10));

      final Map<String, dynamic> respuesta = jsonDecode(response.body);

      if (!mounted) return;

      if (response.statusCode == 200 && respuesta['success'] == true) {
        final data = respuesta['data'];
        final String nombres = data['per_nombres'] ?? 'Docente';
        final String cargo = data['Cargo'] ?? 'Personal';

        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => MenuDocenteScreen(
              perNombres: nombres,
              cargo: cargo,
              datosDocente: Map<String, dynamic>.from(data['raw'] ?? data ?? {}),
            ),
          ),
        );
      } else {
        _mostrarMensaje(respuesta['message'] ?? 'Credenciales incorrectas', esError: true);
      }
    } catch (e) {
      if (mounted) {
        _mostrarMensaje('No se pudo conectar con el servidor: $e', esError: true);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _mostrarMensaje(String texto, {bool esError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(texto),
        backgroundColor: esError ? Colors.red.shade700 : Colors.green.shade700,
      ),
    );
  }

  @override
  void dispose() {
    _usuarioController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F9),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Card(
            elevation: 4,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircleAvatar(
                      radius: 40,
                      backgroundColor: Color(0xFF1B365D),
                      child: Icon(Icons.school, size: 42, color: Colors.white),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Portal Docente',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1B365D),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Agenda Virtual Institucional',
                      style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
                    ),
                    const SizedBox(height: 28),
                    TextFormField(
                      controller: _usuarioController,
                      decoration: InputDecoration(
                        labelText: 'Usuario',
                        prefixIcon: const Icon(Icons.person_outline),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      validator: (value) =>
                          (value == null || value.trim().isEmpty) ? 'Ingrese su usuario' : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      decoration: InputDecoration(
                        labelText: 'Clave de acceso',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscurePassword ? Icons.visibility_off : Icons.visibility,
                          ),
                          onPressed: () {
                            setState(() => _obscurePassword = !_obscurePassword);
                          },
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      validator: (value) =>
                          (value == null || value.trim().isEmpty) ? 'Ingrese su clave' : null,
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : _iniciarSesion,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF1B365D),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: _isLoading
                            ? const SizedBox(
                                height: 24,
                                width: 24,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2.5,
                                ),
                              )
                            : const Text(
                                'INGRESAR',
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// 2. PANTALLA DE MENÚ PRINCIPAL
// ============================================================================
class MenuDocenteScreen extends StatelessWidget {
  final String perNombres;
  final String cargo;
  final Map<String, dynamic> datosDocente;

  const MenuDocenteScreen({
    super.key,
    required this.perNombres,
    required this.cargo,
    required this.datosDocente,
  });

  int get _idPersonal =>
      int.tryParse(
        '${datosDocente['id_personal'] ?? datosDocente['id_persona'] ?? datosDocente['IdPersonal'] ?? 0}',
      ) ??
      0;

  void _cerrarSesion(BuildContext context) {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => const LoginScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F9),
      appBar: AppBar(
        title: const Text('Menú Principal'),
        backgroundColor: const Color(0xFF1B365D),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Cerrar sesión',
            icon: const Icon(Icons.logout),
            onPressed: () => _cerrarSesion(context),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: const BoxDecoration(
              color: Color(0xFF1B365D),
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(24),
                bottomRight: Radius.circular(24),
              ),
            ),
            child: Row(
              children: [
                const CircleAvatar(
                  radius: 28,
                  backgroundColor: Colors.white24,
                  child: Icon(Icons.person, size: 32, color: Colors.white),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        perNombres,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.amber.shade700,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          cargo,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Text(
                  'Seleccione una opción',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF333333),
                  ),
                ),
                const SizedBox(height: 16),
                _buildMenuCard(
                  context: context,
                  titulo: 'Toma de Asistencia',
                  subtitulo: 'Registro diario de asistencia por aula y curso',
                  icono: Icons.fact_check_outlined,
                  color: const Color(0xFF2E7D32),
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Abriendo Toma de Asistencia...')),
                    );
                  },
                ),
                const SizedBox(height: 14),
                _buildMenuCard(
                  context: context,
                  titulo: 'Agenda Virtual',
                  subtitulo: 'Envío de comunicados, tareas y notificaciones push',
                  icono: Icons.event_note_outlined,
                  color: const Color(0xFF1565C0),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => AgendaVirtualScreen(
                          idPersonal: _idPersonal,
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 14),
                _buildMenuCard(
                  context: context,
                  titulo: 'Consulta de Comportamiento',
                  subtitulo: 'Historial de incidencias y conducta del estudiante',
                  icono: Icons.psychology_alt_outlined,
                  color: const Color(0xFFEF6C00),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const ConsultaComportamientoScreen(),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuCard({
    required BuildContext context,
    required String titulo,
    required String subtitulo,
    required IconData icono,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18.0),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icono, size: 32, color: color),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titulo,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1E293B),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitulo,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_ios, size: 18, color: Colors.grey.shade400),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// 3. PANTALLA DE AGENDA VIRTUAL (MANUAL + VOZ CON IA)
// ============================================================================
class AgendaVirtualScreen extends StatefulWidget {
  final int idPersonal;

  const AgendaVirtualScreen({
    super.key,
    required this.idPersonal,
  });

  @override
  State<AgendaVirtualScreen> createState() => _AgendaVirtualScreenState();
}

class _AgendaVirtualScreenState extends State<AgendaVirtualScreen> {
  final String _baseUrl = _kBaseUrl;
  final TextEditingController _buscarCtrl = TextEditingController();
  final TextEditingController _observaCtrl = TextEditingController();
  final DateTime _fechaRegistro = DateTime.now();

  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _escuchandoVoz = false;
  bool _interpretandoIA = false;
  String _textoVozActual = '';
  String _origenRegistroActual = 'MANUAL';
  String? _textoOriginalVoz;

  bool _buscandoAlumnos = false;
  bool _cargandoTipos = false;
  bool _cargandoNiveles = false;
  bool _cargandoDetalles = false;
  bool _guardando = false;

  List<AlumnoAgenda> _alumnos = [];
  AlumnoAgenda? _alumnoSeleccionado;

  List<ParametroItem> _tipos = [];
  ParametroItem? _tipoSeleccionado;

  List<ParametroItem> _niveles = [];
  ParametroItem? _nivelSeleccionado;

  List<CuadroDisciplinaItem> _detalles = [];
  CuadroDisciplinaItem? _detalleSeleccionado;

  bool get _esDemerito {
    final desc = (_tipoSeleccionado?.describe ?? '').toLowerCase();
    return desc.contains('demerito') || desc.contains('demérito');
  }

  bool get _esMerito {
    final desc = (_tipoSeleccionado?.describe ?? '').toLowerCase();
    return (desc.contains('merito') || desc.contains('mérito')) && !_esDemerito;
  }

  bool get _requiereDetalle => _esDemerito || _esMerito;

  String get _fechaFormateada =>
      '${_fechaRegistro.day.toString().padLeft(2, '0')}/'
      '${_fechaRegistro.month.toString().padLeft(2, '0')}/'
      '${_fechaRegistro.year}';

  String _formatearPuntos(double valor) {
    if (valor == valor.truncateToDouble()) {
      return valor.toInt().toString();
    }
    return valor.toString();
  }

  @override
  void initState() {
    super.initState();
    _cargarTiposComportamiento();
  }

  @override
  void dispose() {
    _speech.stop();
    _buscarCtrl.dispose();
    _observaCtrl.dispose();
    super.dispose();
  }

  Future<void> _alternarDictadoVoz() async {
  if (_escuchandoVoz) {
    await _speech.stop();
    if (mounted) setState(() => _escuchandoVoz = false);
    if (_textoVozActual.trim().isNotEmpty) {
      await _interpretarConIA(_textoVozActual.trim());
    }
    return;
  }

  final ok = await _speech.initialize(
    onStatus: (status) => debugPrint('STT status: $status'),
    onError: (err) {
      debugPrint('STT error: ${err.errorMsg} (perm=${err.permanent})');
      if (mounted) {
        setState(() => _escuchandoVoz = false);
        _msg('Error de micrófono: ${err.errorMsg}', error: true);
      }
    },
  );
  if (!ok) {
    if (mounted) _msg('Reconocimiento de voz no disponible en este equipo', error: true);
    return;
  }

  if (!mounted) return;
  setState(() {
    _escuchandoVoz = true;
    _textoVozActual = '';
  });

  await _speech.listen(
    localeId: 'es_PE',
    onResult: (res) {
      debugPrint('STT text: ${res.recognizedWords} | final=${res.finalResult}');
      if (!mounted) return;
      setState(() => _textoVozActual = res.recognizedWords);
      if (res.finalResult) {
        setState(() => _escuchandoVoz = false);
        if (_textoVozActual.trim().isNotEmpty) {
          _interpretarConIA(_textoVozActual.trim());
        }
      }
    },
  );
}

  Future<void> _interpretarConIA(String textoVoz) async {
    setState(() => _interpretandoIA = true);
    try {
      final res = await http
          .post(
            Uri.parse('$_baseUrl/api/ia/interpretar-incidencia'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'texto_voz': textoVoz}),
          )
          .timeout(const Duration(seconds: 15));

      final body = jsonDecode(res.body) as Map<String, dynamic>;
      if (!mounted) return;

      if (res.statusCode != 200 || body['success'] != true) {
        _msg(body['message'] ?? 'No se pudo interpretar el dictado', error: true);
        return;
      }

      _origenRegistroActual = 'VOZ_IA';
      _textoOriginalVoz = textoVoz;

      final candidatosRaw = (body['candidatos_alumno'] as List? ?? []);
      final candidatos = candidatosRaw
          .map((e) => AlumnoAgenda.fromJson(Map<String, dynamic>.from(e)))
          .toList();

      final discMap = body['disciplina'] as Map<String, dynamic>?;
      final obs = (body['compo_observa'] ?? '').toString().trim();

      setState(() {
        _alumnos = candidatos;
        if (candidatos.length == 1) {
          _alumnoSeleccionado = candidatos.first;
        }
        if (obs.isNotEmpty) {
          _observaCtrl.text = obs.length > 120 ? obs.substring(0, 120) : obs;
        }
      });

      if (discMap != null) {
        final tipoIA = (discMap['disci_tipo'] ?? '').toString().trim();
        final codIA = (discMap['disci_codigo'] ?? '').toString().trim();
        final detIA = (discMap['disci_detalle'] ?? '').toString().trim();
        final ptsIA =
            double.tryParse('${discMap['disci_puntos'] ?? 0}'.replaceAll(',', '.')) ??
                0.0;

        ParametroItem? tipoMatch;
        for (final t in _tipos) {
          if (t.orden.startsWith(tipoIA)) {
            tipoMatch = t;
            break;
          }
        }
        if (tipoMatch != null) {
          setState(() {
            _tipoSeleccionado = tipoMatch;
            _detalleSeleccionado = CuadroDisciplinaItem(
              codigo: codIA,
              detalle: detIA,
              puntos: ptsIA,
            );
          });
          if (tipoIA == '0') {
            await _cargarNivelesSancion();
          } else if (tipoIA == '1') {
            await _cargarDetallesMeritos();
          }
        }
      }

      _msg('Dictado interpretado. Revisa y pulsa GUARDAR REGISTRO.');
    } catch (e) {
      if (mounted) _msg('Error IA: $e', error: true);
    } finally {
      if (mounted) setState(() => _interpretandoIA = false);
    }
  }

  Future<void> _cargarTiposComportamiento() async {
    setState(() => _cargandoTipos = true);
    try {
      final uri = Uri.parse('$_baseUrl/api/parametros')
          .replace(queryParameters: {'cat': '028'});
      final res = await http.get(uri).timeout(const Duration(seconds: 12));
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode == 200 && body['success'] == true) {
        final rawList = (body['data'] as List? ?? []);
        setState(() {
          _tipos = rawList
              .map((e) => ParametroItem.fromJson(Map<String, dynamic>.from(e)))
              .toList();
        });
      } else {
        _msg(body['message'] ?? 'No se pudo cargar tipos', error: true);
      }
    } catch (e) {
      _msg('Error al cargar tipos: $e', error: true);
    } finally {
      if (mounted) setState(() => _cargandoTipos = false);
    }
  }

  Future<void> _buscarAlumnos() async {
    final query = _buscarCtrl.text.trim();
    if (query.isEmpty) {
      _msg('Ingrese los apellidos o parte de ellos', error: true);
      return;
    }

    setState(() {
      _buscandoAlumnos = true;
      _alumnos = [];
      _alumnoSeleccionado = null;
    });

    try {
      final uri = Uri.parse('$_baseUrl/api/agenda/alumnos')
          .replace(queryParameters: {'apellido': query});
      final res = await http.get(uri).timeout(const Duration(seconds: 12));
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode == 200 && body['success'] == true) {
        final rawList = (body['data'] as List? ?? []);
        setState(() {
          _alumnos = rawList
              .map((e) => AlumnoAgenda.fromJson(Map<String, dynamic>.from(e)))
              .toList();
        });
        if (_alumnos.isEmpty) {
          _msg('No se encontraron estudiantes');
        }
      } else {
        _msg(body['message'] ?? 'Error al buscar estudiantes', error: true);
      }
    } catch (e) {
      _msg('Error al buscar estudiantes: $e', error: true);
    } finally {
      if (mounted) setState(() => _buscandoAlumnos = false);
    }
  }

  Future<void> _cargarNivelesSancion() async {
    if (_niveles.isNotEmpty) return;
    setState(() => _cargandoNiveles = true);
    try {
      final uri = Uri.parse('$_baseUrl/api/parametros')
          .replace(queryParameters: {'cat': '029'});
      final res = await http.get(uri).timeout(const Duration(seconds: 12));
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode == 200 && body['success'] == true) {
        final rawList = (body['data'] as List? ?? []);
        setState(() {
          _niveles = rawList
              .map((e) => ParametroItem.fromJson(Map<String, dynamic>.from(e)))
              .toList();
        });
      } else {
        _msg(body['message'] ?? 'No se pudo cargar niveles', error: true);
      }
    } catch (e) {
      _msg('Error al cargar niveles: $e', error: true);
    } finally {
      if (mounted) setState(() => _cargandoNiveles = false);
    }
  }

  Future<void> _cargarDetallesDisciplina(String paramOrden) async {
    setState(() {
      _cargandoDetalles = true;
      _detalles = [];
      _detalleSeleccionado = null;
    });
    try {
      final uri = Uri.parse('$_baseUrl/api/agenda/demeritos')
          .replace(queryParameters: {'param_orden': paramOrden});
      final res = await http.get(uri).timeout(const Duration(seconds: 12));
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode == 200 && body['success'] == true) {
        final rawList = (body['data'] as List? ?? []);
        setState(() {
          _detalles = rawList
              .map((e) => CuadroDisciplinaItem.fromJson(Map<String, dynamic>.from(e)))
              .toList();
        });
      } else {
        _msg(body['message'] ?? 'No se pudo cargar detalles', error: true);
      }
    } catch (e) {
      _msg('Error al cargar detalles: $e', error: true);
    } finally {
      if (mounted) setState(() => _cargandoDetalles = false);
    }
  }

  Future<void> _cargarDetallesMeritos() async {
    setState(() {
      _cargandoDetalles = true;
      _detalles = [];
      _detalleSeleccionado = null;
    });
    try {
      final uri = Uri.parse('$_baseUrl/api/agenda/meritos');
      final res = await http.get(uri).timeout(const Duration(seconds: 12));
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode == 200 && body['success'] == true) {
        final rawList = (body['data'] as List? ?? []);
        setState(() {
          _detalles = rawList
              .map((e) => CuadroDisciplinaItem.fromJson(Map<String, dynamic>.from(e)))
              .toList();
        });
      } else {
        _msg(body['message'] ?? 'No se pudo cargar méritos', error: true);
      }
    } catch (e) {
      _msg('Error al cargar méritos: $e', error: true);
    } finally {
      if (mounted) setState(() => _cargandoDetalles = false);
    }
  }

  Future<void> _abrirSelectorDetalle() async {
    if (_cargandoDetalles) return;
    if (_detalles.isEmpty) {
      _msg(
        _esMerito
            ? 'No hay méritos disponibles'
            : 'No hay detalles disponibles para este nivel',
        error: true,
      );
      return;
    }

    final seleccionado = await showModalBottomSheet<CuadroDisciplinaItem>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.65,
            minChildSize: 0.4,
            maxChildSize: 0.9,
            builder: (_, controller) {
              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                    child: Text(
                      _esMerito
                          ? 'Seleccione el detalle del mérito'
                          : 'Seleccione el detalle del comportamiento',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: ListView.separated(
                      controller: controller,
                      itemCount: _detalles.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final item = _detalles[i];
                        final esActual = _detalleSeleccionado?.codigo == item.codigo &&
                            _detalleSeleccionado?.detalle == item.detalle;
                        return ListTile(
                          selected: esActual,
                          selectedTileColor: const Color(0xFFE3F2FD),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                          title: Text(
                            item.detalle,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 14, height: 1.3),
                          ),
                          trailing: esActual
                              ? const Icon(Icons.check_circle, color: Color(0xFF1565C0))
                              : const Icon(Icons.chevron_right),
                          onTap: () => Navigator.pop(ctx, item),
                        );
                      },
                    ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );

    if (seleccionado != null) {
      setState(() => _detalleSeleccionado = seleccionado);
    }
  }

  Future<void> _guardarRegistro() async {
    if (_alumnoSeleccionado == null) {
      _msg('Seleccione un estudiante', error: true);
      return;
    }
    if (_tipoSeleccionado == null || _tipoSeleccionado!.orden.isEmpty) {
      _msg('Seleccione el tipo de comportamiento', error: true);
      return;
    }
    if (_esDemerito) {
      if (_nivelSeleccionado == null) {
        _msg('Seleccione el nivel de sanción', error: true);
        return;
      }
      if (_detalleSeleccionado == null) {
        _msg('Seleccione el detalle del comportamiento', error: true);
        return;
      }
    } else if (_esMerito) {
      if (_detalleSeleccionado == null) {
        _msg('Seleccione el detalle del mérito', error: true);
        return;
      }
    }

    final alumno = _alumnoSeleccionado!;
    final tipo = _tipoSeleccionado!;
    final compoTipo = _esMerito ? '1' : tipo.orden.substring(0, 1);
    final compoNivel = _esMerito ? '-' : (_nivelSeleccionado?.orden ?? '-');
    final compoBime = alumno.bim.isNotEmpty ? alumno.bim.substring(0, 1) : '1';
    final requestUuid =
        '${widget.idPersonal}_${alumno.idAlumno}_${DateTime.now().microsecondsSinceEpoch}';

    final payload = {
      'compo_fecha': _fechaRegistro.toIso8601String(),
      'id_alumno': alumno.idAlumno,
      'id_matricula': alumno.idMatricula,
      'compo_bime': compoBime,
      'compo_tipo': compoTipo,
      'compo_nivel': compoNivel,
      'compo_codigo': _requiereDetalle ? _detalleSeleccionado!.codigo : null,
      'compo_puntos': _requiereDetalle ? _detalleSeleccionado!.puntos : 0,
      'id_personal': widget.idPersonal,
      'compo_observa': _observaCtrl.text.trim(),
      'origen_registro': _origenRegistroActual,
      'texto_original_voz': _textoOriginalVoz,
      'request_uuid': requestUuid,
    };

    setState(() => _guardando = true);
    try {
      final res = await http
          .post(
            Uri.parse('$_baseUrl/api/agenda/comportamiento'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 12));

      final body = jsonDecode(res.body) as Map<String, dynamic>;
      if (!mounted) return;

      if (res.statusCode >= 200 && res.statusCode < 300 && body['success'] == true) {
        _msg(
          body['duplicado'] == true
              ? 'Registro ya estaba guardado (evitado duplicado)'
              : 'Registro guardado correctamente',
        );
        setState(() {
          _alumnoSeleccionado = null;
          _alumnos = [];
          _buscarCtrl.clear();
          _tipoSeleccionado = null;
          _nivelSeleccionado = null;
          _detalleSeleccionado = null;
          _detalles = [];
          _observaCtrl.clear();
          _origenRegistroActual = 'MANUAL';
          _textoOriginalVoz = null;
          _textoVozActual = '';
        });
      } else {
        _msg(body['message'] ?? 'No se pudo guardar el registro', error: true);
      }
    } catch (e) {
      if (mounted) _msg('Error al guardar: $e', error: true);
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  void _msg(String texto, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(texto),
        backgroundColor: error ? Colors.red.shade700 : Colors.green.shade700,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool detalleHabilitado = _esMerito || _nivelSeleccionado != null;

    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F9),
      appBar: AppBar(
        title: const Text('Agenda Virtual'),
        backgroundColor: const Color(0xFF1565C0),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: _escuchandoVoz ? 'Detener dictado' : 'Registrar por voz (IA)',
            icon: Icon(_escuchandoVoz ? Icons.mic_off : Icons.mic),
            onPressed: _interpretandoIA ? null : _alternarDictadoVoz,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_escuchandoVoz || _interpretandoIA || _textoVozActual.isNotEmpty) ...[
            Card(
              color: const Color(0xFFEDE7F6),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    if (_interpretandoIA)
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    else
                      Icon(
                        _escuchandoVoz ? Icons.hearing : Icons.auto_awesome,
                        color: const Color(0xFF5E35B1),
                      ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _interpretandoIA
                            ? 'Interpretando con IA: "$_textoVozActual"'
                            : (_escuchandoVoz
                                ? (_textoVozActual.isEmpty
                                    ? 'Escuchando... dicta código o apellido y motivo'
                                    : _textoVozActual)
                                : 'Último dictado: "$_textoVozActual"'),
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          TextFormField(
            initialValue: _fechaFormateada,
            readOnly: true,
            enabled: false,
            decoration: InputDecoration(
              labelText: 'Fecha de registro',
              prefixIcon: const Icon(Icons.calendar_today),
              filled: true,
              fillColor: Colors.grey.shade200,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _buscarCtrl,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _buscarAlumnos(),
                  decoration: InputDecoration(
                    labelText: 'Buscar estudiante por apellidos',
                    prefixIcon: const Icon(Icons.search),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 54,
                child: ElevatedButton(
                  onPressed: _buscandoAlumnos ? null : _buscarAlumnos,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1B365D),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: _buscandoAlumnos
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('Buscar'),
                ),
              ),
            ],
          ),
          if (_alumnos.isNotEmpty) ...[
            const SizedBox(height: 10),
            Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 200),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: _alumnos.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final a = _alumnos[index];
                    final sel = _alumnoSeleccionado?.idMatricula == a.idMatricula &&
                        _alumnoSeleccionado?.idAlumno == a.idAlumno;
                    return ListTile(
                      selected: sel,
                      title: Text(a.nombre, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(
                          'Código: ${a.codigo}  •  Grado: ${a.grado}  •  Bim: ${a.bimMostrar}'),
                      trailing: sel
                          ? const Icon(Icons.check_circle, color: Color(0xFF1565C0))
                          : null,
                      onTap: () => setState(() => _alumnoSeleccionado = a),
                    );
                  },
                ),
              ),
            ),
          ],
          if (_alumnoSeleccionado != null) ...[
            const SizedBox(height: 12),
            Card(
              color: const Color(0xFFE3F2FD),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: ListTile(
                leading: const Icon(Icons.person, color: Color(0xFF1565C0)),
                title: Text(
                  _alumnoSeleccionado!.nombre,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  'Código: ${_alumnoSeleccionado!.codigo}  |  Grado: ${_alumnoSeleccionado!.grado}  |  Bim: ${_alumnoSeleccionado!.bimMostrar}',
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          DropdownButtonFormField<ParametroItem>(
            value: _tipoSeleccionado,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: _cargandoTipos ? 'Cargando tipos...' : 'Tipo de comportamiento',
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
            items: _tipos
                .map((item) => DropdownMenuItem(value: item, child: Text(item.describe)))
                .toList(),
            onChanged: (val) {
              setState(() {
                _tipoSeleccionado = val;
                _nivelSeleccionado = null;
                _detalleSeleccionado = null;
                _detalles = [];
              });
              if (_esDemerito) {
                _cargarNivelesSancion();
              } else if (_esMerito) {
                _cargarDetallesMeritos();
              }
            },
          ),
          if (_esDemerito) ...[
            const SizedBox(height: 14),
            DropdownButtonFormField<ParametroItem>(
              value: _nivelSeleccionado,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: _cargandoNiveles ? 'Cargando niveles...' : 'Nivel de sanción',
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              items: _niveles
                  .map((item) => DropdownMenuItem(value: item, child: Text(item.describe)))
                  .toList(),
              onChanged: (val) {
                setState(() {
                  _nivelSeleccionado = val;
                  _detalleSeleccionado = null;
                  _detalles = [];
                });
                if (val != null && val.orden.isNotEmpty) {
                  _cargarDetallesDisciplina(val.orden);
                }
              },
            ),
          ],
          if (_requiereDetalle) ...[
            const SizedBox(height: 14),
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: detalleHabilitado ? _abrirSelectorDetalle : null,
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: _cargandoDetalles
                      ? 'Cargando detalles...'
                      : (_esMerito ? 'Detalle del mérito' : 'Detalle del comportamiento'),
                  filled: true,
                  fillColor: detalleHabilitado ? Colors.white : Colors.grey.shade100,
                  suffixIcon: const Icon(Icons.arrow_drop_down),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: Text(
                  _detalleSeleccionado?.detalle ??
                      (!detalleHabilitado
                          ? 'Primero seleccione el nivel de sanción'
                          : 'Toca para elegir un detalle'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _detalleSeleccionado == null
                        ? Colors.grey.shade600
                        : Colors.black87,
                  ),
                ),
              ),
            ),
            if (_detalleSeleccionado != null) ...[
              const SizedBox(height: 10),
              Card(
                color: const Color(0xFFFFF8E1),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Row(
                    children: [
                      const Icon(Icons.stars_outlined, color: Color(0xFFEF6C00)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Puntaje: ${_formatearPuntos(_detalleSeleccionado!.puntos)}',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                      ),
                      Text(
                        'Cód: ${_detalleSeleccionado!.codigo}',
                        style: TextStyle(fontSize: 14, color: Colors.grey.shade700),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
          const SizedBox(height: 14),
          TextField(
            controller: _observaCtrl,
            maxLength: 120,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: 'Observaciones',
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 50,
            child: ElevatedButton.icon(
              onPressed: _guardando ? null : _guardarRegistro,
              icon: _guardando
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.save_outlined),
              label: const Text(
                'GUARDAR REGISTRO',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1565C0),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// 4. PANTALLA DE CONSULTA DE COMPORTAMIENTO
// ============================================================================
class ConsultaComportamientoScreen extends StatefulWidget {
  const ConsultaComportamientoScreen({super.key});

  @override
  State<ConsultaComportamientoScreen> createState() =>
      _ConsultaComportamientoScreenState();
}

class _ConsultaComportamientoScreenState
    extends State<ConsultaComportamientoScreen> {
  final String _baseUrl = _kBaseUrl;
  final TextEditingController _buscarCtrl = TextEditingController();
  final int _anioActual = DateTime.now().year;

  bool _buscandoAlumnos = false;
  bool _cargandoPeriodos = false;
  bool _cargandoDatos = false;

  List<AlumnoAgenda> _alumnos = [];
  AlumnoAgenda? _alumnoSeleccionado;

  List<PeriodoBimestre> _periodos = [];
  String? _bimestreSeleccionado;

  List<ComportamientoItem> _registros = [];
  double _totalDemeritos = 0; // Tipo 0
  double _totalMeritos = 0; // Tipo 1
  double _notaFinal = 20;

  String _formatearPuntos(double valor) {
    if (valor == valor.truncateToDouble()) {
      return valor.toInt().toString();
    }
    return valor.toStringAsFixed(2);
  }

  @override
  void initState() {
    super.initState();
    _cargarPeriodos();
  }

  @override
  void dispose() {
    _buscarCtrl.dispose();
    super.dispose();
  }

  Future<void> _cargarPeriodos() async {
    setState(() => _cargandoPeriodos = true);
    try {
      final uri = Uri.parse('$_baseUrl/api/periodos')
          .replace(queryParameters: {'anio': '$_anioActual'});
      final res = await http.get(uri).timeout(const Duration(seconds: 12));

      if (res.statusCode != 200) {
        _msg('Error HTTP ${res.statusCode} al cargar periodos', error: true);
        return;
      }

      final decoded = jsonDecode(res.body);
      List<dynamic> rawList = [];

      if (decoded is List) {
        rawList = decoded;
      } else if (decoded is Map<String, dynamic>) {
        if (decoded['success'] == false || decoded['ok'] == false) {
          _msg(
            decoded['message'] ?? decoded['error'] ?? 'No se pudieron cargar los periodos',
            error: true,
          );
          return;
        }
        rawList = (decoded['data'] ?? decoded['periodos'] ?? []) as List<dynamic>;
      }

      final lista = rawList
          .map((e) => PeriodoBimestre.fromJson(Map<String, dynamic>.from(e as Map)))
          .where((p) => p.bimestre.isNotEmpty)
          .toList();

      setState(() {
        _periodos = lista;
        if (_periodos.isNotEmpty &&
            !_periodos.any((p) => p.bimestre == _bimestreSeleccionado)) {
          _bimestreSeleccionado = _periodos.first.bimestre;
        }
      });

      if (lista.isEmpty) {
        _msg('El servidor no devolvió periodos para $_anioActual', error: true);
      }
    } catch (e) {
      _msg('Error al cargar periodos: $e', error: true);
    } finally {
      if (mounted) setState(() => _cargandoPeriodos = false);
    }
  }

  Future<void> _buscarAlumnos() async {
    final query = _buscarCtrl.text.trim();
    if (query.isEmpty) {
      _msg('Ingrese los apellidos o parte de ellos', error: true);
      return;
    }

    setState(() {
      _buscandoAlumnos = true;
      _alumnos = [];
      _alumnoSeleccionado = null;
      _registros = [];
      _totalDemeritos = 0;
      _totalMeritos = 0;
      _notaFinal = 20;
    });

    try {
      final uri = Uri.parse('$_baseUrl/api/agenda/alumnos')
          .replace(queryParameters: {'apellido': query});
      final res = await http.get(uri).timeout(const Duration(seconds: 12));
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode == 200 && body['success'] == true) {
        final rawList = (body['data'] as List? ?? []);
        setState(() {
          _alumnos = rawList
              .map((e) => AlumnoAgenda.fromJson(Map<String, dynamic>.from(e)))
              .toList();
        });
        if (_alumnos.isEmpty) {
          _msg('No se encontraron estudiantes');
        }
      } else {
        _msg(body['message'] ?? 'Error al buscar estudiantes', error: true);
      }
    } catch (e) {
      _msg('Error al buscar estudiantes: $e', error: true);
    } finally {
      if (mounted) setState(() => _buscandoAlumnos = false);
    }
  }

  void _seleccionarAlumno(AlumnoAgenda alumno) {
    FocusScope.of(context).unfocus();
    setState(() {
      _alumnoSeleccionado = alumno;
      _alumnos = [];
      if (_periodos.any((p) => p.bimestre == alumno.bim)) {
        _bimestreSeleccionado = alumno.bim;
      }
    });
    _consultarComportamiento();
  }

  Future<void> _consultarComportamiento() async {
    if (_alumnoSeleccionado == null ||
        _bimestreSeleccionado == null ||
        _bimestreSeleccionado!.isEmpty) {
      return;
    }

    final idAlumno = _alumnoSeleccionado!.idAlumno;
    final bimestre = _bimestreSeleccionado!;

    setState(() => _cargandoDatos = true);

    try {
      final uriLista = Uri.parse('$_baseUrl/api/comportamiento/lista').replace(
        queryParameters: {
          'anio': '$_anioActual',
          'id_alumno': '$idAlumno',
          'bimestre': bimestre,
        },
      );
      final uriTotales = Uri.parse('$_baseUrl/api/comportamiento/totales').replace(
        queryParameters: {
          'id_alumno': '$idAlumno',
          'bimestre': bimestre,
        },
      );

      final responses = await Future.wait([
        http.get(uriLista).timeout(const Duration(seconds: 12)),
        http.get(uriTotales).timeout(const Duration(seconds: 12)),
      ]);

      if (responses[0].statusCode == 200) {
        final bodyLista = jsonDecode(responses[0].body) as Map<String, dynamic>;
        final rawList = (bodyLista['data'] as List? ?? []);
        setState(() {
          _registros = rawList
              .map((e) => ComportamientoItem.fromJson(Map<String, dynamic>.from(e)))
              .toList();
        });
      }

      if (responses[1].statusCode == 200) {
        final bodyTotales = jsonDecode(responses[1].body) as Map<String, dynamic>;
        final data = Map<String, dynamic>.from(bodyTotales['data'] ?? {});

        double dem = double.tryParse(
                '${data['demeritos'] ?? data['Demeritos'] ?? 0}'.replaceAll(',', '.')) ??
            0;
        double mer = double.tryParse(
                '${data['meritos'] ?? data['Meritos'] ?? 0}'.replaceAll(',', '.')) ??
            0;

        final sumaTotales = dem.abs() + mer.abs();
        double nota = 20.0 - sumaTotales;
        if (data['nota_final'] != null) {
          nota = double.tryParse('${data['nota_final']}'.replaceAll(',', '.')) ?? nota;
        }
        if (nota < 0) nota = 0;
        if (nota > 20) nota = 20;

        setState(() {
          _totalDemeritos = dem.abs();
          _totalMeritos = mer.abs();
          _notaFinal = nota;
        });
      }
    } catch (e) {
      _msg('Error al consultar comportamiento: $e', error: true);
    } finally {
      if (mounted) setState(() => _cargandoDatos = false);
    }
  }

  void _mostrarDetalleDialog(ComportamientoItem item) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(
              item.esDemerito ? Icons.warning_amber_rounded : Icons.star_rounded,
              color: item.esDemerito ? Colors.red.shade700 : Colors.green.shade700,
            ),
            const SizedBox(width: 8),
            const Expanded(child: Text('Detalle de Comportamiento')),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Comportamiento:',
                style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1B365D)),
              ),
              const SizedBox(height: 4),
              Text(item.comportamiento.isNotEmpty ? item.comportamiento : 'Sin registro'),
              const SizedBox(height: 14),
              const Text(
                'Observación:',
                style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1B365D)),
              ),
              const SizedBox(height: 4),
              Text(item.observacion.isNotEmpty ? item.observacion : 'Sin observación'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  void _msg(String texto, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(texto),
        backgroundColor: error ? Colors.red.shade700 : Colors.green.shade700,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F9),
      appBar: AppBar(
        title: const Text('Consulta de Comportamiento'),
        backgroundColor: const Color(0xFFEF6C00),
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _buscarCtrl,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (_) => _buscarAlumnos(),
                        decoration: InputDecoration(
                          labelText: 'Buscar estudiante por apellidos',
                          prefixIcon: const Icon(Icons.search),
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 54,
                      child: ElevatedButton(
                        onPressed: _buscandoAlumnos ? null : _buscarAlumnos,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF1B365D),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: _buscandoAlumnos
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : const Text('Buscar'),
                      ),
                    ),
                  ],
                ),
                if (_alumnos.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Card(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 180),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: _alumnos.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final a = _alumnos[index];
                          final sel = _alumnoSeleccionado?.idAlumno == a.idAlumno;
                          return ListTile(
                            selected: sel,
                            title: Text(a.nombre,
                                style: const TextStyle(fontWeight: FontWeight.w600)),
                            subtitle: Text(
                                'Código: ${a.codigo}  •  Grado: ${a.grado}  •  Bim: ${a.bimMostrar}'),
                            trailing: sel
                                ? const Icon(Icons.check_circle, color: Color(0xFFEF6C00))
                                : null,
                            onTap: () => _seleccionarAlumno(a),
                          );
                        },
                      ),
                    ),
                  ),
                ],
                if (_alumnoSeleccionado != null) ...[
                  const SizedBox(height: 10),
                  Card(
                    color: const Color(0xFFE3F2FD),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    child: ListTile(
                      leading: const Icon(Icons.person, color: Color(0xFF1565C0)),
                      title: Text(
                        _alumnoSeleccionado!.nombre,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        'Código: ${_alumnoSeleccionado!.codigo}  |  Grado: ${_alumnoSeleccionado!.grado}  |  Bim: ${_alumnoSeleccionado!.bimMostrar}',
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                _cargandoPeriodos
                    ? const LinearProgressIndicator()
                    : DropdownButtonFormField<String>(
                        value: _bimestreSeleccionado,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: 'Periodo / Bimestre ($_anioActual)',
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        items: _periodos
                            .map(
                              (p) => DropdownMenuItem<String>(
                                value: p.bimestre,
                                child: Text(p.descripcion),
                              ),
                            )
                            .toList(),
                        onChanged: (val) {
                          final int? bimestreEntero = val != null ? int.tryParse(val) : null;
                          setState(() => _bimestreSeleccionado = val);
                          if (_alumnoSeleccionado != null && bimestreEntero != null) {
                            _consultarComportamiento();
                          }
                        },
                      ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _cargandoDatos
                ? const Center(child: CircularProgressIndicator())
                : _registros.isEmpty
                    ? Center(
                        child: Text(
                          _alumnoSeleccionado == null
                              ? 'Busque y seleccione un estudiante'
                              : 'Sin registros en este bimestre',
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(12),
                        itemCount: _registros.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final item = _registros[index];
                          final esDem = item.esDemerito;
                          return Card(
                            elevation: 1.5,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor:
                                    esDem ? Colors.red.shade100 : Colors.green.shade100,
                                child: Text(
                                  _formatearPuntos(item.puntos),
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color:
                                        esDem ? Colors.red.shade800 : Colors.green.shade800,
                                  ),
                                ),
                              ),
                              title: Text(
                                '${item.tipo}  •  Nivel: ${item.nivel}',
                                style: const TextStyle(fontWeight: FontWeight.w600),
                              ),
                              subtitle: Text('Fecha: ${item.fecha}'),
                              trailing: IconButton(
                                icon: const Icon(Icons.visibility_outlined,
                                    color: Color(0xFF1B365D)),
                                tooltip: 'Ver Comportamiento y Observación',
                                onPressed: () => _mostrarDetalleDialog(item),
                              ),
                            ),
                          );
                        },
                      ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: Colors.grey.shade300)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 6,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildResumen('Deméritos (0)', _formatearPuntos(_totalDemeritos),
                      Colors.red.shade700),
                  _buildResumen('Méritos (1)', _formatearPuntos(_totalMeritos),
                      Colors.green.shade700),
                  _buildResumen('Nota Final', _formatearPuntos(_notaFinal),
                      const Color(0xFF1B365D),
                      destacado: true),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResumen(String titulo, String valor, Color color,
      {bool destacado = false}) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          titulo,
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey.shade700,
            fontWeight: destacado ? FontWeight.bold : FontWeight.normal,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          valor,
          style: TextStyle(
            fontSize: destacado ? 22 : 18,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }
}
