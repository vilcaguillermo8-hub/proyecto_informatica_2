/**
 * ControlPlanta.pde
 * Aca esta la maquina de estados de Processing y el envio de ordenes al Arduino
 * (comunicacion bidireccional). Las ordenes las disparan los botones de Botones.pde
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
final String[] NOMBRE_ENLACE = { "SIN ENLACE", "AUTOMATICO", "PARO" };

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

  // Modo de escritura del mensaje para la OLED (boton MENSAJE)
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
    return NOMBRE_ENLACE[estado];
  }

  /**
   * Manda una linea al Arduino y anota que queda esperando su respuesta
   */
  void enviarOrden(String nombre, String linea) {
    if (puertoSerie == null || estado == CP_SIN_ENLACE) {
      ultimoResultado = "No se envio " + nombre + ": sin enlace";
      registrarEvento(NIVEL_BAJO, ultimoResultado);
      return;
    }

    puertoSerie.write(linea + "\n");
    ordenPendiente = nombre;
    enviadaMs = millis();
    ultimoResultado = "Enviada " + nombre + ", esperando respuesta";
  }

  // Las ordenes que no tienen sentido en el estado actual se descartan aca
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

  // Sube o baja el umbral de derivacion que informa el Arduino
  // str() usa punto decimal siempre, que es lo que espera el Arduino
  void cambiarUmbral(float paso) {
    enviarOrden("UMBRAL", "CMD:UMBRAL=" + str(umbralSerieV + paso));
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
   * Boton MENSAJE: la primera vez abre la escritura; las siguientes la cierran
   * Si hay texto escrito lo envia, y si no hay nada cancela
   */
  void alternarMensaje() {
    if (!escribiendo) {
      escribiendo = true;
      borrador = "";
      return;
    }
    if (borrador.length() > 0) {
      enviarOrden("MENSAJE", "CMD:MENSAJE=" + borrador);
    }
    escribiendo = false;
  }

  // Texto que muestra el boton MENSAJE segun lo que se este haciendo
  String etiquetaMensaje() {
    if (!escribiendo) {
      return "MENSAJE OLED";
    }
    return borrador.length() > 0 ? "ENVIAR" : "CANCELAR";
  }

  /**
   * Edita el texto del mensaje: Enter envia, Esc cancela, Backspace borra
   * Es lo unico que se hace con el teclado, porque no se puede escribir con un boton
   */
  void escribirTecla(char tecla) {
    if (tecla == ENTER || tecla == RETURN) {
      alternarMensaje();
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