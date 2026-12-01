/**
 * ControlPlanta.pde
 * Aca esta la maquina de estados de Processing y los controles que mandan
 * ordenes al Arduino (comunicacion bidireccional)
 *
 * Maquina de estados del enlace con la planta
 *   SIN_ENLACE   no llegan tramas (placa desconectada o sin datos)
 *   AUTOMATICO   llegan tramas y la planta se controla sola
 *   PARO         el Arduino informa PAR:1, la planta esta en parada de emergencia
 *
 * Transiciones (se evaluan en actualizar(), una vez por cuadro)
 *   cualquiera   -> SIN_ENLACE   si no hay datos recientes
 *   SIN_ENLACE   -> AUTOMATICO   si llegan datos con PAR:0
 *   AUTOMATICO   -> PARO         cuando el Arduino confirma el paro (PAR:1)
 *   PARO         -> AUTOMATICO   cuando el Arduino confirma el rearme (PAR:0)
 * El estado sigue a lo que informa el Arduino, no a lo que pidio el operador:
 * asi nunca mostramos algo que la planta no esta haciendo
 *
 * Cada orden se manda como una linea de texto y el Arduino contesta con
 *   ACK:<orden>  se aplico        ERR:<orden>  no se pudo aplicar
 */

final int CP_SIN_ENLACE = 0;
final int CP_AUTOMATICO = 1;
final int CP_PARO = 2;

class ControlPlanta {
  int estado = CP_SIN_ENLACE;

  // Ultima orden enviada que todavia no tiene respuesta
  String ordenPendiente = "";
  long enviadaMs = 0L;

  // Respuesta ACK/ERR recien llegada. serialEvent corre en otro hilo y no debe
  // tocar la bitacora, asi que solo la deja aca y actualizar() la registra
  volatile String respuestaNueva = "";
  volatile boolean respuestaEsError = false;

  // Ultimo resultado, se muestra en el pie
  String ultimoResultado = "Sin ordenes enviadas";

  // Modo de escritura del mensaje para la OLED (tecla M)
  boolean escribiendo = false;
  String borrador = "";

  /**
   * Evalua las transiciones y vigila que el Arduino conteste a tiempo
   */
  void actualizar() {
    // Primero registro la respuesta que haya llegado desde el hilo serie
    if (respuestaNueva.length() > 0) {
      String nombre = respuestaNueva;
      respuestaNueva = "";
      if (respuestaEsError) {
        ultimoResultado = "El Arduino rechazo " + nombre;
        registrarEvento(NIVEL_BAJO, ultimoResultado);
      } else {
        ultimoResultado = "El Arduino aplico " + nombre;
        registrarEvento(NIVEL_NORMAL, ultimoResultado);
      }
    }

    int nuevo = CP_AUTOMATICO;
    if (!serieHayDatosRecientes()) {
      nuevo = CP_SIN_ENLACE;
    } else if (paroSerie == 1) {
      nuevo = CP_PARO;
    }

    if (nuevo != estado) {
      estado = nuevo;
      registrarEvento(estado == CP_PARO ? NIVEL_CRITICO : NIVEL_NORMAL,
                      "Enlace con la planta: " + nombreEstado());
    }

    if (ordenPendiente.length() > 0 && millis() - enviadaMs > TIEMPO_ESPERA_ACK_MS) {
      registrarEvento(NIVEL_BAJO, "El Arduino no confirmo " + ordenPendiente);
      ultimoResultado = "Sin respuesta a " + ordenPendiente;
      ordenPendiente = "";
    }
  }

  String nombreEstado() {
    if (estado == CP_AUTOMATICO) {
      return "AUTOMATICO";
    }
    if (estado == CP_PARO) {
      return "PARO";
    }
    return "SIN ENLACE";
  }

