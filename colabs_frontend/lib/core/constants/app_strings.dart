class AppStrings {
  AppStrings._();

  // Welcome
  static const String slide1Title       = 'Encuentra al experto que necesitas';
  static const String slide1Description = 'Carpinteros, electricistas, gasfiteros y más, cerca de ti';

  static const String slide2Title       = 'Servicios reales, personas reales';
  static const String slide2Description = 'Revisa perfiles, trabajos anteriores y valoraciones antes de contratar';

  static const String slide3Title       = 'Rápido, simple y seguro';
  static const String slide3Description = 'Solicita, coordina y confirma tu servicio en minutos';

  static const String welcomeRegister   = 'Registrarse';
  static const String welcomeLogin      = 'Iniciar sesión';

  // Auth
  static const String loginTitle        = 'Iniciar sesión';
  static const String loginSubtitle     = 'Conecta con personas cerca de ti';
  static const String registerTitle     = 'Crear cuenta';
  static const String registerSubtitle  = 'Conectando servicios locales';

  static const String email             = 'Email';
  static const String password          = 'Contraseña';
  static const String confirmPassword   = 'Confirmar contraseña';
  static const String name              = 'Nombre';
  static const String lastName          = 'Apellido';
  static const String phoneNumber       = 'Teléfono';

  static const String forgotPassword    = '¿Olvidaste tu contraseña?';
  static const String loginButton       = 'Iniciar sesión';
  static const String registerButton    = 'Registrarse';
  static const String alreadyHaveAccount = 'Ya tengo una cuenta';
  static const String createAccount     = 'Crear una cuenta';
  static const String continueWith      = 'Continuar con';

  // Home Banner
  static const String becomeColabBanner = '¿Deseas convertirte en colaborador?';
  static const String whatToPostToday   = '¿Qué publicaremos hoy?';
  static const String upcoming          = 'Próximamente';

  // Statistics
  static const String statisticsTitle      = 'Estadísticas';
  static const String servicesOffered      = 'Servicios Ofrecidos';
  static const String servicesAxis         = 'Servicios';
  static const String periodDays           = 'Días';
  static const String periodMonths         = 'Mes';
  static const String periodYears          = 'Año';
  static const String axisDays             = 'Días';
  static const String axisMonths           = 'Meses';
  static const String axisYears            = 'Años';
  static const String monthlyGoalQuestion  = '¿Deseas proponerte una meta del mes?';
  static const String monthlyGoalTitle     = 'Meta del Mes';
  static const String markGoal             = 'Marcar Meta';
  static const String editGoal             = 'Editar meta';
  static const String enterGoal            = 'Ingresar meta';
  static const String goalFieldLabel       = 'Meta de servicios';
  static const String save                 = 'Guardar';
  static const String retry                = 'Reintentar';
  static const String servicesRateTitle    = 'Tasa de\nservicios';
  static const String requestedLegend      = 'Solicitados';
  static const String offeredLegend        = 'Ofrecidos';
  static const String noServicesYet        = 'Aún no tienes servicios';
  static const String ratingTitle          = 'Promedio de\nCalificación';
  static const String totalServicesTitle   = 'Servicios Totales\nBrindados';
  static const String servicesLabel        = 'Servicios';
  static const String loadingStatistics    = 'Cargando estadísticas...';
  static const String loadStatisticsError  = 'No se pudieron cargar las estadísticas';
  static const String changePeriodError    = 'No se pudo cambiar el período';
  static const String saveGoalError        = 'No se pudo guardar la meta';
  static const String goalSummaryLabel     = 'Meta';
  static const String goalSummarySeparator = '·';
  static const String goalProgressLabel    = 'Llevas';

  // Historial de servicios
  static const String serviceHistoryTitle           = 'Historial de servicios';
  static const String serviceHistoryEmpty           = 'Aún no tienes servicios en tu historial';
  static const String serviceHistoryLoadError       = 'No se pudieron cargar los servicios';
  static const String serviceHistoryCurrency        = 'S/';
  static const String serviceHistoryYouCancelled    = 'Tu cancelaste';
  static const String serviceHistoryColabCancelled  = 'Colaborador canceló';
  static const String serviceHistoryDemandCancelled = 'Demandante canceló';
  static const String serviceHistoryCancelled       = 'Servicio cancelado';

  // Navegación
  static const String navHome               = 'Inicio';
  static const String navColabs             = 'Colaboradores';
  static const String navRequestService     = 'Solicitar servicio';
  static const String navRequests           = 'Mis solicitudes';
  static const String navFavorites          = 'Favoritos';
  static const String navSpecialtyRequests  = 'Solicitudes por especialidad';

  static String goalProgressSummary(int offered, int amount) =>
      'Acumulas $offered/$amount servicios';
}