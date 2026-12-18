// Utilidades de fecha y hora compartidas por modelos, controladores y vistas.

/// Ordena códigos de semestre como "2026-I" < "2026-II" < "2027-I".
int compararPeriodos(String a, String b) {
  int valor(String codigo) {
    final partes = codigo.split('-');
    final anio = int.tryParse(partes.first) ?? 0;
    final sufijo = partes.length > 1 ? partes[1].toUpperCase() : '';
    final orden = switch (sufijo) {
      '0' => 0,
      'I' => 1,
      'II' => 2,
      'III' => 3,
      _ => 4,
    };
    return anio * 10 + orden;
  }

  final r = valor(a).compareTo(valor(b));
  return r != 0 ? r : a.compareTo(b);
}

int claveFecha(DateTime fecha) =>
    fecha.year * 10000 + fecha.month * 100 + fecha.day;

int minutosDeHora(String hora) {
  final partes = hora.split(':');
  return int.parse(partes[0]) * 60 + int.parse(partes[1]);
}

String horaDeMinutos(int minutos) {
  final h = (minutos ~/ 60).toString().padLeft(2, '0');
  final m = (minutos % 60).toString().padLeft(2, '0');
  return '$h:$m';
}

String hhmm(DateTime fecha) =>
    '${fecha.hour.toString().padLeft(2, '0')}:${fecha.minute.toString().padLeft(2, '0')}';

/// Fecha del día [fecha] a la hora "HH:mm" indicada.
DateTime fechaConHora(DateTime fecha, String hora) {
  final minutos = minutosDeHora(hora);
  return DateTime(
    fecha.year,
    fecha.month,
    fecha.day,
    minutos ~/ 60,
    minutos % 60,
  );
}
