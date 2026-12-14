/**
 * Serie.pde
 * Aca conecto Processing con el Arduino de la carpeta arduino/planta_eolica
 * El Arduino manda una trama por segundo con once datos
 * HUM, VTO, POT y TMP son obligatorios (alimentan las cuatro variables)
 * V, I, EST, ENE, UMB, PPR y PAR son opcionales: si faltan, se queda el ultimo valor
 * Tambien llegan lineas ACK:<orden> y ERR:<orden>, que son las respuestas del
 * Arduino a las ordenes de ControlPlanta.pde
 * Si dejan de llegar tramas, la simulacion (Simulacion.pde) sigue como respaldo
 */

import processing.serial.*;

// Puerto abierto. Queda en null si no hay placa conectada
Serial puertoSerie = null;

// Los cuatro valores que llegan del Arduino, en el mismo orden que EstadoSistema.variables
// (humedad, viento, potencia en mW, temperatura)
float[] medidasSerie = new float[CANTIDAD_VARIABLES];

// Datos que el Arduino manda ademas de los cuatro sensores
float tensionSerieV = 0.0;
float corrienteSerieMa = 0.0;
int estadoSerie = 0;            // 0 ESPERA, 1 GENERANDO, 2 DERIVACION, 3 PROTECCION
float energiaSerieMwh = 0.0;
float umbralSerieV = 4.0;       // umbral de derivacion que usa el Arduino
int paroSerie = 0;              // 1 si la planta esta en paro
float potenciaProteccionSerieMw = 0.0;   // PPR: mW que da la carga a la tension de proteccion (0 = no informado)

final String[] NOMBRE_ESTADO_ARDUINO = { "ESPERA", "GENERANDO", "DERIVACION", "PROTECCION" };

// Guardo el momento de la ultima trama valida para saber si el Arduino sigue vivo
long ultimaTramaMs = 0L;
boolean tramaRecibida = false;
boolean modoRealAnterior = false;

/**
 * Busco un puerto serie libre y lo abro a la misma velocidad que Config.h
 * Pruebo los puertos en orden y me quedo con el primero que se abre
 * Si no hay ninguno, no pasa nada: la simulacion sigue sola
 */
void inicializarSerie() {
  String[] puertos = Serial.list();
  println("Puertos serie disponibles: " + join(puertos, ", "));

  for (int i = 0; i < puertos.length; i++) {
    // Si eligieron un puerto a mano, solo pruebo ese
    boolean sirve = PUERTO_SERIE_FORZADO.length() == 0 || puertos[i].equals(PUERTO_SERIE_FORZADO);
    if (sirve && serieAbrirPuerto(puertos[i])) {
      return;
    }
  }

  println("Aviso: no se abrio ningun puerto, se usa la simulacion");
}

/**
 * Intenta abrir un puerto y devuelve true si lo logro
 * bufferUntil espera al salto de linea para entregar la trama completa
 */
boolean serieAbrirPuerto(String nombre) {
  try {
    puertoSerie = new Serial(this, nombre, BAUDIOS_SERIE);
    puertoSerie.bufferUntil('\n');
    println("Puerto serie abierto: " + nombre + " a " + BAUDIOS_SERIE + " baudios");
    return true;
  } catch (Exception error) {
    println("No se pudo abrir " + nombre);
    return false;
  }
}

/**
 * Processing llama sola a esta funcion cuando llegan datos del puerto
 * Leo la linea completa y la mando a parsear
 */
void serialEvent(Serial puerto) {
  String linea = puerto.readString();
  if (linea == null) {
    return;
  }
  linea = trim(linea);

  // Si es una respuesta a una orden la atiende ControlPlanta; si no, es una trama de datos
  if (controlPlanta != null && controlPlanta.recibirRespuesta(linea)) {
    return;
  }
  serieProcesarTrama(linea);
}

/**
 * Separo la trama por punto y coma, por ejemplo
 * HUM:48;VTO:8.5;POT:250;TMP:24;V:5.0;I:50;EST:1;ENE:4.17;UMB:4.0;PAR:0;PPR:193.9
 * Las cuatro primeras claves son obligatorias y se buscan por el identificador
 * de cada variable; las claves que no conozco se ignoran
 * Devuelvo false si falta alguna obligatoria o si algun numero no sirve
 * Las cuatro medidas se guardan SOLO si la trama esta completa
 */
boolean serieProcesarTrama(String trama) {
  float[] nuevas = new float[CANTIDAD_VARIABLES];
  boolean[] llego = new boolean[CANTIDAD_VARIABLES];

  String[] pares = split(trama, ';');

  for (int i = 0; i < pares.length; i++) {
    String[] partes = split(trim(pares[i]), ':');
    if (partes.length != 2) {
      continue;
    }

    String clave = trim(partes[0]);
    float numero = parseFloat(trim(partes[1]));

    // NaN es el unico valor que no es igual a si mismo
    if (numero != numero) {
      continue;
    }

    // Busco la clave entre los identificadores de las variables
    for (int j = 0; j < CANTIDAD_VARIABLES; j++) {
      if (clave.equals(estadoSistema.variables[j].identificador)) {
        nuevas[j] = numero;
        llego[j] = true;
      }
    }

    // Datos opcionales
    if (clave.equals("V")) {
      tensionSerieV = numero;
    } else if (clave.equals("I")) {
      corrienteSerieMa = numero;
    } else if (clave.equals("EST")) {
      estadoSerie = constrain(round(numero), 0, 3);
    } else if (clave.equals("ENE")) {
      energiaSerieMwh = numero;
    } else if (clave.equals("UMB")) {
      umbralSerieV = numero;
    } else if (clave.equals("PAR")) {
      paroSerie = (round(numero) == 1) ? 1 : 0;
    } else if (clave.equals("PPR")) {
      potenciaProteccionSerieMw = numero;
    }
  }

  for (int j = 0; j < CANTIDAD_VARIABLES; j++) {
    if (!llego[j]) {
      return false;
    }
  }

  medidasSerie = nuevas;
  ultimaTramaMs = millis();
  tramaRecibida = true;
  return true;
}

/**
 * Los datos reales se aceptan solo si la ultima trama es reciente
 * Con un segundo de envio, tres segundos dan margen para perder alguna trama
 */
boolean serieHayDatosRecientes() {
  return tramaRecibida && (millis() - ultimaTramaMs) <= TIEMPO_ESPERA_SERIE_MS;
}

/**
 * Copio los cuatro valores de los sensores al estado para que la interfaz y la logica
 * lean siempre los mismos objetos, vengan de la placa o de la simulacion
 */
void serieAplicarMedicion(EstadoSistema estado) {
  if (estado.calibrarPotencia(potenciaProteccionSerieMw)) {
    registrarEvento(NIVEL_NORMAL, "Umbrales de potencia ajustados a la carga: "
                    + nf(potenciaProteccionSerieMw, 0, 1) + " mW a la tension de proteccion");
  }
  for (int i = 0; i < estado.variables.length; i++) {
    estado.variables[i].establecerValor(medidasSerie[i]);
  }
}

/**
 * Escribo en la bitacora solo cuando cambio de origen de datos
 * Asi se ve si la placa conecto o si se quedo sin datos
 */
void serieAvisarCambioDeModo(boolean modoReal) {
  if (modoReal == modoRealAnterior) {
    return;
  }
  modoRealAnterior = modoReal;

  if (modoReal) {
    registrarEvento(NIVEL_NORMAL, "Datos en vivo desde Arduino");
  } else if (tramaRecibida) {
    registrarEvento(NIVEL_BAJO, "Arduino sin datos, vuelvo a la simulacion");
  }
}