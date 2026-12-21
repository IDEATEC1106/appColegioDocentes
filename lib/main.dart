import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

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
// MODELOS - AGENDA VIRTUAL
// ============================================================================
class AlumnoAgenda {
  final int idAlumno;
  final int idMatricula;
  final String codigo;
  final String nombre;
  final String grado;
  final String bim;
  final String bime;  // Texto descriptivo para mostrar en UI (ej. "4to Bimestre")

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
      nombre: (json['Nombre'] ?? json['nombre'] ?? '').toString().trim(),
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
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Abriendo Consulta de Comportamiento...')),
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
// 3. PANTALLA DE AGENDA VIRTUAL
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
    _buscarCtrl.dispose();
    _observaCtrl.dispose();
    super.dispose();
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
        _msg('Registro guardado correctamente');
        setState(() {
          _alumnoSeleccionado = null;
          _alumnos = [];
          _buscarCtrl.clear();
          _tipoSeleccionado = null;
          _nivelSeleccionado = null;
          _detalleSeleccionado = null;
          _detalles = [];
          _observaCtrl.clear();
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
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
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
                      subtitle: Text('Código: ${a.codigo}  •  Grado: ${a.grado}  •  Bim: ${a.bimMostrar}'),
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
