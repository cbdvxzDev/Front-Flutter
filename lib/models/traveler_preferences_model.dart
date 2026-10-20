import 'package:royal_airlines/models/travel_class.dart';

/// TravelInterest
/// --------------
/// Tipos de viaje que al usuario le interesan (playa, cultura,
/// naturaleza...). Es el principal insumo del futuro motor de
/// recomendaciones (Etapa C) para casar intereses con categorías de
/// destinos.
///
/// NOTA DE NOMBRE: se llama [TravelInterest] y NO `TripType` porque ya
/// existe un enum `TripType` (Ida y vuelta / Solo ida) en
/// `features/home/controller/home_controller.dart`; reutilizar ese
/// nombre generaría confusión entre dos conceptos distintos.
enum TravelInterest {
  aventura('Aventura'),
  cultura('Cultura'),
  playa('Playa'),
  naturaleza('Naturaleza'),
  gastronomia('Gastronomía'),
  descanso('Descanso'),
  ciudad('Ciudad'),
  nieve('Nieve y auroras');

  const TravelInterest(this.label);

  /// Texto en español para mostrar en la UI.
  final String label;

  static TravelInterest? tryParse(String? value) {
    for (final interest in values) {
      if (interest.name == value) return interest;
    }
    return null;
  }
}

/// TravelStyle
/// -----------
/// Estilo general de viaje del usuario (refinamiento opcional del
/// perfil). No es obligatorio para recibir recomendaciones.
enum TravelStyle {
  economico('Económico'),
  equilibrado('Equilibrado'),
  comodo('Cómodo'),
  premium('Premium');

  const TravelStyle(this.label);

  final String label;

  static TravelStyle? tryParse(String? value) {
    for (final style in values) {
      if (style.name == value) return style;
    }
    return null;
  }
}

/// TravelerPreferencesModel
/// ------------------------
/// Preferencias de viaje DECLARADAS por el usuario (inputs que él
/// mismo ingresa). Es un modelo independiente, a propósito:
///
/// - NO es [UserModel] (cuenta/seguridad: nombre, correo, contraseña).
/// - NO es [TravelerProfileModel] (resultado analítico que se
///   recalcula solo a partir del historial de reservas; no se persiste
///   y se borra lógicamente sin reservas).
///
/// Este modelo sí se persiste por usuario (ver
/// `TravelerPreferencesStorage`, clave `traveler_prefs_<userId>`) y
/// sobrevive a cerrar sesión, igual que el historial de reservas.
///
/// Distingue dos estados:
/// - DATOS INVÁLidos: violan una regla (presupuesto invertido, meses
///   fuera de rango, sin intereses) → bloquean el guardado.
/// - DATOS INCOMPLETOS: faltan campos opcionales/recomendados (meses,
///   estilo, clase) → se permiten guardar y se muestran como
///   sugerencias, nunca como errores.
class TravelerPreferencesModel {
  /// Tipos de viaje de interés. Obligatorio: al menos uno para poder
  /// guardar.
  final List<TravelInterest> interests;

  /// Presupuesto mínimo estimado por viaje, en COP. Debe ser >= 0.
  final double budgetMin;

  /// Presupuesto máximo estimado por viaje, en COP. Debe ser >= 0 y
  /// >= [budgetMax]... es decir, `budgetMax >= budgetMin`.
  final double budgetMax;

  /// Meses del año (1-12) en los que el usuario puede viajar.
  /// Recomendado, no obligatorio.
  final List<int> preferredMonths;

  /// Estilo de viaje general. Totalmente opcional.
  final TravelStyle? style;

  /// Clase de vuelo preferida. Totalmente opcional. Reutiliza el enum
  /// existente [TravelClass] (no se duplica).
  final TravelClass? preferredClass;

  const TravelerPreferencesModel({
    this.interests = const [],
    this.budgetMin = 0,
    this.budgetMax = 0,
    this.preferredMonths = const [],
    this.style,
    this.preferredClass,
  });

  factory TravelerPreferencesModel.empty() => const TravelerPreferencesModel();

  /// Preferencias "sin datos": ningún campo aporta información.
  bool get hasPreferences =>
      interests.isNotEmpty ||
      budgetMax > 0 ||
      preferredMonths.isNotEmpty ||
      style != null ||
      preferredClass != null;

  /// Porcentaje de completitud (0-100) medido SOLO sobre los tres
  /// campos que alimentan las recomendaciones:
  ///
  /// 1. Intereses (obligatorio para guardar).
  /// 2. Presupuesto (obligatorio para guardar).
  /// 3. Meses de disponibilidad (recomendado).
  ///
  /// Cada uno aporta un tercio. El estilo y la clase preferida son
  /// refinamientos OPCIONALES y NO cuentan en el porcentaje: marcarlos
  /// como obligatorios sin justificación penalizaría al usuario que ya
  /// aportó lo necesario para recibir recomendaciones útiles.
  int get completionPercentage {
    var filled = 0;
    if (interests.isNotEmpty) filled++;
    if (budgetMax > 0 && budgetMin >= 0) filled++;
    if (preferredMonths.isNotEmpty) filled++;
    return ((filled / 3) * 100).round();
  }

