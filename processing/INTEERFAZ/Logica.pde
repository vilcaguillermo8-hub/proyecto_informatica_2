/**
 * Logica.pde
 * Aca se actualizan los datos, vengan del Arduino o de la simulacion
 * No dibuja, solo decide cuando avisar de un cambio
 */

/**
 * Actualiza todas las variables en un paso de tiempo
 * Lo llamo desde draw(), pero solo hace algo cada CUADROS_POR_LECTURA cuadros
 * Si hay datos serie recientes los uso, si no genero lecturas simuladas
 * Al final le paso el estado general al grafico de Euler
 */
void logicaActualizarSimulacion(EstadoSistema estado,
                                ListaEnlazadaEventos bitacora,
                                GraficoEstadoEuler grafico) {
  // Si me pasan datos nulos, salgo para no cortar el dibujo a mitad
  if (estado == null || bitacora == null || grafico == null) {
    println("ERROR: estado o bitacora nulos");
    return;
  }

  // El resto de los cuadros solo dibuja, no genera lecturas nuevas
  if (frameCount % CUADROS_POR_LECTURA != 0) {
    return;
  }

  // Si llegan tramas del Arduino uso esos valores, si no sigo simulando
  boolean modoReal = serieHayDatosRecientes();
  serieAvisarCambioDeModo(modoReal);

  if (modoReal) {
    serieAplicarMedicion(estado);
  }

  for (int i = 0; i < estado.variables.length; i++) {
    VariableMonitorizada variable = estado.variables[i];
    if (!modoReal) {
      variable.simularLectura();
    }

    // Comparo el nivel nuevo contra el anterior
    // Solo escribo en la bitacora cuando hay un cambio, no en cada lectura
    int nivelActual = variable.obtenerNivel();
    if (nivelActual != estado.nivelAnterior[i]) {
      registrarCambioDeNivel(variable, nivelActual, bitacora);
      estado.nivelAnterior[i] = nivelActual;
    }
  }

  estado.nivelGeneral = logicaCalcularNivelGeneral(estado);

  // Con el nivel general ya listo doy un paso de Euler y guardo la muestra
  grafico.actualizar(estado.nivelGeneral);
}

/**
 * El estado general se calcula con las cuatro variables, con esta prioridad:
 *   1. Si alguna esta en CRITICO, el general es CRITICO
 *   2. Si no hay criticas pero alguna esta en BAJO, el general es BAJO
 *   3. Si todas estan en NORMAL, el general es NORMAL
 * No alcanza con quedarse con el valor numerico mas grande: BAJO vale 0 y
 * NORMAL vale 1, asi que BAJO nunca "ganaria" y el grafico no lo mostraria
 */
int logicaCalcularNivelGeneral(EstadoSistema estado) {
  boolean hayBajo = false;

  for (int i = 0; i < estado.variables.length; i++) {
    int nivelVariable = estado.variables[i].obtenerNivel();

    if (nivelVariable == NIVEL_CRITICO) {
      return NIVEL_CRITICO;
    }
    if (nivelVariable == NIVEL_BAJO) {
      hayBajo = true;
    }
  }

  return hayBajo ? NIVEL_BAJO : NIVEL_NORMAL;
}

/**
 * Arma el mensaje cuando una variable cambia de nivel
 * Incluye el nombre, el nivel nuevo y el valor con su unidad
 */
void registrarCambioDeNivel(VariableMonitorizada variable, int nivelNuevo,
                            ListaEnlazadaEventos bitacora) {
  String mensaje = variable.nombre + " -> " + textoNivel(nivelNuevo)
                 + " (" + variable.formatearValor() + " " + variable.unidad + ")";
  bitacora.agregar(new RegistroEvento(nivelNuevo, mensaje));
}

/**
 * Guarda un evento en la bitacora y lo muestra en la consola
 * Lo uso tanto para cambios de nivel como para acciones del operador
 */
void registrarEvento(int nivel, String texto) {
  println("[" + textoNivel(nivel) + "] " + texto);
  if (bitacoraEventos != null) {
    bitacoraEventos.agregar(new RegistroEvento(nivel, texto));
  }
}

/**
 * Traduce los numeros de nivel a texto para poder mostrarlos
 */
String textoNivel(int nivel) {
  if (nivel == NIVEL_CRITICO) {
    return "CRITICO";
  }
  if (nivel == NIVEL_BAJO) {
    return "BAJO";
  }
  return "NORMAL";
}
