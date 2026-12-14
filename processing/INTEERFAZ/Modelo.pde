/**
 * Modelo.pde
 * Aca defino las clases que guardan los datos del programa
 * Solo guardan informacion y la entregan a quien la pide
 */

/**
 * VariableMonitorizada
 * Sirve para representar una medicion: humedad, viento, potencia o temperatura
 * Guarda el valor actual y los limites para clasificarlo
 * No sabe de donde viene el valor: lo pone la simulacion o el puerto serie
 */
class VariableMonitorizada {
  // Datos fijos que sirven para mostrar la variable en pantalla
  String identificador = "";
  String nombre = "";
  String unidad = "";
  String descripcion = "";

  float valor = 0.0;

  // Rango de la variable: el medidor y la barra lo usan y los valores no se salen de el
  float minimo = 0.0;
  float maximo = 100.0;

  // Los cuatro limites que deciden si el valor es NORMAL, BAJO o CRITICO
  float limiteBajo = 0.0;
  float limiteNormalAlto = 0.0;
  float limiteCriticoBajo = 0.0;
  float limiteCriticoAlto = 0.0;

  int decimales = 1;

  VariableMonitorizada(String id, String nom, String uni, String desc,
                       float min, float max, int dec,
                       float bajo, float normalAlto,
                       float criticoBajo, float criticoAlto) {
    identificador = id;
    nombre = nom;
    unidad = uni;
    descripcion = desc;
    minimo = min;
    maximo = max;
    decimales = dec;
    limiteBajo = bajo;
    limiteNormalAlto = normalAlto;
    limiteCriticoBajo = criticoBajo;
    limiteCriticoAlto = criticoAlto;
    valor = min;
  }

  // Pone el valor nuevo sin dejar que se salga del rango
  void establecerValor(float valorNuevo) {
    valor = constrain(valorNuevo, minimo, maximo);
  }

  // El archivo de configuracion manda el nombre del umbral como texto
  // Aca decido cual de los cuatro limites hay que cambiar
  // Si el cambio deja los limites desordenados, vuelvo atras y devuelvo false
  boolean establecerUmbral(String nombreUmbral, float valorNuevo) {
    float[] copia = { limiteBajo, limiteNormalAlto, limiteCriticoBajo, limiteCriticoAlto };

    if (nombreUmbral.equals("bajo")) {
      limiteBajo = valorNuevo;
    } else if (nombreUmbral.equals("normalAlto")) {
      limiteNormalAlto = valorNuevo;
    } else if (nombreUmbral.equals("criticoBajo")) {
      limiteCriticoBajo = valorNuevo;
    } else if (nombreUmbral.equals("criticoAlto")) {
      limiteCriticoAlto = valorNuevo;
    } else {
      println("ERROR: umbral desconocido " + nombreUmbral);
      return false;
    }

    // Chequeo que los limites esten ordenados, si no la clasificacion saldria mal
    if (!(limiteCriticoBajo <= limiteBajo && limiteBajo < limiteNormalAlto
          && limiteNormalAlto <= limiteCriticoAlto)) {
      println("ERROR: umbrales inconsistentes en " + identificador);
      limiteBajo = copia[0];
      limiteNormalAlto = copia[1];
      limiteCriticoBajo = copia[2];
      limiteCriticoAlto = copia[3];
      return false;
    }
    return true;
  }

  // Cambia los cuatro limites y el maximo del rango de una sola vez
  // Tiene que ser todo junto: con establecerUmbral() de a uno el orden puede quedar
  // invalido a mitad de camino (por ejemplo normalAlto mas grande que criticoAlto)
  // y el cambio se rechazaria. Si los datos no sirven, no toca nada y devuelve false
  boolean reescalar(float bajo, float normalAlto, float criticoBajo, float criticoAlto,
                    float nuevoMaximo) {
    // Es el mismo chequeo de orden que hace establecerUmbral()
    if (!(criticoBajo <= bajo && bajo < normalAlto && normalAlto <= criticoAlto)
        || nuevoMaximo <= minimo) {
      println("ERROR: escala invalida en " + identificador);
      return false;
    }
    limiteBajo = bajo;
    limiteNormalAlto = normalAlto;
    limiteCriticoBajo = criticoBajo;
    limiteCriticoAlto = criticoAlto;
    maximo = nuevoMaximo;
    establecerValor(valor);   // el valor actual tiene que entrar en el rango nuevo
    return true;
  }

  // Primero miro los extremos criticos, despues los de bajo
  // Si no cumple ninguno, el valor queda como normal
  int obtenerNivel() {
    if (valor <= limiteCriticoBajo || valor >= limiteCriticoAlto) {
      return NIVEL_CRITICO;
    }
    if (valor < limiteBajo || valor > limiteNormalAlto) {
      return NIVEL_BAJO;
    }
    return NIVEL_NORMAL;
  }

  // Sirve para la flechita que aparece al lado del valor
  int obtenerDireccion() {
    if (valor < limiteBajo) {
      return -1;
    }
    if (valor > limiteNormalAlto) {
      return 1;
    }
    return 0;
  }

  // El medidor y la barra esperan un numero entre 0 y 1
  float fraccionDe(float numero) {
    return constrain((numero - minimo) / (maximo - minimo), 0.0, 1.0);
  }

  float obtenerFraccion() {
    return fraccionDe(valor);
  }

  // nf() con 0 decimales no redondea (muestra 39.906), por eso ese caso lo resuelvo con round()
  String formatearNumero(float numero) {
    if (decimales == 0) {
      return str(round(numero));
    }
    return nf(numero, 0, decimales);
  }

