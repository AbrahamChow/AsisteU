import 'package:flutter/material.dart';

import '../controllers/controladores.dart';
import 'shell.dart';
import 'widgets.dart';

/// Login minimalista y plano: barra superior con el logo, formulario centrado
/// sin tarjeta ni sombra y un pie con la ayuda de soporte.
class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    this.seccionInicial,
    this.textoVolver = 'Volver al kiosco',
  });

  /// Sección del menú que se abre al ingresar (por ejemplo "Reportes").
  final String? seccionInicial;

  /// Texto del enlace para regresar a la pantalla anterior.
  final String textoVolver;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _identificador = TextEditingController();
  final TextEditingController _password = TextEditingController();
  final FocusNode _focoPassword = FocusNode();
  String? _error;
  bool _verPassword = false;

  @override
  void dispose() {
    _identificador.dispose();
    _password.dispose();
    _focoPassword.dispose();
    super.dispose();
  }

  void _ingresar() {
    final ctrl = Controladores.of(context);
    AppShell.seccionPendiente = widget.seccionInicial;
    final exito = ctrl.auth.login(_identificador.text, _password.text);
    if (exito) {
      // Cierra el login y lo que hubiera debajo (menú o kiosco): al iniciar
      // sesión la pantalla principal pasa a ser el panel.
      Navigator.of(context).popUntil((ruta) => ruta.isFirst);
      return;
    }
    AppShell.seccionPendiente = null;
    setState(
      () => _error = 'El DNI, correo o código y la contraseña no coinciden.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final puedeVolver = Navigator.of(context).canPop();
    final amplio = MediaQuery.sizeOf(context).width >= 700;
    final linea = BorderSide(color: esquema.outlineVariant);
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            Container(
              height: 64,
              padding: EdgeInsets.symmetric(horizontal: amplio ? 40 : 20),
              decoration: BoxDecoration(border: Border(bottom: linea)),
              child: Row(
                children: [
                  Image.asset(
                    'assets/logo/asisteu_logo.png',
                    height: amplio ? 30 : 26,
                    filterQuality: FilterQuality.high,
                  ),
                  const Spacer(),
                  if (puedeVolver)
                    TextButton.icon(
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.arrow_back, size: 18),
                      label: Text(widget.textoVolver),
                      style: TextButton.styleFrom(
                        foregroundColor: esquema.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: amplio ? 24 : 22,
                    vertical: 32,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 400),
                    child: _formulario(context),
                  ),
                ),
              ),
            ),
            Container(
              height: 52,
              alignment: Alignment.center,
              decoration: BoxDecoration(border: Border(top: linea)),
              child: Text(
                '¿Problemas para ingresar? Contacta a soporte.',
                style: TextStyle(color: esquema.onSurfaceVariant, fontSize: 13),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _formulario(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Bienvenido',
          style: TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.6,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Ingresa con tu cuenta institucional para continuar.',
          style: TextStyle(color: esquema.onSurfaceVariant, fontSize: 14),
        ),
        const SizedBox(height: 20),
        Divider(color: esquema.outlineVariant),
        const SizedBox(height: 20),
        const _Etiqueta('DNI, correo o código'),
        TextField(
          controller: _identificador,
          autofocus: true,
          textInputAction: TextInputAction.next,
          onSubmitted: (_) => _focoPassword.requestFocus(),
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
          decoration: const InputDecoration(
            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          ),
        ),
        const SizedBox(height: 18),
        const _Etiqueta('Contraseña'),
        TextField(
          controller: _password,
          focusNode: _focoPassword,
          obscureText: !_verPassword,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _ingresar(),
          decoration: InputDecoration(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 14,
            ),
            suffixIcon: IconButton(
              tooltip: _verPassword ? 'Ocultar' : 'Mostrar',
              icon: Icon(
                _verPassword
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                size: 20,
              ),
              onPressed: () => setState(() => _verPassword = !_verPassword),
            ),
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 16),
          BannerNota(
            icono: Icons.error_outline,
            texto: _error!,
            color: esquema.error,
          ),
        ],
        const SizedBox(height: 24),
        FilledButton(
          onPressed: _ingresar,
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(6),
            ),
            textStyle: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          child: const Text('Ingresar'),
        ),
      ],
    );
  }
}

class _Etiqueta extends StatelessWidget {
  const _Etiqueta(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        texto,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
