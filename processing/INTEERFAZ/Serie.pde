/**
 * Serie.pde
 * Aca conecto Processing con el Arduino de la carpeta arduino/planta_eolica
 * El Arduino manda una trama por segundo con diez datos
 * HUM, VTO, POT y TMP son obligatorios (alimentan los cuatro sensores)
 * V, I, EST, ENE, UMB y PAR son opcionales: si faltan, se queda el ultimo valor
 * Tambien llegan lineas ACK:<orden> y ERR:<orden>, que son las respuestas del
 * Arduino a las ordenes de ControlPlanta.pde
 * Si dejan de llegar tramas, la simulacion sigue funcionando como respaldo
 */

import processing.serial.*;

// Puerto abierto. Queda en null si no hay placa conectada
Serial puertoSerie = null;

// Los cuatro valores que llegan del Arduino, ya en las unidades de Processing
float humedadSerie = 0.0;
float vientoSerie = 0.0;
float potenciaSerieMw = 0.0;
float temperaturaSerie = 0.0;

// Datos que el Arduino manda ademas de los cuatro sensores
float tensionSerieV = 0.0;
float corrienteSerieMa = 0.0;
int estadoSerie = 0;            // 0 ESPERA, 1 GENERANDO, 2 DERIVACION, 3 PROTECCION
float energiaSerieMwh = 0.0;
float umbralSerieV = 4.0;       // umbral de derivacion que usa el Arduino
int paroSerie = 0;              // 1 si la planta esta en paro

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
  String[] puertos = new String[0];

  try {
    puertos = Serial.list();
  } catch (Exception error) {
    println("ERROR: no se pudieron listar los puertos serie");
    return;
  }

  println("Puertos serie disponibles: " + join(puertos, ", "));

  if (puertos.length == 0) {
    println("Aviso: no hay puertos serie, se usa la simulacion");
    return;
  }

  // Si eligieron un puerto a mano, solo pruebo ese
  if (PUERTO_SERIE_FORZADO.length() > 0) {
    serieAbrirPuerto(PUERTO_SERIE_FORZADO);
    return;
  }

  for (int i = 0; i < puertos.length; i++) {
    if (serieAbrirPuerto(puertos[i])) {
      return;
    }
  }

  println("Aviso: ningun puerto se pudo abrir, se usa la simulacion");
}

/**
 * Intenta abrir un puerto y devuelve true si lo logro
 * bufferUntil espera al salto de linea para entregar la trama completa
 */
boolean serieAbrirPuerto(String nombre) {
  try {
    puertoSerie = new Serial(this, nombre, BAUDIOS_SERIE);
    puertoSerie.bufferUntil('\n');
    println("Puerto serie abierto: " + nombre
            + " a " + BAUDIOS_SERIE + " baudios");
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
  if (puerto == null) {
    return;
  }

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
 * HUM:48;VTO:8.5;POT:250;TMP:24;V:5.0;I:50;EST:1;ENE:4.17;UMB:4.0;PAR:0
 * Las cuatro primeras claves son obligatorias
 * Las claves que no conozco se ignoran
 * Devuelvo false si falta alguna obligatoria o si algun numero no sirve
 * Los datos nuevos se guardan SOLO si la trama es valida
 */
boolean serieProcesarTrama(String trama) {
  if (trama == null || trama.length() == 0) {
    return false;
  }

  String[] pares = split(trama, ';');
  if (pares == null || pares.length == 0) {
    return false;
  }

  float hum = 0.0;
  float vien = 0.0;
  float potMw = 0.0;
  float tem = 0.0;
  boolean llegoHum = false;
  boolean llegoVien = false;
  boolean llegoPot = false;
  boolean llegoTem = false;

  // Datos opcionales: arrancan con el valor anterior y solo cambian si vienen en la trama
  float tensionV = tensionSerieV;
  float corrienteMa = corrienteSerieMa;
  int estadoArduino = estadoSerie;
  float energiaMwh = energiaSerieMwh;
  float umbralV = umbralSerieV;
  int paro = paroSerie;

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

    if (clave.equals("HUM")) {
      hum = numero;
      llegoHum = true;
    } else if (clave.equals("VTO")) {
      vien = numero;
      llegoVien = true;
    } else if (clave.equals("POT")) {
      potMw = numero;
      llegoPot = true;
    } else if (clave.equals("TMP")) {
      tem = numero;
      llegoTem = true;
    } else if (clave.equals("V")) {
      tensionV = numero;
    } else if (clave.equals("I")) {
      corrienteMa = numero;
    } else if (clave.equals("EST")) {
      estadoArduino = constrain(round(numero), 0, 3);
    } else if (clave.equals("ENE")) {
      energiaMwh = numero;
    } else if (clave.equals("UMB")) {
      umbralV = numero;
    } else if (clave.equals("PAR")) {
      paro = (round(numero) == 1) ? 1 : 0;
    }
  }

  if (!llegoHum || !llegoVien || !llegoPot || !llegoTem) {
    return false;
  }

  humedadSerie = hum;
  vientoSerie = vien;

  // Arduino mide la potencia en mW y Processing la muestra en mW
  potenciaSerieMw = potMw;

  temperaturaSerie = tem;
  tensionSerieV = tensionV;
  corrienteSerieMa = corrienteMa;
  estadoSerie = estadoArduino;
  energiaSerieMwh = energiaMwh;
  umbralSerieV = umbralV;
  paroSerie = paro;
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
 * sigan leyendo siempre los mismos objetos de antes
 */
void serieAplicarMedicion(EstadoSistema estado) {
  if (estado == null) {
    return;
  }
  estado.humedad.establecerValor(humedadSerie);
  estado.viento.establecerValor(vientoSerie);
  estado.potencia.establecerValor(potenciaSerieMw);
  estado.temperatura.establecerValor(temperaturaSerie);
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
