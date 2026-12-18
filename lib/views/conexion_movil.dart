// Vista: cómo conectar la app Android del alumno con esta PC.
import 'package:flutter/material.dart';

import '../services/servidor_movil.dart';

Future<void> mostrarConexionMovil(BuildContext context) => showDialog<void>(
  context: context,
  builder: (_) => const _DialogoConexionMovil(),
);

class _DialogoConexionMovil extends StatelessWidget {
  const _DialogoConexionMovil();

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final servidor = ServidorMovil.actual;
    return AlertDialog(
      icon: Icon(Icons.phone_android, color: esquema.primary, size: 32),
      title: const Text('App del alumno'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: servidor == null || !servidor.activo
            ? Text(
                servidor?.error.value ??
                    'El servicio para celulares no está activo en esta PC.',
                style: TextStyle(color: esquema.error),
              )
            : FutureBuilder<List<String>>(
                future: ServidorMovil.direcciones(),
                builder: (context, datos) {
                  if (!datos.hasData) {
                    return const SizedBox(
                      height: 80,
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  final ips = datos.data!;
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'En el celular, abre AsisteU Alumno y escribe esta '
                        'dirección:',
                      ),
                      const SizedBox(height: 14),
                      if (ips.isEmpty)
                        Text(
                          'Esta PC no está conectada a ninguna red. '
                          'Conéctala al Wi-Fi o comparte internet desde el '
                          'celular.',
                          style: TextStyle(color: esquema.error),
                        )
                      else
                        for (final (i, ip) in ips.indexed)
                          Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: i == 0
                                  ? esquema.primaryContainer
                                  : esquema.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: SelectableText(
                              ip,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: i == 0 ? 28 : 18,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1,
                                color: esquema.onPrimaryContainer,
                              ),
                            ),
                          ),
                      if (ips.length > 1)
                        Text(
                          'Si la primera no funciona, prueba las otras.',
                          style: TextStyle(
                            color: esquema.onSurfaceVariant,
                            fontSize: 12.5,
                          ),
                        ),
                      const SizedBox(height: 14),
                      Text(
                        '• El celular y esta PC deben estar en la misma red '
                        'Wi-Fi.\n'
                        '• El alumno ingresa con su código y su contraseña '
                        '(si no la cambiaron, es su DNI).\n'
                        '• Si Windows pregunta por el firewall, permite el '
                        'acceso en redes privadas.',
                        style: TextStyle(
                          color: esquema.onSurfaceVariant,
                          fontSize: 13,
                          height: 1.5,
                        ),
                      ),
                    ],
                  );
                },
              ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Listo'),
        ),
      ],
    );
  }
}