  String formatearValor() {
    return formatearNumero(valor);
  }

  // Armo el texto del rango normal para mostrarlo en la tarjeta
  String formatearRango() {
    return formatearNumero(limiteBajo) + " - "
         + formatearNumero(limiteNormalAlto) + " " + unidad;
  }
}

/**
 * RegistroEvento
 * Sirve para guardar un evento de la bitacora
 * Acumula mensajes con su hora y su nivel
 */
class RegistroEvento {
  int nivel = NIVEL_NORMAL;
  String mensaje = "";
  String selloTiempo = "";

  // Pasa a true cuando el evento ya se escribio en bitacora.txt
  // Asi cada vez que guardo solo se agregan los eventos nuevos
  boolean guardado = false;

  RegistroEvento(int nivelEvento, String texto) {
    nivel = nivelEvento;
    mensaje = texto;
    selloTiempo = nf(hour(), 2) + ":" + nf(minute(), 2) + ":" + nf(second(), 2);
  }

  String formatearLinea() {
    return "[" + selloTiempo + "] " + mensaje;
  }
}

/**
 * EstadoSistema
 * Sirve para juntar todo el estado del generador en un solo objeto
 * Porque la logica y la interfaz necesitan ver las cuatro variables
 * y el nivel general
 */
class EstadoSistema {
  String identificador = "";

  // El arreglo me permite recorrer las cuatro variables con un for
  // Orden: humedad, viento, potencia, temperatura
  VariableMonitorizada[] variables = null;

  // Guardo el nivel anterior de cada variable para detectar cambios
  int[] nivelAnterior = null;
  int nivelGeneral = NIVEL_NORMAL;

  // Ultimo PPR (potencia a la tension de proteccion) con el que se calibro la potencia
  // Vale 0 hasta que llegue el primero: mientras tanto rigen los umbrales de arriba
  float potenciaProteccionMw = 0.0;

  EstadoSistema(String id) {
    identificador = id;

    // El identificador (HUM, VTO...) se usa para encontrar la variable en el
    // archivo de configuracion y en la trama del Arduino
    // Argumentos: id, nombre, unidad, descripcion, minimo, maximo, decimales,
    //             bajo, normalAlto, criticoBajo, criticoAlto
    variables = new VariableMonitorizada[CANTIDAD_VARIABLES];

    // El rango de humedad llega a 100 para no cortar valores reales del DHT
    variables[0] = new VariableMonitorizada("HUM", "Humedad relativa", "%",
        "Humedad del aire en la sala", 0.0, 100.0, 0, 35.0, 65.0, 20.0, 80.0);

    variables[1] = new VariableMonitorizada("VTO", "Velocidad del viento", "m/s",
        "Anemometro en la punta del mastil", 0.0, 28.0, 1, 4.0, 15.0, 1.0, 25.0);

    // Arduino manda mW y aca muestro mW directo, sin conversion rara
    // Con la carga de 330 ohm la potencia es V*V/330: 10 V dan unos 303 mW,
    // por eso el rango llega a 320 mW
    // Los umbrales siguen a los de la maquina de estados del Arduino:
    //   por debajo de 5 mW (1.3 V) casi no hay generacion -> BAJO
    //   150 mW son 7 V, cerca de PROTECCION -> arriba de eso, BAJO (fuera de rango)
    //   190 mW (8 V = 194 mW) es donde el Arduino entra en PROTECCION -> CRITICO
    variables[2] = new VariableMonitorizada("POT", "Potencia generada", "mW",
        "Salida del generador", 0.0, 320.0, 0, 5.0, 150.0, -1.0, 190.0);

    variables[3] = new VariableMonitorizada("TMP", "Temperatura", "°C",
        "Temperatura del gabinete electronico", -10.0, 55.0, 1, 10.0, 35.0, -5.0, 50.0);

    nivelAnterior = new int[variables.length];
    for (int i = 0; i < nivelAnterior.length; i++) {
      nivelAnterior[i] = NIVEL_NORMAL;
    }
  }

  // El archivo usa claves como HUM.bajo, por eso busco por prefijo
  VariableMonitorizada obtenerVariablePorPrefijo(String prefijo) {
    for (int i = 0; i < variables.length; i++) {
      if (variables[i].identificador.equalsIgnoreCase(prefijo)) {
        return variables[i];
      }
    }
    return null;
  }

  // Recalcula los umbrales y el tope del medidor de potencia a partir de PPR, la potencia
  // que entrega la carga a la tension de proteccion (V*V/R, la informa el Arduino)
  // Devuelve true solo si hubo un cambio, para que quien llama lo anote en la bitacora
  boolean calibrarPotencia(float potenciaProteccion) {
    // PPR invalido o casi igual al anterior: no hay nada que hacer
    if (potenciaProteccion <= 0.0 || abs(potenciaProteccion - potenciaProteccionMw) < 0.5) {
      return false;
    }

    VariableMonitorizada potencia = obtenerVariablePorPrefijo("POT");
    boolean hecho = potencia.reescalar(POT_FRACCION_BAJO * potenciaProteccion,
                                       POT_FRACCION_NORMAL_ALTO * potenciaProteccion,
                                       -1.0,
                                       POT_FRACCION_CRITICO_ALTO * potenciaProteccion,
                                       POT_FRACCION_MAXIMO * potenciaProteccion);
    if (hecho) {
      potenciaProteccionMw = potenciaProteccion;
    }
    return hecho;
  }
}