  /// Mensaje de error si los datos son INVÁLIDOS; `null` si son
  /// válidos (aunque estén incompletos). Un modelo con datos
  /// válidos-incompletos NO debe llegar aquí: usar
  /// [hasMissingRecommendedInfo] para eso.
  String? get validationError {
    if (interests.isEmpty) {
      return 'Selecciona al menos un tipo de viaje.';
    }
    if (budgetMin < 0) {
      return 'El presupuesto mínimo no puede ser negativo.';
    }
    if (budgetMax <= 0) {
      return 'Indica tu presupuesto máximo por viaje.';
    }
    if (budgetMax < budgetMin) {
      return 'El presupuesto máximo debe ser mayor o igual al mínimo.';
    }
    for (final month in preferredMonths) {
      if (month < 1 || month > 12) {
        return 'Los meses deben estar entre 1 y 12.';
      }
    }
    return null;
  }

  /// Datos válidos pero con huecos recomendados (meses, estilo o clase
  /// sin definir). La UI los muestra como SUGERENCIA, no como error.
  List<String> get missingRecommendedInfo {
    final missing = <String>[];
    if (preferredMonths.isEmpty) {
      missing.add('Indica en qué meses puedes viajar.');
    }
    if (style == null) {
      missing.add('Elige tu estilo de viaje (opcional).');
    }
    if (preferredClass == null) {
      missing.add('Elige tu clase preferida (opcional).');
    }
    return missing;
  }

  TravelerPreferencesModel copyWith({
    List<TravelInterest>? interests,
    double? budgetMin,
    double? budgetMax,
    List<int>? preferredMonths,
    TravelStyle? style,
    TravelClass? preferredClass,
    bool clearStyle = false,
    bool clearPreferredClass = false,
  }) {
    return TravelerPreferencesModel(
      interests: interests ?? this.interests,
      budgetMin: budgetMin ?? this.budgetMin,
      budgetMax: budgetMax ?? this.budgetMax,
      preferredMonths: preferredMonths ?? this.preferredMonths,
      style: clearStyle ? null : (style ?? this.style),
      preferredClass:
          clearPreferredClass ? null : (preferredClass ?? this.preferredClass),
    );
  }

  /// Deserializa de forma TOLERANTE: un JSON corrupto o con campos
  /// faltantes/desconocidos nunca lanza; devuelve los campos válidos
  /// que sí se puedan leer y descarta el resto. Así una clave
  /// `traveler_prefs_<userId>` dañada no rompe la app.
  factory TravelerPreferencesModel.fromJson(Map<String, dynamic> json) {
    final rawInterests = json['interests'];
    final interests = <TravelInterest>[];
    if (rawInterests is List) {
      for (final item in rawInterests) {
        final parsed = TravelInterest.tryParse(item?.toString());
        if (parsed != null && !interests.contains(parsed)) {
          interests.add(parsed);
        }
      }
    }

    final rawMonths = json['preferredMonths'];
    final months = <int>[];
    if (rawMonths is List) {
      for (final item in rawMonths) {
        final month = item is int ? item : int.tryParse(item?.toString() ?? '');
        // Se descartan meses fuera de rango en vez de fallar.
        if (month != null &&
            month >= 1 &&
            month <= 12 &&
            !months.contains(month)) {
          months.add(month);
        }
      }
    }

    final rawClassKey = json['preferredClass']?.toString();
    TravelClass? preferredClass;
    for (final travelClass in TravelClass.values) {
      if (travelClass.storageKey == rawClassKey) {
        preferredClass = travelClass;
        break;
      }
    }

    return TravelerPreferencesModel(
      interests: interests,
      budgetMin: _readDouble(json['budgetMin']),
      budgetMax: _readDouble(json['budgetMax']),
      preferredMonths: months,
      style: TravelStyle.tryParse(json['style']?.toString()),
      preferredClass: preferredClass,
    );
  }

  /// Lectura tolerante de números: acepta `num`, strings numéricos y
  /// cualquier otra cosa devolviendo 0 en vez de lanzar un cast.
  static double _readDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  Map<String, dynamic> toJson() => {
        'interests': interests.map((interest) => interest.name).toList(),
        'budgetMin': budgetMin,
        'budgetMax': budgetMax,
        'preferredMonths': preferredMonths,
        'style': style?.name,
        'preferredClass': preferredClass?.storageKey,
      };
}
