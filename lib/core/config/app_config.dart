/// AppConfig
/// ---------
/// Centraliza la configuración del entorno para evitar duplicar URLs,
/// claves o banderas entre servicios y widgets. Mantener aquí el valor
/// base permite pasar a un backend real sin tocar cada servicio por separado.
class AppConfig {
  AppConfig._();

  static const String appName = 'Royal Airlines';

  /// URL base del backend Java (Spring Boot). La app SIEMPRE consume la
  /// API real: no existe modo mock. Por defecto el backend corre en el
  /// mismo computador, en el puerto estándar 8080.
  ///
  /// `localhost` funciona al correr Flutter en Windows/Linux/macOS o en
  /// web (Chrome/Edge), en la misma máquina que Spring Boot. Si algún
  /// día se necesita otro destino, se puede sobreescribir sin tocar
  /// código:
  ///
  /// ```powershell
  /// flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080
  /// ```
  ///
  /// (`10.0.2.2` es la IP que usa el emulador Android para llegar al
  /// computador que lo contiene; en un teléfono físico se usa la IP
  /// local del computador, por ejemplo `http://192.168.1.20:8080`.)
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:8080',
  );

  /// Versión de la API.
  static const String apiVersion = 'v1';

  /// Client ID de tipo "Web" de Google Cloud Console, usado como
  /// `serverClientId` de Google Sign-In para que el `idToken` emitido
  /// tenga como audiencia al backend (es lo que Spring Boot verifica).
  ///
  /// Se inyecta en tiempo de compilación para no dejar credenciales en
  /// el código:
  ///
  /// ```powershell
  /// flutter build apk --dart-define=GOOGLE_WEB_CLIENT_ID=xxxx.apps.googleusercontent.com
  /// ```
  ///
  /// Si está vacío, Google Sign-In busca el recurso `default_web_client_id`
  /// (aparece automáticamente al agregar `google-services.json`).
  static const String googleWebClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
  );

  /// Services ID de Apple (tipo "web") + URI de retorno registrados en
  /// el portal de Apple Developer. Son OBLIGATORIOS en Android: el flujo
  /// de Apple corre en Chrome Custom Tab y Apple redirige de vuelta a
  /// la app con ese `redirectUri`.
  ///
  /// ```powershell
  /// flutter build apk `
  ///   --dart-define=APPLE_SERVICES_ID=com.ejemplo.royalairlines `
  ///   --dart-define=APPLE_REDIRECT_URI=https://tu-backend.com/auth/apple/redirect
  /// ```
  ///
  /// Sin estos valores el botón de Apple muestra un mensaje claro en
  /// vez de fallar con un error críptico del plugin.
  static const String appleServicesId = String.fromEnvironment(
    'APPLE_SERVICES_ID',
  );
  static const String appleRedirectUri = String.fromEnvironment(
    'APPLE_REDIRECT_URI',
  );

  /// Base URL completa para las llamadas HTTP. Se deja como una sola
  /// fuente de verdad para que backend y frontend compartan el mismo
  /// contrato de rutas.
  static String get baseUrl => '$apiBaseUrl/$apiVersion';
}