  /**
   * Manda una linea al Arduino y anota que queda esperando su respuesta
   * Devuelve false si no se pudo enviar
   */
  boolean enviarOrden(String nombre, String linea) {
    if (puertoSerie == null || estado == CP_SIN_ENLACE) {
      ultimoResultado = "No se envio " + nombre + ": sin enlace";
      registrarEvento(NIVEL_BAJO, ultimoResultado);
      return false;
    }

    puertoSerie.write(linea + "\n");
    ordenPendiente = nombre;
    enviadaMs = millis();
    ultimoResultado = "Enviada " + nombre + ", esperando respuesta";
    return true;
  }

  // Ordenes simples. Las que no tienen sentido en el estado actual se descartan aca
  void pedirParo() {
    if (estado == CP_PARO) {
      ultimoResultado = "La planta ya esta en paro";
      return;
    }
    enviarOrden("PARO", "CMD:PARO");
  }

  void pedirRearme() {
    if (estado != CP_PARO) {
      ultimoResultado = "No hay paro que rearmar";
      return;
    }
    enviarOrden("REARME", "CMD:REARME");
  }

  void pedirReset() {
    enviarOrden("RESET", "CMD:RESET");
  }

  /**
   * Pide un nuevo umbral de derivacion
   * str() usa punto decimal siempre, que es lo que espera el Arduino
   */
  void pedirUmbral(float voltios) {
    enviarOrden("UMBRAL", "CMD:UMBRAL=" + str(voltios));
  }

  // Sube o baja el umbral que informa el Arduino
  void cambiarUmbral(float paso) {
    pedirUmbral(umbralSerieV + paso);
  }

  void pedirPagina(int pagina) {
    enviarOrden("PAGINA", "CMD:PAGINA=" + pagina);
  }

  void pedirMensaje(String texto) {
    enviarOrden("MENSAJE", "CMD:MENSAJE=" + texto);
  }

  /**
   * Procesa una linea ACK:... o ERR:... que mando el Arduino
   * Se llama desde serialEvent (otro hilo): solo anota la respuesta
   * Devuelve true si la linea era una respuesta
   */
  boolean recibirRespuesta(String linea) {
    boolean esAck = linea.startsWith("ACK:");
    boolean esError = linea.startsWith("ERR:");
    if (!esAck && !esError) {
      return false;
    }

    String nombre = trim(linea.substring(4));
    respuestaEsError = esError;
    respuestaNueva = nombre;

    if (nombre.equals(ordenPendiente)) {
      ordenPendiente = "";
    }
    return true;
  }

  /**
   * Atiende una tecla. Devuelve true si la consumio, para que keyPressed
   * no la use tambien para otra cosa (por ejemplo G y C de la bitacora)
   */
  boolean procesarTecla(char tecla, int codigo) {
    if (escribiendo) {
      procesarEscritura(tecla, codigo);
      return true;
    }

    char t = Character.toLowerCase(tecla);
    if (t == 'p') {
      pedirParo();
    } else if (t == 'r') {
      pedirRearme();
    } else if (t == 'x') {
      pedirReset();
    } else if (t == '+' || t == '=') {
      cambiarUmbral(UMBRAL_PASO_V);
    } else if (t == '-') {
      cambiarUmbral(-UMBRAL_PASO_V);
    } else if (t == '1' || t == '2' || t == '3') {
      pedirPagina(t - '1');          // '1' -> pagina 0, '2' -> 1, '3' -> 2
    } else if (t == 'm') {
      escribiendo = true;
      borrador = "";
    } else {
      return false;
    }
    return true;
  }

  /**
   * Edita el texto del mensaje: Enter envia, Esc cancela, Backspace borra
   */
  void procesarEscritura(char tecla, int codigo) {
    if (tecla == ENTER || tecla == RETURN) {
      if (borrador.length() > 0) {
        pedirMensaje(borrador);
      }
      escribiendo = false;
    } else if (tecla == ESC) {
      escribiendo = false;
    } else if (tecla == BACKSPACE) {
      if (borrador.length() > 0) {
        borrador = borrador.substring(0, borrador.length() - 1);
      }
    } else if (tecla >= 32 && tecla <= 126 && borrador.length() < MAX_MENSAJE) {
      borrador += tecla;             // solo caracteres imprimibles
    }
  }
}
